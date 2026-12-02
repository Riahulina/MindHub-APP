import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/api_exception.dart';
import 'biometric_service.dart';
import 'vault_models.dart';
import 'vault_repository.dart';

class VaultController extends ChangeNotifier {
  VaultController(this._repo, this.userId);

  final VaultRepository _repo;
  final int userId;
  bool _disposed = false;

  bool loading = true; // memeriksa pengaturan
  bool busy = false; // membuka kunci / mengunggah
  bool unlocked = false;
  bool biometricReady = false; // biometrik aktif di akun + kunci ada di HP + HP siap
  String? error;
  List<VaultItem> files = const [];
  List<VaultNote> notes = const [];
  String? lastError; // galat terakhir dari operasi catatan

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (unlocked) _repo.lock().catchError((_) {});
    VaultRepository.wipeTmp();
    super.dispose();
  }

  Future<void> init() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final enabled = await _repo.biometricEnabled();
      final secret = await BiometricService.secret(userId);
      biometricReady = enabled && secret != null && await BiometricService.deviceReady();
    } on ApiException catch (e) {
      error = e.message;
    } on VaultLockedException {
      // tidak relevan untuk pengaturan
    }
    loading = false;
    notifyListeners();
  }

  Future<void> unlockWithBiometric() async {
    if (busy) return;
    final secret = await BiometricService.secret(userId);
    if (secret == null) return;
    final ok = await BiometricService.authenticate('Buka Private Vault');
    if (!ok) {
      error = 'Verifikasi dibatalkan. Kamu juga bisa memakai password.';
      notifyListeners();
      return;
    }
    await _unlock(secret: secret);
  }

  Future<void> unlockWithPassword(String password) => _unlock(password: password);

  Future<void> _unlock({String? password, String? secret}) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _repo.unlock(password: password, secret: secret);
      unlocked = true;
      await loadFiles();
      await loadNotes();
    } on ApiException catch (e) {
      error = e.message;
    } on VaultLockedException {
      error = 'Vault terkunci.';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> loadFiles() async {
    try {
      files = await _repo.files();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    } on VaultLockedException {
      _forceLock();
    }
    notifyListeners();
  }

  // ---------- catatan ----------

  Future<void> loadNotes() async {
    try {
      notes = await _repo.notes();
    } on ApiException catch (e) {
      lastError = e.message;
    } on VaultLockedException {
      _forceLock();
    }
    notifyListeners();
  }

  /// Isi lengkap satu catatan, atau null bila gagal (lihat [lastError]).
  Future<VaultNote?> fetchNote(int id) async {
    try {
      return await _repo.note(id);
    } on ApiException catch (e) {
      lastError = e.message;
      return null;
    } on VaultLockedException {
      _forceLock();
      notifyListeners();
      lastError = 'Sesi Vault berakhir. Buka kunci lagi.';
      return null;
    }
  }

  /// Mengembalikan pesan galat, atau null bila sukses.
  Future<String?> saveNote({int? id, required String title, required String body}) async {
    try {
      final n = await _repo.saveNote(id: id, title: title, body: body);
      notes = [n, ...notes.where((x) => x.id != n.id)];
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.fieldErrors['title'] ?? e.fieldErrors['body'] ?? e.message;
    } on VaultLockedException {
      _forceLock();
      notifyListeners();
      return 'Sesi Vault berakhir. Buka kunci lagi.';
    }
  }

  Future<String?> deleteNote(int id) async {
    try {
      await _repo.deleteNote(id);
      notes = notes.where((n) => n.id != id).toList();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } on VaultLockedException {
      _forceLock();
      notifyListeners();
      return 'Sesi Vault berakhir. Buka kunci lagi.';
    }
  }

  void _forceLock() {
    unlocked = false;
    files = const [];
    notes = const [];
    error = 'Sesi Vault berakhir. Buka kunci lagi.';
    VaultRepository.wipeTmp();
  }

  /// Kunci Vault sekarang (mis. aplikasi ke latar belakang).
  Future<void> lock() async {
    if (!unlocked) return;
    unlocked = false;
    files = const [];
    notes = const [];
    error = null;
    notifyListeners();
    await VaultRepository.wipeTmp();
    try {
      await _repo.lock();
    } catch (_) {}
  }

  /// Mengembalikan pesan galat, atau null bila sukses.
  Future<String?> upload(PlatformFile f) async {
    busy = true;
    notifyListeners();
    String? err;
    try {
      final item = await _repo.upload(f);
      files = [item, ...files];
    } on ApiException catch (e) {
      err = e.fieldErrors['file'] ?? e.message;
    } on VaultLockedException {
      _forceLock();
      err = 'Sesi Vault berakhir. Buka kunci lagi.';
    }
    busy = false;
    notifyListeners();
    return err;
  }

  Future<String?> open(VaultItem item) async {
    try {
      final f = await _repo.download(item);
      final res = await OpenFilex.open(f.path);
      if (res.type != ResultType.done) {
        return res.type == ResultType.noAppToOpen ? 'Tidak ada aplikasi untuk membuka berkas ini.' : 'Berkas tidak bisa dibuka.';
      }
      return null;
    } on ApiException catch (e) {
      return e.message;
    } on VaultLockedException {
      _forceLock();
      notifyListeners();
      return 'Sesi Vault berakhir. Buka kunci lagi.';
    }
  }

  Future<String?> delete(VaultItem item) async {
    try {
      await _repo.delete(item.id);
      files = files.where((f) => f.id != item.id).toList();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } on VaultLockedException {
      _forceLock();
      notifyListeners();
      return 'Sesi Vault berakhir. Buka kunci lagi.';
    }
  }
}
