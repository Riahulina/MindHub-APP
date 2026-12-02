import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import 'community_models.dart';
import 'community_repository.dart';

typedef PageFetcher = Future<PageResult<CommunityPost>> Function(int page);

/// Satu daftar posting berhalaman (dipakai tab Untukmu, Komunitasku, dan halaman komunitas).
class PostFeed extends ChangeNotifier {
  PostFeed(this._repo, this._fetch);

  final CommunityRepository _repo;
  final PageFetcher _fetch;
  bool _disposed = false;

  List<CommunityPost> items = const [];
  int page = 0;
  bool hasMore = false;
  bool loading = true;
  bool loadingMore = false;
  String? error;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final r = await _fetch(1);
      items = r.items;
      page = r.page;
      hasMore = r.hasMore;
      error = null;
    } on ApiException catch (e) {
      // Saat refresh diam-diam, jangan hapus data yang sudah tampil.
      if (!silent || items.isEmpty) error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loadingMore || !hasMore) return;
    loadingMore = true;
    notifyListeners();
    try {
      final r = await _fetch(page + 1);
      items = [...items, ...r.items];
      page = r.page;
      hasMore = r.hasMore;
    } on ApiException {
      // Tombol "Muat lagi" tetap ada; pengguna bisa mencoba lagi.
    }
    loadingMore = false;
    notifyListeners();
  }

  /// Update langsung di layar lalu sinkron ke server. Mengembalikan pesan error, atau null bila berhasil.
  Future<String?> toggleLike(CommunityPost p) async {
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
      return null;
    } on ApiException catch (e) {
      p.liked = prevLiked;
      p.likesCount = prevCount;
      notifyListeners();
      return e.message;
    }
  }

  /// Admin: sematkan / lepas sematan, lalu muat ulang agar urutan sesuai.
  Future<String?> togglePin(CommunityPost p) async {
    try {
      await _repo.setPinned(p.id, !p.isPinned);
      await load(silent: true);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> delete(CommunityPost p) async {
    try {
      await _repo.deletePost(p.id);
      items = items.where((e) => e.id != p.id).toList();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}
