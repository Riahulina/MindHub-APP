import '../../core/config.dart';

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from(v as Map);

bool _bool(dynamic v) => v == true || v == 1;

/// 860 -> "860", 1240 -> "1,2 rb"
String memberLabel(int n) {
  if (n < 1000) return '$n';
  final s = (n / 1000).toStringAsFixed(1);
  return '${(s.endsWith('.0') ? s.substring(0, s.length - 2) : s).replaceAll('.', ',')} rb';
}

String fileSizeLabel(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String communityPostTypeLabel(String t) {
  switch (t) {
    case 'question':
      return 'Pertanyaan';
    case 'experience':
      return 'Pengalaman';
    case 'project':
      return 'Project';
    default:
      return 'Diskusi';
  }
}

const communityPostTypes = ['discussion', 'question', 'experience', 'project'];

class PageResult<T> {
  PageResult(this.items, this.page, this.lastPage);

  final List<T> items;
  final int page;
  final int lastPage;

  bool get hasMore => page < lastPage;
}

class CommunityInfo {
  CommunityInfo({
    required this.id,
    required this.name,
    this.description,
    this.fieldName,
    this.fieldIcon,
    required this.membersCount,
    required this.isMember,
    this.mode = 'open',
    this.commentsEnabled = true,
  });

  final int id;
  final String name;
  final String? description;
  final String? fieldName;
  final String? fieldIcon;
  int membersCount;
  bool isMember;

  /// open | announcement (hanya admin yang memposting)
  String mode;
  bool commentsEnabled;

  bool get announcementOnly => mode == 'announcement';

  factory CommunityInfo.fromJson(Map<String, dynamic> j) {
    final field = j['field'] is Map ? _map(j['field']) : <String, dynamic>{};
    return CommunityInfo(
      id: j['id'] as int,
      name: j['name'] as String,
      description: j['description'] as String?,
      fieldName: field['name'] as String?,
      fieldIcon: field['icon'] as String?,
      membersCount: (j['members_count'] ?? 0) as int,
      isMember: _bool(j['is_member']),
      mode: (j['mode'] ?? 'open') as String,
      commentsEnabled: j.containsKey('comments_enabled') ? _bool(j['comments_enabled']) : true,
    );
  }
}

class PostFile {
  PostFile({required this.id, required this.name, required this.size, this.path});

  final int id;
  final String name;
  final int size;
  final String? path;

  bool get isImage {
    final n = name.toLowerCase();
    return n.endsWith('.jpg') || n.endsWith('.jpeg') || n.endsWith('.png') || n.endsWith('.webp') || n.endsWith('.gif');
  }

  String? get url => (path == null || path!.isEmpty) ? null : '${AppConfig.storageBaseUrl}/$path';

  factory PostFile.fromJson(Map<String, dynamic> j) => PostFile(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['file_name'] ?? 'berkas') as String,
        size: ((j['file_size'] ?? 0) as num).toInt(),
        path: j['file_path'] as String?,
      );
}

class CommunityPost {
  CommunityPost({
    required this.id,
    required this.communityId,
    this.communityName,
    this.fieldName,
    this.fieldIcon,
    required this.postType,
    required this.content,
    this.createdAt,
    required this.authorId,
    required this.authorName,
    this.authorUsername,
    required this.files,
    required this.likesCount,
    required this.commentsCount,
    required this.liked,
    this.isMember,
    this.isPinned = false,
    this.commentsEnabled,
  });

  final int id;
  final int communityId;
  final String? communityName;
  final String? fieldName;
  final String? fieldIcon;
  final String postType;
  final String content;
  final DateTime? createdAt;
  final int authorId;
  final String authorName;
  final String? authorUsername;
  final List<PostFile> files;

  // Bisa berubah karena interaksi pengguna.
  int likesCount;
  int commentsCount;
  bool liked;

  bool isPinned;

  /// Hanya terisi dari halaman detail.
  bool? isMember;
  bool? commentsEnabled;

  factory CommunityPost.fromJson(Map<String, dynamic> j) {
    final user = j['user'] is Map ? _map(j['user']) : <String, dynamic>{};
    final profile = user['profile'] is Map ? _map(user['profile']) : <String, dynamic>{};
    final community = j['community'] is Map ? _map(j['community']) : <String, dynamic>{};
    final field = community['field'] is Map ? _map(community['field']) : <String, dynamic>{};
    return CommunityPost(
      id: j['id'] as int,
      communityId: j['community_id'] as int,
      communityName: community['name'] as String?,
      fieldName: field['name'] as String?,
      fieldIcon: field['icon'] as String?,
      postType: (j['post_type'] ?? 'discussion') as String,
      content: (j['content'] ?? '') as String,
      createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'].toString()) : null,
      authorId: (user['id'] ?? 0) as int,
      authorName: (user['name'] ?? 'Pengguna') as String,
      authorUsername: profile['username'] as String?,
      files: ((j['attachments'] ?? const []) as List).map((e) => PostFile.fromJson(_map(e))).toList(),
      likesCount: (j['likes_count'] ?? 0) as int,
      commentsCount: (j['comments_count'] ?? 0) as int,
      liked: _bool(j['liked_by_me']),
      isMember: j.containsKey('is_member') ? _bool(j['is_member']) : null,
      isPinned: _bool(j['is_pinned']),
      commentsEnabled: j.containsKey('comments_enabled') ? _bool(j['comments_enabled']) : null,
    );
  }
}

class CommentItem {
  CommentItem({
    required this.id,
    required this.content,
    this.createdAt,
    required this.authorId,
    required this.authorName,
    required this.replies,
  });

  final int id;
  final String content;
  final DateTime? createdAt;
  final int authorId;
  final String authorName;
  final List<CommentItem> replies;

  factory CommentItem.fromJson(Map<String, dynamic> j) {
    final user = j['user'] is Map ? _map(j['user']) : <String, dynamic>{};
    return CommentItem(
      id: j['id'] as int,
      content: (j['content'] ?? '') as String,
      createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'].toString()) : null,
      authorId: (user['id'] ?? 0) as int,
      authorName: (user['name'] ?? 'Pengguna') as String,
      replies: ((j['replies'] ?? const []) as List).map((e) => CommentItem.fromJson(_map(e))).toList(),
    );
  }
}
