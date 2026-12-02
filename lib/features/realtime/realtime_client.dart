import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';

enum RealtimeStatus { disconnected, connecting, connected }

class RealtimeEvent {
  RealtimeEvent(this.name, this.data);

  final String name;
  final Map<String, dynamic> data;
}

int? _int(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));

/// Pesan baru untuk pengguna ini.
class ChatMessageEvent {
  ChatMessageEvent({required this.conversationId, required this.message, this.unreadInConversation, this.totalUnread});

  final int conversationId;
  final Map<String, dynamic> message;
  final int? unreadInConversation;
  final int? totalUnread;

  int get messageId => _int(message['id']) ?? 0;
  int? get senderId => _int(message['sender_id']);
  String get body => (message['body'] ?? '') as String;

  static ChatMessageEvent? from(RealtimeEvent e) {
    final cid = _int(e.data['conversation_id']);
    final msg = e.data['message'];
    if (cid == null || msg is! Map) return null;
    return ChatMessageEvent(
      conversationId: cid,
      message: Map<String, dynamic>.from(msg),
      unreadInConversation: _int(e.data['unread_in_conversation']),
      totalUnread: _int(e.data['total_unread']),
    );
  }
}

/// Lawan bicara sudah membaca percakapan (untuk centang dibaca).
class ConversationReadEvent {
  ConversationReadEvent({required this.conversationId, required this.readerId});

  final int conversationId;
  final int readerId;

  static ConversationReadEvent? from(RealtimeEvent e) {
    final cid = _int(e.data['conversation_id']);
    final rid = _int(e.data['reader_id']);
    if (cid == null || rid == null) return null;
    return ConversationReadEvent(conversationId: cid, readerId: rid);
  }
}

/// Klien WebSocket ringan untuk Laravel Reverb (protokol Pusher), tanpa plugin native.
/// - Satu channel pribadi per pengguna: private-user.{id}
/// - Sambung ulang otomatis; saat aplikasi ke latar belakang koneksi ditutup, saat kembali disambung lagi.
/// - [reconnected] berbunyi setiap kali (kembali) tersambung: saatnya memuat ulang data yang mungkin terlewat.
class RealtimeClient with WidgetsBindingObserver {
  RealtimeClient(this._api);

  final ApiClient _api;

  final ValueNotifier<RealtimeStatus> status = ValueNotifier(RealtimeStatus.disconnected);
  final StreamController<RealtimeEvent> _events = StreamController<RealtimeEvent>.broadcast();
  final StreamController<void> _reconnected = StreamController<void>.broadcast();

  Stream<RealtimeEvent> get events => _events.stream;
  Stream<void> get reconnected => _reconnected.stream;

  Stream<ChatMessageEvent> get messages => events
      .where((e) => e.name == 'message.created')
      .map(ChatMessageEvent.from)
      .where((e) => e != null)
      .cast<ChatMessageEvent>();

  Stream<ConversationReadEvent> get reads => events
      .where((e) => e.name == 'conversation.read')
      .map(ConversationReadEvent.from)
      .where((e) => e != null)
      .cast<ConversationReadEvent>();

  int? _userId;
  bool _want = false;
  bool _observing = false;
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  Timer? _pingTimer;
  Timer? _retryTimer;
  int _attempt = 0;
  String? _socketId;
  Map<String, dynamic>? _cfg;

  String get _channel => 'private-user.$_userId';

  void _log(String m) {
    if (kDebugMode) debugPrint('[realtime] $m');
  }

  /// Mulai (dipanggil setelah login).
  void start(int userId) {
    if (_want && _userId == userId) return;
    _closeSocket();
    _userId = userId;
    _want = true;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    _attempt = 0;
    _connect();
  }

