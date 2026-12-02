import '../auth/app_user.dart';

class ProfileStats {
  const ProfileStats({this.materials = 0, this.projects = 0, this.discussions = 0});

  final int materials;
  final int projects;
  final int discussions;

  factory ProfileStats.fromJson(dynamic j) {
    if (j is! Map) return const ProfileStats();
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return ProfileStats(
      materials: n('materials_completed'),
      projects: n('projects'),
      discussions: n('discussions'),
    );
  }
}

class ProfileData {
  ProfileData({required this.user, required this.stats});

  final AppUser user;
  final ProfileStats stats;

  factory ProfileData.fromJson(Map<String, dynamic> j) => ProfileData(
        user: AppUser.fromJson(j),
        stats: ProfileStats.fromJson(j['stats']),
      );
}
