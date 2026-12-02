import '../../core/format.dart';

bool _bool(dynamic v) => v == true || v == 1;

class LearningPost {
  LearningPost({
    required this.id,
    required this.title,
    required this.content,
    required this.postType,
    required this.authorName,
    this.authorUsername,
    this.fieldName,
    this.publishedAt,
    required this.likesCount,
    required this.liked,
    required this.bookmarked,
  });

  final int id;
  final String title;
  final String content;
  final String postType;
  final String authorName;
  final String? authorUsername;
  final String? fieldName;
  final DateTime? publishedAt;

  // Bisa berubah karena interaksi pengguna (optimistic update).
  int likesCount;
  bool liked;
  bool bookmarked;

  String get initials => initialsOf(authorName);

  /// Cuplikan isi untuk kartu: tanpa tanda markdown sederhana.
  String get preview => content
      .replaceAll(RegExp(r'[#*`>]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  factory LearningPost.fromJson(Map<String, dynamic> j) {
    final user = j['user'] is Map ? Map<String, dynamic>.from(j['user'] as Map) : <String, dynamic>{};
    final profile = user['profile'] is Map ? Map<String, dynamic>.from(user['profile'] as Map) : <String, dynamic>{};
    final field = j['field'] is Map ? Map<String, dynamic>.from(j['field'] as Map) : <String, dynamic>{};
    return LearningPost(
      id: j['id'] as int,
      title: j['title'] as String,
      content: (j['content'] ?? '') as String,
      postType: (j['post_type'] ?? 'material') as String,
      authorName: (user['name'] ?? 'Pengguna') as String,
      authorUsername: profile['username'] as String?,
      fieldName: field['name'] as String?,
      publishedAt: j['published_at'] != null ? DateTime.tryParse(j['published_at'] as String) : null,
      likesCount: (j['likes_count'] ?? 0) as int,
      liked: _bool(j['liked_by_me']),
      bookmarked: _bool(j['bookmarked_by_me']),
    );
  }
}

class FieldProgress {
  FieldProgress({
    required this.fieldId,
    required this.name,
    required this.total,
    required this.completed,
    required this.percentage,
  });

  final int fieldId;
  final String name;
  final int total;
  final int completed;
  final double percentage;

  factory FieldProgress.fromJson(Map<String, dynamic> j) => FieldProgress(
        fieldId: j['field_id'] as int,
        name: j['field_name'] as String,
        total: (j['total_materials'] ?? 0) as int,
        completed: (j['completed_materials'] ?? 0) as int,
        percentage: ((j['percentage'] ?? 0) as num).toDouble(),
      );
}
