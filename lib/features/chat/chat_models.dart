import 'package:file_picker/file_picker.dart';

import '../../core/config.dart';

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
bool _bool(dynamic v) => v == true || v == 1;
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from(v as Map);

String? _avatarUrl(String? path) => (path == null || path.isEmpty) ? null : '${AppConfig.storageBaseUrl}/$path';

/// Lawan bicara (atau hasil pencarian pengguna).
class ChatUser {
  ChatUser({required this.id, required this.name, this.username, this.avatarPath, this.role, this.muted = false});

  final int id;
  final String name;
  final String? username;
  final String? avatarPath;

  /// Peran di grup: owner | admin | member (null di chat pribadi / hasil pencarian).
  final String? role;
  final bool muted;

  String? get avatarUrl => _avatarUrl(avatarPath);

  factory ChatUser.fromJson(Map<String, dynamic> j) {
    // Dari /conversations: profil bersarang di `profile`. Dari /users/search: langsung di atas.
    final p = j['profile'] is Map ? _map(j['profile']) : const <String, dynamic>{};
    final pivot = j['pivot'] is Map ? _map(j['pivot']) : const <String, dynamic>{};
    return ChatUser(
      role: pivot['role'] as String?,
      muted: _bool(pivot['is_muted']),
      id: j['id'] as int,
      name: (j['name'] ?? 'Pengguna') as String,
      username: (p['username'] ?? j['username']) as String?,
      avatarPath: (p['avatar_path'] ?? j['avatar_path']) as String?,
    );
  }
}

class ChatAttachment {
  ChatAttachment({this.id = 0, this.messageId = 0, required this.name, required this.mime, required this.size, this.available = true, this.local});

  final int id;
  final int messageId;

  /// Berkas lokal untuk pesan yang belum terkirim (dipakai kirim ulang).
  final PlatformFile? local;
  final String name;
  final String mime;
  final int size;

  /// false bila server sudah menghapus berkasnya (sudah diunduh penerima / kedaluwarsa).
  final bool available;

  bool get isImage => mime.startsWith('image/');

  factory ChatAttachment.fromJson(Map<String, dynamic> j) => ChatAttachment(
        id: (j['id'] as num?)?.toInt() ?? 0,
        messageId: (j['message_id'] as num?)?.toInt() ?? 0,
        name: (j['original_name'] ?? 'Lampiran') as String,
        mime: (j['mime_type'] ?? '') as String,
        size: (j['file_size'] as num?)?.toInt() ?? 0,
        available: j['file_deleted_at'] == null,
      );
}

enum SendState { sent, sending, failed }

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.senderId,
    this.senderName,
    required this.type,
    this.body,
    this.sentAt,
    this.replyToId,
    this.replyBody,
    this.replySenderId,
    this.attachments = const [],
    this.readByOther = false,
    this.state = SendState.sent,
    this.queued = false,
  });

  /// Pesan yang belum sampai ke server memakai id negatif sementara.
  int id;
  final int? senderId;
  final String? senderName;
  final String type;
  final String? body;
  final DateTime? sentAt;
  final int? replyToId;
  final String? replyBody;
  final int? replySenderId;
  final List<ChatAttachment> attachments;
  bool readByOther;
  SendState state;

  /// Pesan teks yang menunggu koneksi; dikirim otomatis begitu online.
  bool queued;

  bool get isPending => id < 0;

  /// Teks ringkas untuk daftar chat / kutipan balasan.
  String get preview {
    final b = (body ?? '').trim();
    if (b.isNotEmpty) return b;
    if (type == 'image') return 'Foto';
    if (type == 'document') return 'Dokumen';
    return 'Pesan';
  }

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    final reply = j['reply_to'] is Map ? _map(j['reply_to']) : null;
    final reads = j['reads'];
    return ChatMessage(
      id: j['id'] as int,
      senderId: (j['sender_id'] as num?)?.toInt(),
      senderName: j['sender'] is Map ? _map(j['sender'])['name'] as String? : null,
      type: (j['message_type'] ?? 'text') as String,
      body: j['body'] as String?,
      sentAt: _date(j['sent_at']),
      replyToId: (j['reply_to_message_id'] as num?)?.toInt(),
      replyBody: reply == null ? null : (reply['body'] as String?),
      replySenderId: reply == null ? null : (reply['sender_id'] as num?)?.toInt(),
      attachments: ((j['attachments'] ?? const []) as List).map((e) => ChatAttachment.fromJson(_map(e))).toList(),
      readByOther: _bool(j['read_by_other']) || (reads is List && reads.isNotEmpty),
    );
  }
}

