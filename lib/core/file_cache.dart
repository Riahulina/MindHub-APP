import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Ekstensi yang boleh dipilih (harus sama dengan aturan di backend).
const chatFileExtensions = ['pdf', 'docx', 'pptx', 'xlsx', 'txt'];
const postFileExtensions = [
  'pdf',
  'docx',
  'pptx',
  'xlsx',
  'txt',
  'md',
  'zip',
  'jpg',
  'jpeg',
  'png',
];
const aiFileExtensions = ['jpg', 'jpeg', 'png', 'pdf', 'txt'];
const maxUploadBytes = 5 * 1024 * 1024;

/// Batas lampiran chat antar pengguna (sama dengan chat_max_attachment_kb di backend).
const maxChatUploadBytes = 20 * 1024 * 1024;

String mimeFromName(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  switch (ext) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'pdf':
      return 'application/pdf';
    case 'txt':
    case 'md':
      return 'text/plain';
    case 'zip':
      return 'application/zip';
    default:
      return 'application/octet-stream';
  }
}

/// Membuat bagian multipart dari berkas hasil pilihan (dibaca sebagai stream, tanpa memakai path).
Future<MultipartFile> multipartFrom(PlatformFile f) async {
  final len = await f.length();
  if (len == null) {
    return MultipartFile.fromBytes(await f.readAsBytes(), filename: f.name);
  }
  return MultipartFile.fromStream(
    () => f.readAsByteStream(),
    len,
    filename: f.name,
  );
}

const goneMessage = 'Berkas sudah tidak tersedia.';

/// Menyimpan & membuka lampiran. Lampiran chat disimpan permanen di penyimpanan aplikasi
/// (folder `chat_files`), lampiran posting hanya di cache sementara.
class FileCache {
  FileCache._();

  static final Map<String, Future<File>> _inflight = {};

  static String _safe(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  static Future<File> _target(String key, String name, bool persistent) async {
    final base = persistent
        ? await getApplicationSupportDirectory()
        : await getTemporaryDirectory();
    final dir = Directory(
      '${base.path}/${persistent ? 'chat_files' : 'mindhub_files'}',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${_safe(key)}_${_safe(name)}');
  }

  /// Berkas yang sudah ada di HP, atau null.
  static Future<File?> localFile(
    String key,
    String name, {
    bool persistent = false,
  }) async {
    final f = await _target(key, name, persistent);
    return (await f.exists() && await f.length() > 0) ? f : null;
  }

  /// Salin berkas hasil pilihan ke penyimpanan HP (dipakai pengirim setelah pesan terkirim).
  static Future<void> saveLocal(
    PlatformFile src,
    String key,
    String name,
  ) async {
    try {
      final f = await _target(key, name, true);
      final sink = f.openWrite();
      await sink.addStream(src.readAsByteStream());
      await sink.close();
    } catch (_) {}
  }

  /// [url] boleh relatif terhadap base API atau alamat penuh. [onSaved] dipanggil setelah berkas tersimpan di HP.
  static Future<File> fetch(
    Dio dio,
    String url, {
    required String key,
    required String name,
    bool persistent = false,
    Future<void> Function()? onSaved,
  }) {
    return _inflight.putIfAbsent(key, () async {
      final file = await _target(key, name, persistent);
      if (await file.exists() && await file.length() > 0) return file;
      final tmp = '${file.path}.part';
      try {
        await dio.download(url, tmp);
        await File(tmp).rename(file.path);
      } catch (e) {
        _inflight.remove(key);
        rethrow;
      }
      if (onSaved != null) {
        try {
          await onSaved();
        } catch (_) {}
      }
      return file;
    });
  }

  /// Mengembalikan pesan galat, atau null bila berhasil dibuka.
  static Future<String?> open(
    Dio dio,
    String url, {
    required String key,
    required String name,
    bool persistent = false,
    Future<void> Function()? onSaved,
  }) async {
    try {
      final f = await fetch(
        dio,
        url,
        key: key,
        name: name,
        persistent: persistent,
        onSaved: onSaved,
      );
      final res = await OpenFilex.open(f.path);
      if (res.type != ResultType.done) {
        return res.type == ResultType.noAppToOpen
            ? 'Tidak ada aplikasi untuk membuka berkas ini.'
            : 'Berkas tidak bisa dibuka.';
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 410) return goneMessage;
      return 'Gagal mengunduh berkas. Periksa koneksi lalu coba lagi.';
    } catch (_) {
      return 'Gagal mengunduh berkas. Periksa koneksi lalu coba lagi.';
    }
  }

  /// Hapus semua berkas di HP (dipanggil saat logout).
  static Future<void> clear() async {
    _inflight.clear();
    for (final get in [getTemporaryDirectory, getApplicationSupportDirectory]) {
      try {
        final base = await get();
        for (final n in ['mindhub_files', 'chat_files']) {
          final d = Directory('${base.path}/$n');
          if (await d.exists()) await d.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
