import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/api_exception.dart';
import '../../core/file_cache.dart';
import 'chat_models.dart';

class ChatRepository {
  ChatRepository(this._api, this.myId);

  final ApiClient _api;
  final int myId;
  Dio get _dio => _api.dio;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<ConversationItem>> conversations() => _guard(() async {
        final res = await _dio.get('/conversations');
        final list = (res.data as Map)['data'] as List;
        return list.map((e) => ConversationItem.fromJson(Map<String, dynamic>.from(e as Map), myId)).toList();
      });

  Future<ConversationItem> conversation(int id) => _guard(() async {
        final res = await _dio.get('/conversations/$id');
        return ConversationItem.fromJson(Map<String, dynamic>.from(res.data as Map), myId);
      });

  Future<List<ChatUser>> searchUsers(String q) => _guard(() async {
        final res = await _dio.get('/users/search', queryParameters: {'q': q});
        return (res.data as List).map((e) => ChatUser.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  /// Mulai chat langsung; server memakai percakapan lama bila sudah ada.
  Future<ConversationItem> startDirect(int userId) => _guard(() async {
        final res = await _dio.post('/conversations/direct', data: {'user_id': userId});
        return ConversationItem.fromJson(Map<String, dynamic>.from(res.data as Map), myId);
      });

  /// Satu halaman pesan (terbaru dulu). Halaman 1 = pesan paling baru.
  Future<({List<ChatMessage> items, bool hasMore})> messages(int conversationId, {int page = 1}) => _guard(() async {
        final res = await _dio.get('/conversations/$conversationId/messages', queryParameters: {'page': page});
        final m = res.data as Map;
        final items = (m['data'] as List).map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        final last = (m['last_page'] as num?)?.toInt() ?? 1;
        return (items: items, hasMore: page < last);
      });

  Future<ChatMessage> send(int conversationId, String body, {int? replyToId, PlatformFile? file}) => _guard(() async {
        final Object data = file == null
            ? {
                'body': body,
                if (replyToId != null) 'reply_to_message_id': replyToId,
              }
            : FormData.fromMap({
                if (body.isNotEmpty) 'body': body,
                if (replyToId != null) 'reply_to_message_id': replyToId,
                'attachment': await multipartFrom(file),
              });
        final res = await _dio.post('/conversations/$conversationId/messages', data: data);
        return ChatMessage.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> markRead(int conversationId) => _guard(() async {
        await _dio.post('/conversations/$conversationId/read');
      });

  Future<void> deleteMessage(int messageId) => _guard(() async {
        await _dio.delete('/messages/$messageId');
      });

  // ---- grup ----
  ConversationItem _conv(dynamic data) => ConversationItem.fromJson(Map<String, dynamic>.from(data as Map), myId);

  Future<ConversationItem> createGroup(String title, String description, List<int> memberIds) => _guard(() async {
        final res = await _dio.post('/groups', data: {
          'title': title,
          if (description.isNotEmpty) 'description': description,
          'member_ids': memberIds,
        });
        return _conv(res.data);
      });

  Future<ConversationItem> updateGroup(int id, {String? title, String? description}) => _guard(() async {
        final res = await _dio.post('/conversations/$id/group', data: {
          if (title != null) 'title': title,
          if (description != null) 'description': description,
        });
        return _conv(res.data);
      });

  Future<ConversationItem> addMembers(int id, List<int> userIds) => _guard(() async {
        final res = await _dio.post('/conversations/$id/members', data: {'user_ids': userIds});
        return _conv(res.data);
      });

  Future<ConversationItem> removeMember(int id, int userId) => _guard(() async {
        final res = await _dio.delete('/conversations/$id/members/$userId');
        return _conv(res.data);
      });

  Future<ConversationItem> setRole(int id, int userId, String role) => _guard(() async {
        final res = await _dio.post('/conversations/$id/members/$userId/role', data: {'role': role});
        return _conv(res.data);
      });

  Future<void> leaveGroup(int id) => _guard(() async {
        await _dio.post('/conversations/$id/leave');
      });

  Future<void> setMuted(int id, bool muted) => _guard(() async {
        await _dio.post('/conversations/$id/mute', data: {'muted': muted});
      });

  /// Admin MIND-HUB: semua grup untuk moderasi.
  Future<({List<ConversationItem> items, bool hasMore})> adminGroups({String q = '', int page = 1}) => _guard(() async {
        final res = await _dio.get('/admin/groups', queryParameters: {if (q.isNotEmpty) 'q': q, 'page': page});
        final m = res.data as Map;
        final items = (m['data'] as List).map((e) => _conv(e)).toList();
        final last = (m['last_page'] as num?)?.toInt() ?? 1;
        return (items: items, hasMore: page < last);
      });
}
