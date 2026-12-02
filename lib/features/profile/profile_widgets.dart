import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../learn/learn_models.dart';
import '../learn/learn_style.dart';
import 'profile_controller.dart';

/// Tombol bulat putih bergaris (ikon pensil di pojok kanan atas desain).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, required this.onTap, this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: AppColors.ink, size: 22)),
        ),
      ),
    );
  }
}

/// Avatar bulat: foto bila ada, kalau tidak inisial di atas gradasi biru (seperti desain).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.url, this.size = 96});

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.sky, AppColors.blue],
        ),
      ),
      child: Text(initialsOf(name), style: AppTheme.heading(size * 0.32, color: Colors.white)),
    );

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: const Color(0xFFBFD6FF), width: 3),
        boxShadow: const [BoxShadow(color: Color(0x292563EB), blurRadius: 32, spreadRadius: 4)],
      ),
      child: ClipOval(
        child: url == null
            ? initials
            : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => initials),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Text('$value', style: AppTheme.heading(26, color: AppColors.navy)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
        ],
      ),
    );
  }
}

class MenuDivider extends StatelessWidget {
  const MenuDivider({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(left: 76, right: 18),
        child: Divider(height: 1, color: AppColors.line),
      );
}

class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.fg,
    required this.bg,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.danger = false,
  });

  final IconData icon;
  final Color fg;
  final Color bg;
  final String title;
  final String? subtitle;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: fg, size: 23),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTheme.heading(16, color: danger ? AppColors.red : AppColors.ink)
                          .copyWith(fontWeight: FontWeight.w600)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
                  ],
                ],
              ),
            ),
            if (!danger) const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Lembar "Pilih bidang": semua bidang dengan tombol + Pilih / Dipilih.
/// Memakai endpoint yang sama dengan tab Class; Home dan Class ikut diperbarui.
class FieldPickerSheet extends StatelessWidget {
  const FieldPickerSheet({super.key});

  Future<void> _toggle(BuildContext context, FieldInfo f) async {
    final c = context.read<ProfileController>();
    if (f.selected) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Hapus dari bidangku?'),
          content: const Text('Progres belajarmu tetap tersimpan. Kamu bisa memilih bidang ini lagi kapan saja.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final done = await c.setSelected(f, !f.selected);
    if (!done && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Gagal menyimpan bidang. Coba lagi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ProfileController>();
    final maxH = MediaQuery.of(context).size.height * 0.75;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text('Pilih bidang', style: AppTheme.heading(20)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                'Bidang yang kamu pilih muncul di Home dan Class. Memilih bidang tidak otomatis membuatmu bergabung ke komunitasnya.',
                style: TextStyle(color: AppColors.gray, fontSize: 13.5, height: 1.4),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                children: [
                  for (final f in c.fields)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          FieldIconBox(icon: f.icon, size: 46),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
                                Text('${f.materialsCount} materi  ·  ${f.roadmapsCount} roadmap',
                                    style: const TextStyle(color: AppColors.gray, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (f.selected)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFFD1FAE5),
                                foregroundColor: const Color(0xFF047857),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                minimumSize: const Size(0, 38),
                              ),
                              onPressed: () => _toggle(context, f),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('Dipilih', style: TextStyle(fontWeight: FontWeight.w600)),
                            )
                          else
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.blue,
                                side: const BorderSide(color: AppColors.blue, width: 1.4),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                minimumSize: const Size(0, 38),
                              ),
                              onPressed: () => _toggle(context, f),
                              child: const Text('+ Pilih', style: TextStyle(fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
