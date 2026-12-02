import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../home/models.dart';
import '../learn/learn_models.dart';
import 'profile_models.dart';
import 'profile_repository.dart';

/// Tab Profile: data diri, tiga angka ringkas, dan progres per bidang yang dipilih.
class ProfileController extends ChangeNotifier {
  ProfileController(this._repo, this._refresh) {
    _refresh.addListener(_onRefresh);
  }

  final ProfileRepository _repo;
  final AppRefresh _refresh;
  bool _disposed = false;

  bool loading = true;
  String? error;
  ProfileData? data;
  List<FieldInfo> fields = const [];
  Map<int, FieldProgress> progress = const {};

  List<FieldInfo> get selectedFields => fields.where((f) => f.selected).toList();

  void _onRefresh() => load(silent: true);

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _refresh.removeListener(_onRefresh);
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final results = await Future.wait<Object>([_repo.me(), _repo.progress(), _repo.fields()]);
      data = results[0] as ProfileData;
      progress = {for (final p in results[1] as List<FieldProgress>) p.fieldId: p};
      fields = results[2] as List<FieldInfo>;
      error = null;
    } on ApiException catch (e) {
      // Saat refresh diam-diam, jangan hapus data yang sudah tampil.
      if (!silent || data == null) error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Pilih / lepas bidang. Update langsung di layar, dikembalikan bila server menolak.
  Future<bool> setSelected(FieldInfo f, bool selected) async {
    final prev = f.selected;
    f.selected = selected;
    notifyListeners();
    try {
      if (selected) {
        await _repo.addField(f.id);
      } else {
        await _repo.removeField(f.id);
      }
      _refresh.bump(); // Home & Class ikut memuat ulang; controller ini juga lewat listener.
      return true;
    } on ApiException {
      f.selected = prev;
      notifyListeners();
      return false;
    }
  }
}
