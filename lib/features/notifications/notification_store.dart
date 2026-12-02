import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';

/// Jumlah notifikasi belum dibaca (untuk lonceng). Diperbarui tiap 30 detik;
/// di tahap realtime nanti diganti siaran langsung.
class NotificationStore extends ChangeNotifier {
  NotificationStore._();
  static final NotificationStore instance = NotificationStore._();

  int unread = 0;
  Timer? _timer;
  ApiClient? _api;

  void start(ApiClient api) {
    _api = api;
    if (_timer != null) return;
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    if (unread != 0) {
      unread = 0;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final api = _api;
    if (api == null) return;
    try {
      final res = await api.dio.get('/notifications/unread-count');
      final c = ((res.data as Map)['count'] as num?)?.toInt() ?? 0;
      if (c != unread) {
        unread = c;
        notifyListeners();
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) stop(); // sudah logout
    } catch (_) {}
  }

  void setUnread(int n) {
    if (n < 0) n = 0;
    if (n == unread) return;
    unread = n;
    notifyListeners();
  }
}
