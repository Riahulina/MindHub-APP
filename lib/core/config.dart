class AppConfig {
  /// Bisa diganti saat run:  flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mindhub.usri.cloud/api',
  );

  /// Alamat file publik (avatar, dst): host yang sama, tanpa "/api", lalu "/storage".
  static String get storageBaseUrl {
    final base = apiBaseUrl.endsWith('/api')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 4)
        : apiBaseUrl;
    return '$base/storage';
  }
}
