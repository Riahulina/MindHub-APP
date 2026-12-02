int _i(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);

/// Satu item portofolio (badge / sertifikat / proyek).
class PortfolioItem {
  PortfolioItem({
    required this.source,
    required this.sourceId,
    required this.title,
    this.subtitle,
    this.date,
    this.entryId,
    this.isPublic = false,
  });

  final String source; // badge | certificate | project
  final int sourceId;
  final String title;
  final String? subtitle;
  final String? date;
  final int? entryId; // null = baru rekomendasi, belum masuk portofolio
  bool isPublic;

  factory PortfolioItem.fromJson(Map<String, dynamic> j) => PortfolioItem(
        source: '${j['source']}',
        sourceId: _i(j['source_id']),
        title: '${j['title'] ?? ''}',
        subtitle: j['subtitle'] as String?,
        date: j['date'] as String?,
        entryId: j['id'] == null ? null : _i(j['id']),
        isPublic: j['is_public'] == true,
      );

  String get sourceLabel => switch (source) {
        'badge' => 'Badge',
        'certificate' => 'Sertifikat',
        _ => 'Proyek',
      };
}

class BadgeInfo {
  BadgeInfo({required this.id, required this.title, this.description});

  final int id;
  final String title;
  final String? description;

  factory BadgeInfo.fromJson(Map<String, dynamic> j) =>
      BadgeInfo(id: _i(j['id']), title: '${j['title'] ?? ''}', description: j['description'] as String?);
}
