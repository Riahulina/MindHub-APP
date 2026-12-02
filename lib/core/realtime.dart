import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_client.dart';
import 'realtime_config.dart';

class RtEvent {
  RtEvent(this.name, this.data);

  /// Mis. 'chat.message', 'notification.new', atau 'reconnected' (tersambung lagi setelah putus).
  final String name;
  final Map<String, dynamic> data;
}

/// Klien realtime untuk Laravel Reverb (protokol Pusher), ditulis langsung tanpa paket tambahan.
/// Satu saluran pribadi per pengguna (private-user.{id}). Bila putus, menyambung ulang otomatis;
/// layar tetap punya polling cadangan, jadi realtime hanya mempercepat.
class Realtime extends ChangeNotifier {
  Realtime._();
  static final Realtime instance = Realtime._();

  final StreamController<RtEvent> _events =
      StreamController<RtEvent>.broadcast();
  Stream<RtEvent> get events => _events.stream;

  bool connected = false;

  ApiClient? _api;
  int? _userId;
  WebSocketChannel? _ch;
  Timer? _retry;
  Timer? _idle;
  int _attempt = 0;
  bool _wanted = false;
  bool _everConnected = false;

  void connect(ApiClient api, int userId) {
    if (_wanted && _userId == userId) {
      ensureConnected();
      return;
    }
    disconnect();
    _api = api;
    _userId = userId;
    _wanted = true;
    _everConnected = false;
    _open();
  }

  void disconnect() {
    _wanted = false;
    _retry?.cancel();
    _idle?.cancel();
    _closeSocket();
    _setConnected(false);
    _userId = null;
  }

  /// Dipanggil saat aplikasi kembali ke depan: pastikan tersambung.
  void ensureConnected() {
    if (_wanted && _ch == null && _retry == null) _open();
  }

  void _setConnected(bool v) {
    if (connected == v) return;
    connected = v;
    notifyListeners();
  }

  void _closeSocket() {
    final ch = _ch;
    _ch = null;
    try {
      ch?.sink.close();
    } catch (_) {}
  }

  Future<void> _open() async {
    if (!_wanted || _ch != null) return;
    final uri = Uri.parse(
      '$reverbScheme://$reverbHost:$reverbPort/app/$reverbKey?protocol=7&client=mindhub&version=1.0',
    );
    try {
      final ch = WebSocketChannel.connect(uri);
      _ch = ch;
      await ch.ready;
      ch.stream.listen(
        (raw) => _onMessage(ch, raw),
        onDone: () => _onClosed(ch),
        onError: (_) => _onClosed(ch),
        cancelOnError: true,
      );
      _resetIdle(ch);
    } catch (_) {
      _ch = null;
      _scheduleRetry();
    }
  }

  void _resetIdle(WebSocketChannel ch) {
    _idle?.cancel();
    // Server mengirim ping berkala; bila lama sunyi, anggap putus.
    _idle = Timer(const Duration(seconds: 150), () {
      if (identical(_ch, ch)) _onClosed(ch);
    });
  }

  void _onClosed(WebSocketChannel ch) {
    if (!identical(_ch, ch)) return;
    _ch = null;
    _idle?.cancel();
    try {
      ch.sink.close();
    } catch (_) {}
    _setConnected(false);
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (!_wanted || _retry != null) return;
    final secs = [2, 4, 8, 16, 30][_attempt.clamp(0, 4)];
    _attempt++;
    _retry = Timer(Duration(seconds: secs), () {
      _retry = null;
      _open();
    });
  }

  void _send(WebSocketChannel ch, Map<String, dynamic> m) {
    try {
      ch.sink.add(jsonEncode(m));
    } catch (_) {}
  }

  Future<void> _onMessage(WebSocketChannel ch, dynamic raw) async {
    if (!identical(_ch, ch)) return;
    _resetIdle(ch);
    Map<String, dynamic> msg;
    try {
      msg = Map<String, dynamic>.from(jsonDecode(raw as String) as Map);
    } catch (_) {
      return;
    }
    final event = msg['event'] as String? ?? '';
    final data = _decode(msg['data']);

    switch (event) {
      case 'pusher:connection_established':
        await _subscribe(ch, (data['socket_id'] ?? '').toString());
        break;
      case 'pusher_internal:subscription_succeeded':
        _attempt = 0;
        _setConnected(true);
        if (_everConnected) _events.add(RtEvent('reconnected', const {}));
        _everConnected = true;
        break;
      case 'pusher:ping':
        _send(ch, {'event': 'pusher:pong', 'data': {}});
        break;
      case 'pusher:error':
        if (kDebugMode) debugPrint('realtime error: $data');
        break;
      default:
        if (!event.startsWith('pusher')) _events.add(RtEvent(event, data));
    }
  }

  Map<String, dynamic> _decode(dynamic d) {
    try {
      if (d is String && d.isNotEmpty)
        return Map<String, dynamic>.from(jsonDecode(d) as Map);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return const {};
  }

  Future<void> _subscribe(WebSocketChannel ch, String socketId) async {
    final api = _api;
    final uid = _userId;
    if (api == null || uid == null || socketId.isEmpty) return;
    final channel = 'private-user.$uid';
    try {
      final res = await api.dio.post(
        '/realtime/auth',
        data: {'socket_id': socketId, 'channel_name': channel},
      );
      final auth = (res.data as Map)['auth'] as String;
      if (identical(_ch, ch)) {
        _send(ch, {
          'event': 'pusher:subscribe',
          'data': {'auth': auth, 'channel': channel},
        });
      }
    } on DioException {
      // Mis. offline atau realtime belum dikonfigurasi: coba lagi nanti.
      _onClosed(ch);
    }
  }
}
