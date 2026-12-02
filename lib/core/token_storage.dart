import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token disimpan di penyimpanan aman (Android Keystore), BUKAN SharedPreferences biasa.
class TokenStorage {
  static const _key = 'auth_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);

  // Penanda "layar Get Started sudah pernah dilihat di HP ini". Sengaja TIDAK ikut terhapus saat logout.
  static const _welcomeKey = 'welcome_seen';

  Future<bool> welcomeSeen() async => (await _storage.read(key: _welcomeKey)) == '1';
  Future<void> markWelcomeSeen() => _storage.write(key: _welcomeKey, value: '1');
}
