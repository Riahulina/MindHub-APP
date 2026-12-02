import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Warna & ikon per bidang, mengikuti desain (kunci = kolom `icon` dari server).
Color fieldColor(String? icon) {
  switch (icon) {
    case 'smartphone':
      return const Color(0xFF8B5CF6);
    case 'shield':
      return AppColors.green;
    case 'brain':
      return const Color(0xFFF59E0B);
    case 'palette':
      return const Color(0xFFEC4899);
    case 'globe':
    default:
      return AppColors.blue;
  }
}

IconData fieldIcon(String? icon) {
  switch (icon) {
    case 'smartphone':
      return Icons.smartphone_rounded;
    case 'shield':
      return Icons.verified_user_rounded;
    case 'brain':
      return Icons.memory_rounded;
    case 'palette':
      return Icons.edit_rounded;
    case 'globe':
    default:
      return Icons.code_rounded;
  }
}

class FieldIconBox extends StatelessWidget {
  const FieldIconBox({super.key, required this.icon, this.size = 56});

  final String? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fieldColor(icon), borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(fieldIcon(icon), color: Colors.white, size: size * 0.5),
    );
  }
}

class ProgressTrack extends StatelessWidget {
  const ProgressTrack({super.key, required this.percent, this.color = AppColors.blue, this.height = 8});

  final double percent; // 0..100
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: (percent / 100).clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: const Color(0xFFEAF0F8),
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

String difficultyLabel(String d) {
  switch (d) {
    case 'intermediate':
      return 'Menengah';
    case 'advanced':
      return 'Lanjutan';
    default:
      return 'Pemula';
  }
}

String contentTypeLabel(String t) {
  switch (t) {
    case 'video':
      return 'Video';
    case 'link':
      return 'Tautan';
    case 'file':
      return 'Berkas';
    case 'exercise':
      return 'Latihan';
    case 'project':
      return 'Proyek';
    default:
      return 'Artikel';
  }
}

IconData contentTypeIcon(String t) {
  switch (t) {
    case 'video':
      return Icons.play_circle_outline_rounded;
    case 'link':
      return Icons.link_rounded;
    case 'file':
      return Icons.insert_drive_file_outlined;
    case 'exercise':
      return Icons.edit_note_rounded;
    case 'project':
      return Icons.rocket_launch_outlined;
    default:
      return Icons.article_outlined;
  }
}
