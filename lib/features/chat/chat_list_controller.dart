import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import '../../core/realtime.dart';
import 'chat_models.dart';
import 'chat_repository.dart';

/// Tab Chat: daftar percakapan. Memuat ulang tiap beberapa detik (polling) selama tab terlihat,
/// aplikasi di depan, dan tidak sedang membuka ruang chat.
class ChatListController extends ChangeNotifier {
  ChatListController(this._repo) {
    // Pesan baru / tersambung ulang: segarkan daftar seketika.
    _rt = Realtime.instance.events.listen((e) {
      if (e.name == 'chat.message' || e.name == 'reconnected') load(silent: true);
    });
  }

  StreamSubscription<RtEvent>? _rt;
  int _tick = 0;

  static const pollInterval = Duration(seconds: 5);

  final ChatRepository _repo;
  bool _disposed = false;
  Timer? _timer;

  bool _tabVisible = false;
  bool _foreground = true;
  bool _roomOpen = false;

  bool loading = true;
  String? error;
  List<ConversationItem> items = const [];

  String chip = 'All';
  String query = '';

  static const chips = ['All', 'Personal', 'Grup', 'AI Assistant'];

  /// Percakapan yang tampil sesuai chip dan kolom cari.
  List<ConversationItem> get visible {
    if (chip == 'AI Assistant') return const [];
    final q = query.trim().toLowerCase();
    return items.where((c) {
      if (chip == 'Personal' && c.isGroup) return false;
      if (chip == 'Grup' && !c.isGroup) return false;
      if (q.isEmpty) return true;
      return c.displayName.toLowerCase().contains(q) || (c.last?.preview ?? '').toLowerCase().contains(q);
    }).toList();
  }

  bool get showAiRow {
    if (chip != 'All' && chip != 'AI Assistant') return false;
    final q = query.trim().toLowerCase();
    return q.isEmpty || 'ai learning assistant'.contains(q);
  }

  void setChip(String v) {
    chip = v;
    notifyListeners();
  }

  void setQuery(String v) {
    query = v;
    notifyListeners();
  }

  // ---- polling ----
  void setTabVisible(bool v) {
    if (_tabVisible == v) return;
    _tabVisible = v;
    if (v) load(silent: true); // baru dibuka: segarkan langsung
    _syncTimer();
  }

  void setForeground(bool v) {
    _foreground = v;
    if (v && _tabVisible && !_roomOpen) load(silent: true);
    _syncTimer();
  }

  void setRoomOpen(bool v) {
    _roomOpen = v;
    if (!v) load(silent: true); // kembali dari ruang chat: badge belum dibaca berubah
    _syncTimer();
  }

  void _syncTimer() {
    final shouldRun = _tabVisible && _foreground && !_roomOpen;
    if (shouldRun && _timer == null) {
      _timer = Timer.periodic(pollInterval, (_) {
        _tick++;
        if (Realtime.instance.connected && _tick % 6 != 0) return; // realtime aktif: polling hanya cadangan
        load(silent: true);
      });
    } else if (!shouldRun) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _rt?.cancel();
    super.dispose();
  }

  bool _fetching = false;

  bool _again = false;

  Future<void> load({bool silent = false}) async {
    // Sinyal datang saat pengambilan masih berjalan: ulangi sekali setelah selesai (jangan dibuang).
    if (_fetching) {
      _again = true;
      return;
    }
    _fetching = true;
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      items = await _repo.conversations();
      error = null;
    } on ApiException catch (e) {
      // Saat polling diam-diam, jangan hapus daftar yang sudah tampil.
      if (!silent || items.isEmpty) error = e.message;
    }
    _fetching = false;
    loading = false;
    notifyListeners();
    if (_again && !_disposed) {
      _again = false;
      load(silent: true);
    }
  }
}
