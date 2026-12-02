import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'api_client.dart';
import 'push_config.dart';

/// Notifikasi push (FCM). Aplikasi ditutup/di latar belakang: Android menampilkan notifikasinya sendiri.
/// Aplikasi terbuka: tidak ada push yang ditampilkan (realtime + lonceng sudah menangani).
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  GoRouter? _router;
  ApiClient? _api;
  bool _ready = false;
  bool _started = false;
  String? _token;
  String? _pendingRoute;
  StreamSubscription<String>? _refreshSub;

  /// Panggil sekali setelah GoRouter dibuat.
  void attachRouter(GoRouter router) {
    _router = router;
    final p = _pendingRoute;
    if (p != null) {
      _pendingRoute = null;
      router.go(p);
    }
  }

  /// Dipanggil setelah login (idempoten).
  Future<void> start(ApiClient api) async {
    _api = api;
    if (kIsWeb || !firebaseConfigured || _started) {
      if (_started) await _register();
      return;
    }
    _started = true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: firebaseApiKey,
            appId: firebaseAppId,
            messagingSenderId: firebaseSenderId,
            projectId: firebaseProjectId,
          ),
        );
      }
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(); // Android 13+: munculkan izin notifikasi
      _ready = true;

      _refreshSub = fm.onTokenRefresh.listen((t) {
        _token = t;
        _register();
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      final initial = await fm.getInitialMessage(); // aplikasi dibuka dari notifikasi saat tertutup
      if (initial != null) _open(initial);

      await _register();
    } catch (e) {
      _started = false;
      debugPrint('push start gagal: $e');
    }
  }

  Future<void> _register() async {
    final api = _api;
    if (!_ready || api == null) return;
    try {
      _token ??= await FirebaseMessaging.instance.getToken();
      final t = _token;
      if (t == null) return;
      await api.dio.post('/devices', data: {'token': t, 'platform': 'android'});
    } catch (e) {
      debugPrint('push register gagal: $e');
    }
  }

  /// Dipanggil saat logout. Server juga menghapus token perangkat ini ketika token login dicabut.
  Future<void> stop() async {
    _api = null;
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.deleteToken(); // token lama tak berlaku lagi; yang baru dibuat saat login berikutnya
    } catch (_) {}
    _token = null;
    await _refreshSub?.cancel();
    _refreshSub = null;
    _started = false;
    _ready = false;
  }

  void _open(RemoteMessage m) {
    final d = m.data;
    final route = d['type'] == 'chat' && d['conversation_id'] != null ? '/chat/${d['conversation_id']}' : '/notifications';
    final r = _router;
    if (r == null) {
      _pendingRoute = route;
    } else {
      r.go(route);
    }
  }
}
