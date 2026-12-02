import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import 'vault_models.dart';

class VaultRepository {
  VaultRepository(this._api);

  final ApiClient _api;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      if (e.response?.statusCode == 423) throw VaultLockedException();
      throw ApiException.fromDio(e);
    }
  }

  Future<bool> biometricEnabled() => _guard(() async {
        final res = await _dio.get('/vault/settings');
        return (res.data as Map)['biometric_enabled'] == true;
      });

  Future<void> unlock({String? password, String? secret}) => _guard(() async {
        await _dio.post('/vault/unlock', data: {
          if (password != null) 'password': password,
          if (secret != null) 'biometric_secret': secret,
        });
      });

  Future<void> lock() => _guard(() async {
        await _dio.post('/vault/lock');
      });

  Future<String> enableBiometric(String password) => _guard(() async {
        final res = await _dio.post('/vault/biometric/enable', data: {'password': password});
        return (res.data as Map)['secret'] as String;
      });

  Future<void> disableBiometric(String password) => _guard(() async {
        await _dio.post('/vault/biometric/disable', data: {'password': password});
      });

  Future<List<VaultItem>> files() => _guard(() async {
        final res = await _dio.get('/vault/files');
        return (res.data as List).map((e) => VaultItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<VaultItem> upload(PlatformFile f) => _guard(() async {
        final form = FormData.fromMap({'file': await multipartFrom(f)});
        final res = await _dio.post('/vault/files', data: form);
        return VaultItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> delete(int id) => _guard(() async {
        await _dio.delete('/vault/files/$id');
      });

  Future<List<VaultNote>> notes() => _guard(() async {
        final res = await _dio.get('/vault/notes');
        return (res.data as List).map((e) => VaultNote.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<VaultNote> note(int id) => _guard(() async {
        final res = await _dio.get('/vault/notes/$id');
        return VaultNote.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<VaultNote> saveNote({int? id, required String title, required String body}) => _guard(() async {
        final data = {'title': title, 'body': body};
        final res = id == null ? await _dio.post('/vault/notes', data: data) : await _dio.put('/vault/notes/$id', data: data);
        return VaultNote.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> deleteNote(int id) => _guard(() async {
        await _dio.delete('/vault/notes/$id');
      });

  static Future<Directory> tmpDir() async {
    final d = Directory('${(await getTemporaryDirectory()).path}/vault_tmp');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Unduh (didekripsi server) ke folder sementara. Dihapus lagi saat vault dikunci.
  Future<File> download(VaultItem item) => _guard(() async {
        final dir = await tmpDir();
        final safe = item.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
        final path = '${dir.path}/${item.id}_$safe';
        await _dio.download('/vault/files/${item.id}', path);
        return File(path);
      });

  static Future<void> wipeTmp() async {
    try {
      final d = Directory('${(await getTemporaryDirectory()).path}/vault_tmp');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }
}
