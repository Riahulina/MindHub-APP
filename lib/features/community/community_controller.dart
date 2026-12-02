import 'package:flutter/foundation.dart';

import '../../core/api_exception.dart';
import 'community_models.dart';
import 'community_repository.dart';
import 'post_feed.dart';

/// Tab Community: tiga bagian (Untukmu, Komunitasku, Jelajahi).
class CommunityController extends ChangeNotifier {
  CommunityController(this._repo) {
    forYou = PostFeed(_repo, (p) => _repo.feed('for_you', p));
    mine = PostFeed(_repo, (p) => _repo.feed('mine', p));
    forYou.addListener(notifyListeners);
    mine.addListener(notifyListeners);
  }

  final CommunityRepository _repo;
  late final PostFeed forYou;
  late final PostFeed mine;
  bool _disposed = false;

  bool communitiesLoading = true;
  String? communitiesError;
  List<CommunityInfo> communities = const [];
  String query = '';

  List<CommunityInfo> get joined => communities.where((c) => c.isMember).toList();

  List<CommunityInfo> get filtered {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return communities;
    return communities
        .where((c) =>
            c.name.toLowerCase().contains(q) ||
            (c.description ?? '').toLowerCase().contains(q) ||
            (c.fieldName ?? '').toLowerCase().contains(q))
        .toList();
  }

  void setQuery(String v) {
    query = v;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    forYou.dispose();
    mine.dispose();
    super.dispose();
  }

  Future<void> loadCommunities({bool silent = false}) async {
    if (!silent) {
      communitiesLoading = true;
      communitiesError = null;
      notifyListeners();
    }
    try {
      communities = await _repo.communities();
      communitiesError = null;
    } on ApiException catch (e) {
      if (!silent || communities.isEmpty) communitiesError = e.message;
    }
    communitiesLoading = false;
    notifyListeners();
  }

  Future<void> loadAll({bool silent = false}) => Future.wait([
        loadCommunities(silent: silent),
        forYou.load(silent: silent),
        mine.load(silent: silent),
      ]);

  Future<void> refreshFeeds() => Future.wait([forYou.load(silent: true), mine.load(silent: true)]);

  /// Join/Leave: berubah langsung di layar, dikembalikan bila gagal. Mengembalikan pesan error atau null.
  Future<String?> setMember(CommunityInfo c, bool join) async {
    final prevMember = c.isMember;
    final prevCount = c.membersCount;
    c.isMember = join;
    c.membersCount += join ? 1 : -1;
    notifyListeners();
    try {
      if (join) {
        await _repo.join(c.id);
      } else {
        await _repo.leave(c.id);
      }
      refreshFeeds(); // feed berubah mengikuti keanggotaan
      return null;
    } on ApiException catch (e) {
      c.isMember = prevMember;
      c.membersCount = prevCount;
      notifyListeners();
      return e.message;
    }
  }
}
