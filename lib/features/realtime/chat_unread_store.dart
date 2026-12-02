import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import 'realtime_client.dart';

int _n(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);

/// Angka pesan belum dibaca (total dan per percakapan).
/// Awalnya diambil dari server, lalu diperbarui seketika oleh siaran realtime.
class ChatUnreadStore extends ChangeNotifier {
  ChatUnreadStore(this._api, this._rt) {
    _subs.add(_rt.events.listen(_onEvent));
    _subs.add(_rt.reconnected.listen((_) => refresh()));
  }

  final ApiClient _api;
  final RealtimeClient _rt;
  final List<StreamSubscription> _subs = [];
  bool _disposed = false;

  int total = 0;
  Map<int, int> byConversation = {};

  int unreadOf(int conversationId) => byConversation[conversationId] ?? 0;

  Future<void> refresh() async {
    try {
      final res = await _api.dio.get('/chat/unread');
      final m = Map<String, dynamic>.from(res.data as Map);
      total = _n(m['total']);
      final conv = m['conversations'];
      byConversation = {
        if (conv is Map) for (final e in conv.entries) _n(e.key): _n(e.value),
      };
      notifyListeners();
    } catch (_) {
      // tetap pakai angka terakhir
    }
  }

  void clear() {
    total = 0;
    byConversation = {};
    notifyListeners();
  }

  void _onEvent(RealtimeEvent e) {
    if (e.name != 'message.created' && e.name != 'unread.changed') return;
    final cid = e.data['conversation_id'];
    if (cid == null) return;
    byConversation = {...byConversation, _n(cid): _n(e.data['unread_in_conversation'])};
    total = _n(e.data['total_unread']);
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
