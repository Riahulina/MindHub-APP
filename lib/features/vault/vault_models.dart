class VaultItem {
  VaultItem({required this.id, required this.name, required this.mime, required this.size, this.createdAt});

  final int id;
  final String name;
  final String mime;
  final int size;
  final DateTime? createdAt;

  bool get isImage => mime.startsWith('image/');

  factory VaultItem.fromJson(Map<String, dynamic> j) => VaultItem(
        id: j['id'] as int,
        name: (j['original_name'] ?? 'Dokumen') as String,
        mime: (j['mime_type'] ?? '') as String,
        size: (j['file_size'] as num?)?.toInt() ?? 0,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'].toString()) : null,
      );
}

/// Vault terkunci (sesi habis / belum dibuka).
class VaultLockedException implements Exception {
  @override
  String toString() => 'Vault terkunci.';
}

/// Catatan pribadi. Di daftar, [body] hanya berisi cuplikan; isi lengkap diambil saat catatan dibuka.
class VaultNote {
  VaultNote({required this.id, required this.title, required this.body, this.updatedAt});

  final int id;
  final String title;
  final String body;
  final DateTime? updatedAt;

  factory VaultNote.fromJson(Map<String, dynamic> j) => VaultNote(
        id: j['id'] as int,
        title: (j['title'] ?? '') as String,
        body: (j['body'] ?? j['preview'] ?? '') as String,
        updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at'].toString())?.toLocal() : null,
      );
}
