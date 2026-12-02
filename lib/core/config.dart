class AppConfig {
  /// Dengan `adb reverse tcp:8000 tcp:8000`, HP mengakses laptop lewat 127.0.0.1.
  /// Bisa diganti saat run:  flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  /// Alamat file publik (avatar, dst): host yang sama, tanpa "/api", lalu "/storage".
  static String get storageBaseUrl {
    final base = apiBaseUrl.endsWith('/api') ? apiBaseUrl.substring(0, apiBaseUrl.length - 4) : apiBaseUrl;
    return '$base/storage';
  }
}
