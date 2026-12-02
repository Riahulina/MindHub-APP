import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import 'models.dart';

class HomeRepository {
  HomeRepository(this._api);

  final ApiClient _api;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<FieldProgress>> progress() => _guard(() async {
        final res = await _dio.get('/progress/summary');
        return (res.data as List)
            .map((e) => FieldProgress.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });

  Future<List<LearningPost>> posts({List<int>? fieldIds, String sort = 'latest', int perPage = 10}) =>
      _guard(() async {
        final res = await _dio.get('/learning-posts', queryParameters: {
          if (fieldIds != null && fieldIds.isNotEmpty) 'field_ids[]': fieldIds,
          'sort': sort,
          'per_page': perPage,
        });
        final list = (res.data as Map)['data'] as List;
        return list.map((e) => LearningPost.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<LearningPost> post(int id) => _guard(() async {
        final res = await _dio.get('/learning-posts/$id');
        return LearningPost.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<({bool liked, int count})> toggleLike(int id) => _guard(() async {
        final res = await _dio.post('/learning-posts/$id/like');
        final m = res.data as Map;
        return (liked: m['liked'] == true, count: (m['likes_count'] ?? 0) as int);
      });

  Future<bool> toggleBookmark(int id) => _guard(() async {
        final res = await _dio.post('/learning-posts/$id/bookmark');
        return (res.data as Map)['bookmarked'] == true;
      });
}
