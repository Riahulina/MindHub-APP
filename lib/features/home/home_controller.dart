import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import 'home_repository.dart';
import 'models.dart';

class HomeController extends ChangeNotifier {
  HomeController(this._repo, [this._refresh]) {
    _refresh?.addListener(_onRefresh);
  }

  final HomeRepository _repo;
  final Listenable? _refresh;
  bool _disposed = false;

  void _onRefresh() => load(silent: true);

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _refresh?.removeListener(_onRefresh);
    super.dispose();
  }

  bool loading = true;
  String? error;
  List<FieldProgress> progress = const [];
  LearningPost? recommended;
  List<LearningPost> latest = const [];

  int get totalMaterials => progress.fold(0, (a, b) => a + b.total);
  int get completedMaterials => progress.fold(0, (a, b) => a + b.completed);
  double get overallPercent => totalMaterials == 0 ? 0 : completedMaterials / totalMaterials * 100;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      progress = await _repo.progress();
      final ids = progress.map((e) => e.fieldId).toList();
      final results = await Future.wait<List<LearningPost>>([
        ids.isEmpty
            ? Future.value(<LearningPost>[])
            : _repo.posts(fieldIds: ids, sort: 'popular', perPage: 1),
        _repo.posts(perPage: 10),
      ]);
      recommended = results[0].isEmpty ? null : results[0].first;
      latest = results[1];
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Update langsung di layar, lalu sinkron ke server; dikembalikan bila gagal.
  Future<bool> toggleLike(LearningPost p) async {
    final prevLiked = p.liked;
    final prevCount = p.likesCount;
    p.liked = !prevLiked;
    p.likesCount += prevLiked ? -1 : 1;
    notifyListeners();
    try {
      final r = await _repo.toggleLike(p.id);
      p.liked = r.liked;
      p.likesCount = r.count;
      notifyListeners();
      return true;
    } on ApiException {
      p.liked = prevLiked;
      p.likesCount = prevCount;
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleBookmark(LearningPost p) async {
    final prev = p.bookmarked;
    p.bookmarked = !prev;
    notifyListeners();
    try {
      p.bookmarked = await _repo.toggleBookmark(p.id);
      notifyListeners();
      return true;
    } on ApiException {
      p.bookmarked = prev;
      notifyListeners();
      return false;
    }
  }
}
