import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import '../../core/app_refresh.dart';
import '../home/models.dart';
import 'learn_models.dart';
import 'learn_repository.dart';

/// Tab Class: daftar bidang (yang dipilih + yang bisa dijelajahi) beserta progresnya.
class LearnController extends ChangeNotifier {
  LearnController(this._repo, this._refresh) {
    _refresh.addListener(_onRefresh);
  }

  final LearnRepository _repo;
  final AppRefresh _refresh;
  bool _disposed = false;

  bool loading = true;
  String? error;
  List<FieldInfo> fields = const [];
  Map<int, FieldProgress> progress = const {};
  List<ActivityItem> activities = const [];

  // Penyaring tampilan (di sisi aplikasi).
  String query = '';
  String chip = 'All';
  bool onlyMine = false;

  List<String> get chips => ['All', ...fields.map((f) => f.shortName)];

  List<FieldInfo> get visible {
    final q = query.trim().toLowerCase();
    return fields.where((f) {
      if (onlyMine && !f.selected) return false;
      if (chip != 'All' && f.shortName != chip) return false;
      if (q.isEmpty) return true;
      return f.name.toLowerCase().contains(q) ||
          (f.description ?? '').toLowerCase().contains(q) ||
          f.roadmapTitles.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  void setQuery(String v) {
    query = v;
    notifyListeners();
  }

  void setChip(String v) {
    chip = v;
    notifyListeners();
  }

  void toggleOnlyMine() {
    onlyMine = !onlyMine;
    notifyListeners();
  }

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
      final results = await Future.wait<Object>([_repo.fields(), _repo.progress(), _repo.history()]);
      fields = results[0] as List<FieldInfo>;
      progress = {for (final p in results[1] as List<FieldProgress>) p.fieldId: p};
      activities = results[2] as List<ActivityItem>;
      if (!chips.contains(chip)) chip = 'All';
      error = null;
    } on ApiException catch (e) {
      // Saat refresh diam-diam, jangan hapus data yang sudah tampil.
      if (!silent || fields.isEmpty) error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Update langsung di layar, lalu sinkron ke server; dikembalikan bila gagal.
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
      _refresh.bump(); // Home ikut memuat ulang; controller ini juga, lewat listener.
      return true;
    } on ApiException {
      f.selected = prev;
      notifyListeners();
      return false;
    }
  }
}
