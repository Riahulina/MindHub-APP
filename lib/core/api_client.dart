import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'offline_cache.dart';
import 'token_storage.dart';

class ApiClient {
  ApiClient(this._tokens) {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Accept': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokens.read();
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          handler.next(options);
        },
        onError: (e, handler) {
          // Token kedaluwarsa/dicabut -> paksa keluar (kecuali saat memang sedang login).
          if (e.response?.statusCode == 401 &&
              e.requestOptions.path != '/login') {
            onUnauthorized?.call();
          }
          handler.next(e);
        },
      ),
    );

    // Simpan GET ke HP & jawab dari simpanan saat offline.
    dio.interceptors.add(OfflineInterceptor());
  }

  late final Dio dio;
  final TokenStorage _tokens;
  VoidCallback? onUnauthorized;
}
