import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../auth/app_user.dart';
import '../home/models.dart';
import '../learn/learn_models.dart';
import '../learn/learn_repository.dart';
import 'profile_models.dart';

class ProfileRepository {
  ProfileRepository(this._api) : _learn = LearnRepository(_api);

  final ApiClient _api;
  final LearnRepository _learn;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<ProfileData> me() => _guard(() async {
        final res = await _dio.get('/profile');
        return ProfileData.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  /// Simpan perubahan profil. Server memvalidasi (mis. username sudah dipakai -> 422 per kolom).
  Future<AppUser> update(Map<String, dynamic> data) => _guard(() async {
        final res = await _dio.post('/profile', data: data);
        return AppUser.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<List<FieldProgress>> progress() => _guard(() async {
        final res = await _dio.get('/progress/summary');
        return (res.data as List).map((e) => FieldProgress.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  // Pemilihan bidang memakai endpoint yang sama dengan tab Class.
  Future<List<FieldInfo>> fields() => _learn.fields();
  Future<void> addField(int id) => _learn.addField(id);
  Future<void> removeField(int id) => _learn.removeField(id);

  Future<List<LearningPost>> bookmarks() => _guard(() async {
        final res = await _dio.get('/learning-posts/bookmarks');
        final list = (res.data as Map)['data'] as List;
        return list.map((e) {
          final p = LearningPost.fromJson(Map<String, dynamic>.from(e as Map));
          p.bookmarked = true; // semua yang ada di daftar ini pasti sudah di-bookmark
          return p;
        }).toList();
      });
}
