import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Kunci aplikasi: saat aplikasi dibuka lagi (sudah login), pengguna harus lolos sidik jari / wajah / PIN HP.
/// Murni di HP, tidak melibatkan server.
class AppLock extends ChangeNotifier {
  AppLock._();
  static final AppLock instance = AppLock._();

  static const _key = 'app_lock_enabled';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  bool loaded = false;
  bool enabled = true; // default aktif
  bool supported = false; // HP punya kunci layar / biometrik
  bool locked = true; // awal aplikasi selalu terkunci; dibuka setelah verifikasi
  bool prompting = false; // sedang menampilkan prompt sistem (abaikan paused/resumed)

  Future<void> load() async {
    try {
      enabled = (await _storage.read(key: _key)) != '0';
    } catch (_) {
      enabled = true;
    }
    try {
      supported = await LocalAuthentication().isDeviceSupported();
    } catch (_) {
      supported = false;
    }
    loaded = true;
    if (!enabled || !supported) locked = false;
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    try {
      await _storage.write(key: _key, value: v ? '1' : '0');
    } catch (_) {}
    if (!v) locked = false;
    notifyListeners();
  }

  /// Kunci lagi (mis. aplikasi lama di latar belakang).
  void lock() {
    if (loaded && enabled && supported && !locked) {
      locked = true;
      notifyListeners();
    }
  }

  void release() {
    if (locked) {
      locked = false;
      notifyListeners();
    }
  }

  /// Menampilkan prompt sistem. true bila lolos.
  Future<bool> verify() async {
    prompting = true;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: 'Buka MIND-HUB',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    } catch (_) {
      return false;
    } finally {
      prompting = false;
    }
  }
}
