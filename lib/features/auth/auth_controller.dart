import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import '../../core/offline_cache.dart';
import '../../core/token_storage.dart';
import 'app_user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthController extends ChangeNotifier {
  AuthController(this._api, this._tokens) {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _api;
  final TokenStorage _tokens;

  AuthStatus status = AuthStatus.unknown;
  AppUser? user;

  /// Layar Get Started hanya tampil sekali per perangkat (sebelum punya akun).
  bool welcomeSeen = false;

  void markWelcomeSeen() {
    if (welcomeSeen) return;
    welcomeSeen = true;
    _tokens.markWelcomeSeen();
  }

  /// Dipanggil sekali saat aplikasi dibuka: cek token tersimpan ke server.
  Future<void> restore() async {
    welcomeSeen = await _tokens.welcomeSeen();
    final token = await _tokens.read();
    if (token == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    markWelcomeSeen();
    try {
      final res = await _api.dio.get('/me');
      user = AppUser.fromJson(Map<String, dynamic>.from(res.data as Map));
      status = AuthStatus.authenticated;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) await _tokens.clear();
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    try {
      final res = await _api.dio.post(
        '/login',
        data: {'email': email, 'password': password, 'device_name': 'android'},
      );
      await _finishAuth(res.data as Map);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> register({
    required String name,
    required String username,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final res = await _api.dio.post(
        '/register',
        data: {
          'name': name,
          'username': username,
          'email': email,
          'password': password,
          'password_confirmation': passwordConfirmation,
          'device_name': 'android',
        },
      );
      await _finishAuth(res.data as Map);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> logout() async {
    try {
      await _api.dio.post('/logout');
    } on DioException {
      // Tetap keluar di sisi aplikasi walaupun server tidak terjangkau.
    }
    await _tokens.clear();
    await _wipeLocal();
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Hapus semua data akun ini dari HP (cache offline + berkas chat).
  Future<void> _wipeLocal() async {
    await OfflineCache.clear();
    await FileCache.clear();
  }

  /// Dipakai setelah profil diedit agar nama/username di seluruh aplikasi ikut berubah.
  void updateUser(AppUser u) {
    user = u;
    notifyListeners();
  }

  Future<void> _finishAuth(Map data) async {
    await _wipeLocal(); // jangan sampai sisa data akun lain terbawa
    await _tokens.write(data['token'] as String);
    user = AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    markWelcomeSeen();
    status = AuthStatus.authenticated;
    notifyListeners();
  }

  Future<void> _handleUnauthorized() async {
    if (status != AuthStatus.authenticated) return;
    await _tokens.clear();
    await _wipeLocal();
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
