import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Pembungkus biometrik. Data sidik jari/wajah tidak pernah keluar dari HP;
/// yang dikirim ke server hanya kunci acak yang disimpan di Keystore, dan baru dibaca setelah biometrik lolos.
class BiometricService {
  BiometricService._();

  static final LocalAuthentication _auth = LocalAuthentication();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static String _key(int userId) => 'vault_bio_secret_$userId';

  /// HP mendukung & sudah ada sidik jari/wajah yang terdaftar.
  static Future<bool> deviceReady() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// true bila lolos. Boleh memakai PIN/pola HP sebagai cadangan.
  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: false, persistAcrossBackgrounding: true);
    } on LocalAuthException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> secret(int userId) => _storage.read(key: _key(userId));
  static Future<void> saveSecret(int userId, String secret) => _storage.write(key: _key(userId), value: secret);
  static Future<void> deleteSecret(int userId) => _storage.delete(key: _key(userId));
}
