bool _bool(dynamic v) => v == true || v == 1;

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from(v as Map);

class FieldInfo {
  FieldInfo({
    required this.id,
    required this.name,
    this.description,
    this.icon,
    required this.usersCount,
    required this.materialsCount,
    required this.roadmapTitles,
    required this.selected,
  });

  final int id;
  final String name;
  final String? description;
  final String? icon;
  final int usersCount;
  final int materialsCount;
  final List<String> roadmapTitles;
  bool selected;

  int get roadmapsCount => roadmapTitles.length;

  /// Kata pertama nama bidang: "Web", "Mobile", "Cyber", "AI", "UI/UX" (untuk chip filter).
  String get shortName => name.split(RegExp(r'\s+')).first;

  factory FieldInfo.fromJson(Map<String, dynamic> j) => FieldInfo(
        id: j['id'] as int,
        name: j['name'] as String,
        description: j['description'] as String?,
        icon: j['icon'] as String?,
        usersCount: (j['users_count'] ?? 0) as int,
        materialsCount: (j['official_materials_count'] ?? 0) as int,
        roadmapTitles: ((j['roadmaps'] ?? const []) as List).map((e) => (e as Map)['title'].toString()).toList(),
        selected: _bool(j['is_selected']),
      );
}

class RoadmapSummary {
  RoadmapSummary({
    required this.id,
    required this.title,
    this.description,
    required this.difficulty,
    required this.stepsCount,
  });

  final int id;
  final String title;
  final String? description;
  final String difficulty;
  final int stepsCount;

  factory RoadmapSummary.fromJson(Map<String, dynamic> j) => RoadmapSummary(
        id: j['id'] as int,
        title: j['title'] as String,
        description: j['description'] as String?,
        difficulty: (j['difficulty_level'] ?? 'beginner') as String,
        stepsCount: (j['steps_count'] ?? 0) as int,
      );
}

class MaterialItem {
  MaterialItem({
    required this.id,
    required this.title,
    this.description,
    required this.contentType,
    this.externalUrl,
    required this.status,
  });

  final int id;
  final String title;
  final String? description;
  final String contentType;
  final String? externalUrl;

  /// not_started | in_progress | completed. Berubah saat pengguna menandai materi.
  String status;

  bool get completed => status == 'completed';
  bool get inProgress => status == 'in_progress';

  factory MaterialItem.fromJson(Map<String, dynamic> j) {
    final prog = j['progress'];
    String status = 'not_started';
    if (prog is List && prog.isNotEmpty && prog.first is Map) {
      status = ((prog.first as Map)['status'] ?? 'not_started') as String;
    }
    return MaterialItem(
      id: j['id'] as int,
      title: j['title'] as String,
      description: j['description'] as String?,
      contentType: (j['content_type'] ?? 'article') as String,
      externalUrl: j['external_url'] as String?,
      status: status,
    );
  }
}

class RoadmapStepItem {
  RoadmapStepItem({
    required this.id,
    required this.title,
    this.description,
    required this.order,
    this.estimatedHours,
    required this.materials,
  });

  final int id;
  final String title;
  final String? description;
  final int order;
  final int? estimatedHours;
  final List<MaterialItem> materials;

  int get doneCount => materials.where((m) => m.completed).length;
  bool get allDone => materials.isNotEmpty && doneCount == materials.length;

  factory RoadmapStepItem.fromJson(Map<String, dynamic> j) => RoadmapStepItem(
        id: j['id'] as int,
        title: j['title'] as String,
        description: j['description'] as String?,
        order: (j['step_order'] ?? 0) as int,
        estimatedHours: (j['estimated_hours'] as num?)?.toInt(),
        materials: ((j['materials'] ?? const []) as List).map((e) => MaterialItem.fromJson(_map(e))).toList(),
      );
}

class RoadmapDetail {
  RoadmapDetail({
    required this.id,
    required this.title,
    this.description,
    required this.difficulty,
    this.fieldName,
    required this.steps,
  });

  final int id;
  final String title;
  final String? description;
  final String difficulty;
  final String? fieldName;
  final List<RoadmapStepItem> steps;

  int get totalMaterials => steps.fold(0, (a, s) => a + s.materials.length);
  int get completedMaterials => steps.fold(0, (a, s) => a + s.doneCount);
  double get percent => totalMaterials == 0 ? 0 : completedMaterials / totalMaterials * 100;

  factory RoadmapDetail.fromJson(Map<String, dynamic> j) => RoadmapDetail(
        id: j['id'] as int,
        title: j['title'] as String,
        description: j['description'] as String?,
        difficulty: (j['difficulty_level'] ?? 'beginner') as String,
        fieldName: j['field'] is Map ? (j['field'] as Map)['name'] as String? : null,
        steps: ((j['steps'] ?? const []) as List).map((e) => RoadmapStepItem.fromJson(_map(e))).toList(),
      );
}

class ActivityItem {
  ActivityItem({required this.type, this.materialTitle, this.fieldName, this.at});

  final String type;
  final String? materialTitle;
  final String? fieldName;
  final DateTime? at;

  String get label {
    switch (type) {
      case 'material_completed':
        return 'Menyelesaikan materi';
      default:
        return 'Aktivitas belajar';
    }
  }

  /// "Web Development" -> "Web Dev"
  String get fieldShort => (fieldName ?? '').replaceAll('Development', 'Dev');

  factory ActivityItem.fromJson(Map<String, dynamic> j) => ActivityItem(
        type: (j['activity_type'] ?? '') as String,
        materialTitle: j['material'] is Map ? (j['material'] as Map)['title'] as String? : null,
        fieldName: j['field'] is Map ? (j['field'] as Map)['name'] as String? : null,
        at: j['activity_at'] != null ? DateTime.tryParse(j['activity_at'].toString()) : null,
      );
}
