import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import 'community_models.dart';

class CommunityRepository {
  CommunityRepository(this._api);

  final ApiClient _api;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  PageResult<CommunityPost> _posts(dynamic data) {
    final m = data as Map;
    final list = (m['data'] as List).map((e) => CommunityPost.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    return PageResult(list, (m['current_page'] ?? 1) as int, (m['last_page'] ?? 1) as int);
  }

  // ---- komunitas ----
  Future<List<CommunityInfo>> communities() => _guard(() async {
        final res = await _dio.get('/communities');
        return (res.data as List).map((e) => CommunityInfo.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<CommunityInfo> community(int id) => _guard(() async {
        final res = await _dio.get('/communities/$id');
        return CommunityInfo.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> join(int id) => _guard(() async {
        await _dio.post('/communities/$id/join');
      });

  /// Masuk (lagi) ke grup chat komunitas; mengembalikan id percakapan.
  Future<int> openGroup(int communityId) => _guard(() async {
        final res = await _dio.post('/communities/$communityId/group/join');
        return ((res.data as Map)['conversation_id'] as num).toInt();
      });

  Future<void> leave(int id) => _guard(() async {
        await _dio.delete('/communities/$id/leave');
      });

  // ---- posting ----
  Future<PageResult<CommunityPost>> feed(String scope, int page) => _guard(() async {
        final res = await _dio.get('/feed', queryParameters: {'scope': scope, 'page': page});
        return _posts(res.data);
      });

  Future<PageResult<CommunityPost>> communityPosts(int communityId, int page) => _guard(() async {
        final res = await _dio.get('/communities/$communityId/posts', queryParameters: {'page': page});
        return _posts(res.data);
      });

  Future<CommunityPost> post(int id) => _guard(() async {
        final res = await _dio.get('/posts/$id');
        return CommunityPost.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> createPost(int communityId, String type, String content, {List<PlatformFile> files = const []}) => _guard(() async {
        if (files.isEmpty) {
          await _dio.post('/communities/$communityId/posts', data: {'post_type': type, 'content': content});
          return;
        }
        final form = FormData.fromMap({'post_type': type, 'content': content});
        for (final f in files) {
          form.files.add(MapEntry('attachments[]', await multipartFrom(f)));
        }
        await _dio.post('/communities/$communityId/posts', data: form);
      });

  Future<void> setPinned(int postId, bool pinned) => _guard(() async {
        if (pinned) {
          await _dio.post('/posts/$postId/pin');
        } else {
          await _dio.delete('/posts/$postId/pin');
        }
      });

  /// Hanya admin MIND-HUB.
  Future<void> updateSettings(int communityId, {String? mode, bool? commentsEnabled}) => _guard(() async {
        await _dio.post('/communities/$communityId/settings', data: {
          if (mode != null) 'mode': mode,
          if (commentsEnabled != null) 'comments_enabled': commentsEnabled,
        });
      });

  Future<void> deletePost(int id) => _guard(() async {
        await _dio.delete('/posts/$id');
      });

  Future<({bool liked, int count})> toggleLike(int id) => _guard(() async {
        final res = await _dio.post('/posts/$id/like');
        final m = res.data as Map;
        return (liked: m['liked'] == true, count: (m['likes_count'] ?? 0) as int);
      });

  // ---- komentar ----
  Future<PageResult<CommentItem>> comments(int postId, int page) => _guard(() async {
        final res = await _dio.get('/posts/$postId/comments', queryParameters: {'page': page});
        final m = res.data as Map;
        final list = (m['data'] as List).map((e) => CommentItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        return PageResult(list, (m['current_page'] ?? 1) as int, (m['last_page'] ?? 1) as int);
      });

  Future<void> addComment(int postId, String content, {int? parentId}) => _guard(() async {
        await _dio.post('/posts/$postId/comments', data: {
          'content': content,
          if (parentId != null) 'parent_comment_id': parentId,
        });
      });

  Future<void> deleteComment(int id) => _guard(() async {
        await _dio.delete('/comments/$id');
      });

  // ---- laporan ----
  Future<void> report(String targetType, int targetId, String reason) => _guard(() async {
        await _dio.post('/reports', data: {'target_type': targetType, 'target_id': targetId, 'reason': reason});
      });
}
