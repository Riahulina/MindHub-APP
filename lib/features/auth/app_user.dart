import '../../core/config.dart';

class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.username,
    this.bio,
    this.university,
    this.major,
    this.semester,
    this.avatarPath,
    this.visibility = 'public',
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String? username;
  final String? bio;
  final String? university;
  final String? major;
  final int? semester;
  final String? avatarPath;

  /// public | members | private
  final String visibility;

  bool get isAdmin => role == 'admin';
  String get firstName => name.trim().split(' ').first;

  /// Alamat gambar avatar (disk `public` Laravel), atau null bila belum punya.
  String? get avatarUrl => avatarPath == null || avatarPath!.isEmpty ? null : '${AppConfig.storageBaseUrl}/$avatarPath';

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final p = j['profile'] is Map ? Map<String, dynamic>.from(j['profile'] as Map) : <String, dynamic>{};
    return AppUser(
      id: j['id'] as int,
      name: j['name'] as String,
      email: j['email'] as String,
      role: (j['role'] ?? 'user') as String,
      username: p['username'] as String?,
      bio: p['bio'] as String?,
      university: p['university'] as String?,
      major: p['major'] as String?,
      semester: (p['semester'] as num?)?.toInt(),
      avatarPath: p['avatar_path'] as String?,
      visibility: (p['profile_visibility'] ?? 'public') as String,
    );
  }
}
