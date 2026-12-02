import 'package:flutter/foundation.dart';

/// Sinyal sederhana antarlayar: dipanggil setelah data belajar berubah
/// (bidang dipilih/dihapus, materi ditandai selesai) agar Home dan Class memuat ulang.
class AppRefresh extends ChangeNotifier {
  void bump() => notifyListeners();
}
