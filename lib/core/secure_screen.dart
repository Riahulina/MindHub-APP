import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Memblokir tangkapan layar / rekam layar (FLAG_SECURE Android) untuk layar sensitif.
/// Hanya aktif di mode release agar kamu tetap bisa screenshot saat debug (untuk laporan).
/// Isi layar juga disembunyikan di tampilan "recent apps".
class SecureScreen {
  static const _ch = MethodChannel('mindhub/secure_screen');
  static int _users = 0;

  static Future<void> enable() async {
    _users++;
    await _set(true);
  }

  static Future<void> disable() async {
    if (_users > 0) _users--;
    if (_users == 0) await _set(false);
  }

  static Future<void> _set(bool on) async {
    if (kDebugMode) return;
    try {
      await _ch.invokeMethod('set', {'on': on});
    } catch (_) {/* platform tanpa dukungan: abaikan */}
  }
}