  /// Berhenti (dipanggil saat logout).
  void stop() {
    _want = false;
    _userId = null;
    _closeSocket();
    _retryTimer?.cancel();
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_want) return;
    if (state == AppLifecycleState.resumed) {
      _attempt = 0;
      if (status.value == RealtimeStatus.disconnected) _connect();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _retryTimer?.cancel();
      _closeSocket();
    }
  }

  Future<Map<String, dynamic>> _loadConfig() async {
    final res = await _api.dio.get('/realtime/config');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> _connect() async {
    if (!_want || status.value != RealtimeStatus.disconnected) return;
    _retryTimer?.cancel();
    status.value = RealtimeStatus.connecting;

    try {
      final cfg = _cfg ??= await _loadConfig();
      final cfgHost = cfg['host'] as String?;
      final host = (cfgHost != null && cfgHost.isNotEmpty) ? cfgHost : Uri.parse(AppConfig.apiBaseUrl).host;

      final uri = Uri(
        scheme: cfg['scheme'] as String? ?? 'ws',
        host: host,
        port: _int(cfg['port']) ?? 8080,
        path: '/app/${cfg['app_key']}',
        queryParameters: {'protocol': '7', 'client': 'mindhub-flutter', 'version': '1.0'},
      );
      _log('menyambung ke $uri');

      final ws = WebSocketChannel.connect(uri);
      await ws.ready;
      if (!_want) {
        ws.sink.close();
        status.value = RealtimeStatus.disconnected;
        return;
      }
      _ws = ws;
      _sub = ws.stream.listen(_onFrame, onDone: _onClosed, onError: (_) => _onClosed());
    } catch (e) {
      _log('gagal menyambung: $e');
      _cfg = null; // ambil ulang konfigurasi pada percobaan berikutnya
      _closeSocket();
      _scheduleRetry();
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    try {
      if (data is String) {
        if (data.isEmpty) return {};
        final d = jsonDecode(data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      }
      if (data is Map) return Map<String, dynamic>.from(data);
    } catch (_) {}
    return {};
  }

  void _onFrame(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> frame;
    try {
      frame = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return;
    }
    final event = (frame['event'] ?? '') as String;
    final data = _asMap(frame['data']);

    switch (event) {
      case 'pusher:connection_established':
        _socketId = data['socket_id'] as String?;
        _startPing();
        unawaited(_subscribe());
        break;
      case 'pusher:ping':
        _send({'event': 'pusher:pong', 'data': {}});
        break;
      case 'pusher_internal:subscription_succeeded':
        if (frame['channel'] == _channel) {
          status.value = RealtimeStatus.connected;
          _attempt = 0;
          _log('tersambung dan berlangganan $_channel');
          _reconnected.add(null);
        }
        break;
      case 'pusher:error':
        _log('error dari server: $data');
        break;
      default:
        if (!event.startsWith('pusher') && frame['channel'] == _channel) {
          _events.add(RealtimeEvent(event, data));
        }
    }
  }

  Future<void> _subscribe() async {
    final socketId = _socketId;
    if (socketId == null || _userId == null) return;
    try {
      final res = await _api.dio.post('/broadcasting/auth', data: {
        'socket_id': socketId,
        'channel_name': _channel,
      });
      final auth = (res.data as Map)['auth'];
      _send({
        'event': 'pusher:subscribe',
        'data': {'auth': auth, 'channel': _channel},
      });
    } catch (e) {
      _log('otorisasi channel gagal: $e');
      _closeSocket();
      _scheduleRetry();
    }
  }

  void _send(Map<String, dynamic> m) {
    try {
      _ws?.sink.add(jsonEncode(m));
    } catch (_) {}
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) => _send({'event': 'pusher:ping', 'data': {}}));
  }

  void _onClosed() {
    _log('koneksi terputus');
    _closeSocket();
    if (_want) _scheduleRetry();
  }

  void _closeSocket() {
    _pingTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    try {
      _ws?.sink.close();
    } catch (_) {}
    _ws = null;
    _socketId = null;
    status.value = RealtimeStatus.disconnected;
  }

  void _scheduleRetry() {
    if (!_want) return;
    _retryTimer?.cancel();
    final secs = min(1 << min(_attempt, 5), 20);
    _attempt++;
    final delay = Duration(milliseconds: secs * 1000 + Random().nextInt(500));
    _log('coba lagi dalam ${delay.inSeconds}s');
    _retryTimer = Timer(delay, _connect);
  }
}
