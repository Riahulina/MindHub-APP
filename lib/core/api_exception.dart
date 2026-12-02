import 'package:dio/dio.dart';

/// Error API yang sudah diterjemahkan ke pesan yang bisa ditampilkan ke pengguna.
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.status,
    this.fieldErrors = const {},
    this.code,
    this.retryAfter,
  });

  final String message;
  final int? status;

  /// Kode khusus dari server, mis. 'login_cooldown' atau 'account_blocked'.
  final String? code;

  /// Detik sampai boleh mencoba lagi (untuk 'login_cooldown').
  final int? retryAfter;

  /// Error per kolom dari validasi Laravel (422), mis. {'email': 'Email sudah dipakai'}.
  final Map<String, String> fieldErrors;

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    if (res == null) {
      return ApiException(
        'Tidak bisa terhubung ke server. Pastikan backend menyala dan "adb reverse" aktif.',
      );
    }
    var msg = 'Terjadi kesalahan (${res.statusCode}).';
    final fe = <String, String>{};
    final data = res.data;
    String? code;
    int? retryAfter;
    if (data is Map) {
      if (data['code'] is String) code = data['code'] as String;
      if (data['retry_after'] is num)
        retryAfter = (data['retry_after'] as num).toInt();
      if (data['message'] is String) msg = data['message'] as String;
      final errs = data['errors'];
      if (errs is Map) {
        errs.forEach((k, v) {
          if (v is List && v.isNotEmpty) fe[k.toString()] = v.first.toString();
        });
      }
    }
    return ApiException(
      msg,
      status: res.statusCode,
      fieldErrors: fe,
      code: code,
      retryAfter: retryAfter,
    );
  }

  @override
  String toString() => message;
}
