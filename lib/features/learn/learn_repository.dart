import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../home/models.dart';
import 'learn_models.dart';

class LearnRepository {
  LearnRepository(this._api);

  final ApiClient _api;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<FieldInfo>> fields() => _guard(() async {
        final res = await _dio.get('/fields');
        return (res.data as List).map((e) => FieldInfo.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<List<FieldProgress>> progress() => _guard(() async {
        final res = await _dio.get('/progress/summary');
        return (res.data as List).map((e) => FieldProgress.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<void> addField(int id) => _guard(() async {
        await _dio.post('/my-fields', data: {
          'field_ids': [id],
        });
      });

  Future<void> removeField(int id) => _guard(() async {
        await _dio.delete('/my-fields/$id');
      });

  Future<List<RoadmapSummary>> roadmaps(int fieldId) => _guard(() async {
        final res = await _dio.get('/roadmaps', queryParameters: {'field_id': fieldId});
        return (res.data as List).map((e) => RoadmapSummary.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<RoadmapDetail> roadmap(int id) => _guard(() async {
        final res = await _dio.get('/roadmaps/$id');
        return RoadmapDetail.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> setProgress(int materialId, String status) => _guard(() async {
        await _dio.put('/materials/$materialId/progress', data: {'status': status});
      });

  Future<List<ActivityItem>> history() => _guard(() async {
        final res = await _dio.get('/progress/history');
        final list = (res.data as Map)['data'] as List;
        return list.map((e) => ActivityItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });
}