class ConversationItem {
  ConversationItem({
    required this.id,
    required this.type,
    this.title,
    this.other,
    this.last,
    this.unread = 0,
    this.description,
    this.members = const [],
    this.myId = 0,
    this.communityId,
    this.membersTotal,
    this.creatorName,
  });

  final int id;
  final String type; // direct | group
  final String? title;
  final ChatUser? other;
  ChatMessage? last;
  int unread;
  final String? description;

  /// Semua anggota (termasuk kamu) beserta perannya; terisi untuk grup.
  final List<ChatUser> members;
  final int myId;

  /// Terisi untuk grup bawaan komunitas.
  final int? communityId;
  final int? membersTotal;
  final String? creatorName;

  bool get isGroup => type == 'group';
  bool get isCommunityGroup => communityId != null;
  int get memberCount => members.isNotEmpty ? members.length : (membersTotal ?? 0);

  ChatUser? get me {
    for (final u in members) {
      if (u.id == myId) return u;
    }
    return null;
  }

  /// owner | admin | member, atau null bila kamu bukan anggota (mis. admin MIND-HUB yang memoderasi).
  String? get myRole => me?.role;
  bool get canManage => myRole == 'owner' || myRole == 'admin';
  bool get muted => me?.muted ?? false;

  String? nameOf(int? id) {
    if (id == null) return null;
    for (final u in members) {
      if (u.id == id) return u.name;
    }
    return null;
  }

  /// Baris pratinjau di daftar chat; di grup diawali nama pengirim.
  String get previewLine {
    final l = last;
    if (l == null) return 'Belum ada pesan';
    if (isGroup && l.type != 'system' && l.senderId != myId) {
      final n = (l.senderName ?? nameOf(l.senderId) ?? '').split(' ').first;
      if (n.isNotEmpty) return '$n: ${l.preview}';
    }
    return l.preview;
  }

  String get displayName => type == 'direct' ? (other?.name ?? 'Pengguna') : (title ?? 'Grup');

  factory ConversationItem.fromJson(Map<String, dynamic> j, int myId) {
    final users = ((j['users'] ?? const []) as List).map((e) => ChatUser.fromJson(_map(e))).toList();
    final others = users.where((u) => u.id != myId);
    final lastJson = j['latest_message'];
    ChatMessage? last;
    if (lastJson is Map) {
      final m = _map(lastJson);
      // `reads` di sini hanya berisi pembaca; hitung "dibaca lawan" tanpa diri sendiri.
      final reads = (m['reads'] is List) ? m['reads'] as List : const [];
      m['read_by_other'] = reads.any((r) => r is Map && r['user_id'] != myId);
      last = ChatMessage.fromJson(m);
    }
    return ConversationItem(
      id: j['id'] as int,
      type: (j['conversation_type'] ?? 'direct') as String,
      title: j['title'] as String?,
      other: others.isEmpty ? null : others.first,
      last: last,
      unread: (j['unread_count'] as num?)?.toInt() ?? 0,
      description: j['description'] as String?,
      members: users,
      myId: myId,
      communityId: (j['community_id'] as num?)?.toInt(),
      membersTotal: (j['members_count'] as num?)?.toInt(),
      creatorName: j['creator'] is Map ? _map(j['creator'])['name'] as String? : null,
    );
  }
}
