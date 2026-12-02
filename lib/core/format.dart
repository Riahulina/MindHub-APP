/// "2 jam lalu", "3 hari lalu", dst.
String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  final l = d.toLocal();
  return '${l.day}/${l.month}/${l.year}';
}

String postTypeLabel(String type) {
  switch (type) {
    case 'material':
      return 'Materi';
    case 'tutorial':
      return 'Tutorial';
    case 'reference':
      return 'Referensi';
    case 'project':
      return 'Project';
    default:
      return type;
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _two(int n) => n.toString().padLeft(2, '0');

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "16.20" (jam dengan titik, gaya desain).
String clockTime(DateTime d) {
  final l = d.toLocal();
  return '${_two(l.hour)}.${_two(l.minute)}';
}

/// Waktu di daftar chat: hari ini "16.20", kemarin "Kemarin", 6 hari terakhir "Senin", selebihnya "3/11/2026".
String chatListTime(DateTime? d) {
  if (d == null) return '';
  final l = d.toLocal();
  final now = DateTime.now();
  if (_sameDay(l, now)) return clockTime(l);
  if (_sameDay(l, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  if (now.difference(l).inDays < 7) return _hari[l.weekday - 1];
  return '${l.day}/${l.month}/${l.year}';
}

/// Pemisah tanggal di dalam percakapan: "Hari ini", "Kemarin", "12 Nov 2026".
String chatDayLabel(DateTime d) {
  final l = d.toLocal();
  final now = DateTime.now();
  if (_sameDay(l, now)) return 'Hari ini';
  if (_sameDay(l, now.subtract(const Duration(days: 1)))) return 'Kemarin';
  return '${l.day} ${_bulan[l.month - 1]} ${l.year}';
}

bool isSameDay(DateTime a, DateTime b) => _sameDay(a.toLocal(), b.toLocal());

String chatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
