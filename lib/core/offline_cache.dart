import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Status koneksi ke server. Berubah otomatis dari hasil permintaan API (tanpa paket tambahan).
class Net extends ChangeNotifier {
  Net._();
  static final Net instance = Net._();

  bool online = true;

  void set(bool v) {
    if (online == v) return;
    online = v;
    notifyListeners();
  }
}

/// Penyimpanan JSON di HP. Dipakai untuk menampilkan data terakhir saat offline. Dihapus saat logout.
class OfflineCache {
  OfflineCache._();

  static const _maxFiles = 400;
  static final Map<String, String> _last = {};
  static int _writes = 0;

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/api_cache');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  // Dua hash 32-bit (aman di Android maupun web) -> nama berkas.
  static String _name(String key) {
    var h1 = 5381;
    var h2 = 7;
    for (final c in key.codeUnits) {
      h1 = (h1 * 33 + c) & 0xFFFFFFFF;
      h2 = (h2 * 131 + c) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16)}${h2.toRadixString(16)}.json';
  }

  static Future<dynamic> read(String key) async {
    try {
      final f = File('${(await _dir()).path}/${_name(key)}');
      if (!await f.exists()) return null;
      final m = jsonDecode(await f.readAsString()) as Map;
      return m['k'] == key ? m['d'] : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, dynamic data) async {
    try {
      final text = jsonEncode({'k': key, 'd': data});
      if (_last[key] == text) return; // tidak berubah (mis. polling) -> tidak perlu menulis ulang
      _last[key] = text;
      final dir = await _dir();
      await File('${dir.path}/${_name(key)}').writeAsString(text, flush: true);
      if (++_writes % 50 == 0) await _trim(dir);
    } catch (_) {}
  }

  static Future<void> delete(String key) async {
    _last.remove(key);
    try {
      final f = File('${(await _dir()).path}/${_name(key)}');
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> _trim(Directory dir) async {
    final files = dir.listSync().whereType<File>().toList();
    if (files.length <= _maxFiles) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final f in files.take(files.length - _maxFiles)) {
      try {
        f.deleteSync();
      } catch (_) {}
    }
  }

  static Future<void> clear() async {
    _last.clear();
    try {
      final d = Directory('${(await getApplicationSupportDirectory()).path}/api_cache');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }
}

/// Interceptor Dio:
/// - setiap GET JSON yang berhasil disimpan ke HP;
/// - bila server tidak terjangkau, GET dijawab dari simpanan (data terakhir yang pernah dibuka).
/// Permintaan tulis (kirim/hapus/like, dst.) tidak disentuh: saat offline akan gagal seperti biasa.
class OfflineInterceptor extends Interceptor {
  /// Jalur yang tidak boleh disimpan di HP (mis. Vault nanti).
  static const _skip = ['/vault', '/login', '/register', '/logout'];

  bool _cacheable(RequestOptions o) =>
      o.method == 'GET' &&
      o.responseType == ResponseType.json &&
      !_skip.any((p) => o.path.startsWith(p));

  String _key(RequestOptions o) {
    final q = Map.of(o.queryParameters).entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return '${o.path}?${q.map((e) => '${e.key}=${e.value}').join('&')}';
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.extra['fromCache'] == true) return handler.next(response);
    Net.instance.set(true); // server menjawab -> online
    final o = response.requestOptions;
    if (_cacheable(o) && response.statusCode == 200 && (response.data is Map || response.data is List)) {
      OfflineCache.write(_key(o), response.data);
    }
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response != null) {
      Net.instance.set(true); // galat dari server, bukan masalah koneksi
      return handler.next(err);
    }
    // Hanya masalah koneksi sungguhan yang dianggap offline (bukan pembatalan dll).
    final isNetwork = err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        (err.type == DioExceptionType.unknown && err.error is SocketException);
    if (!isNetwork) return handler.next(err);
    Net.instance.set(false);
    final o = err.requestOptions;
    if (_cacheable(o)) {
      final cached = await OfflineCache.read(_key(o));
      if (cached != null) {
        return handler.resolve(Response(requestOptions: o, statusCode: 200, data: cached, extra: {'fromCache': true}));
      }
    }
    handler.next(err);
  }
}
