import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import 'ai_models.dart';

class AiRepository {
  AiRepository(this._api);

  final ApiClient _api;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<AiConversationSummary>> conversations() => _guard(() async {
        final res = await _dio.get('/ai/conversations');
        return ((res.data as Map)['data'] as List)
            .map((e) => AiConversationSummary.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });

  Future<int> create() => _guard(() async {
        final res = await _dio.post('/ai/conversations');
        return (res.data as Map)['id'] as int;
      });

  Future<List<AiMessage>> messages(int id) => _guard(() async {
        final res = await _dio.get('/ai/conversations/$id');
        return ((res.data as Map)['messages'] as List)
            .map((e) => AiMessage.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });

  /// Jawaban AI bisa memakan waktu, jadi batas tunggu dinaikkan untuk request ini.
  Future<({AiMessage user, AiMessage assistant})> send(int id, String content, {PlatformFile? file}) => _guard(() async {
        final Object data = file == null
            ? {'content': content}
            : FormData.fromMap({
                if (content.isNotEmpty) 'content': content,
                'attachment': await multipartFrom(file),
              });
        final res = await _dio.post(
          '/ai/conversations/$id/messages',
          data: data,
          options: Options(receiveTimeout: const Duration(seconds: 70)),
        );
        final m = res.data as Map;
        return (
          user: AiMessage.fromJson(Map<String, dynamic>.from(m['user_message'] as Map)),
          assistant: AiMessage.fromJson(Map<String, dynamic>.from(m['assistant_message'] as Map)),
        );
      });

  Future<void> delete(int id) => _guard(() async {
        await _dio.delete('/ai/conversations/$id');
      });
}
