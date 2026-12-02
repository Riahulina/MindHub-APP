import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/app_refresh.dart';
import '../../core/theme.dart';
import '../auth/app_user.dart';
import '../auth/auth_controller.dart';
import '../learn/learn_style.dart';
import 'profile_controller.dart';
import 'profile_models.dart';
import 'profile_repository.dart';
import 'profile_widgets.dart';

/// Tab "Profile" (sesuai desain): identitas, 3 angka, progres per bidang, menu.
/// [active] true saat tab ini sedang dibuka; angka dimuat ulang tiap kali tab dibuka.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => ProfileController(
        ProfileRepository(c.read<ApiClient>()),
        c.read<AppRefresh>(),
      )..load(),
      child: _ProfileView(active: active),
    );
  }
}

class _ProfileView extends StatefulWidget {
  const _ProfileView({required this.active});

  final bool active;

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  @override
  void didUpdateWidget(covariant _ProfileView old) {
    super.didUpdateWidget(old);
    // Baru saja pindah ke tab Profile: ambil angka terbaru (posting/komentar bisa bertambah).
    if (widget.active && !old.active)
      context.read<ProfileController>().load(silent: true);
  }

  Future<void> _logout() async {
    final auth = context.read<AuthController>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu masuk lagi untuk memakai MIND-HUB.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Keluar', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (ok == true) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ProfileController>();
    final fallback = context.watch<AuthController>().user;
    final user = c.data?.user ?? fallback;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => c.load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Row(
              children: [
                Expanded(child: Text('Profile', style: AppTheme.heading(26))),
                CircleIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit profil',
                  onTap: () => context.push('/profile/edit'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (user == null || (c.loading && c.data == null))
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (c.error != null && c.data == null)
              _ErrorState(message: c.error!, onRetry: () => c.load())
            else ...[
              _Identity(user: user),
              const SizedBox(height: 22),
              _StatsRow(stats: c.data?.stats),
              const SizedBox(height: 26),
              _FieldProgress(c: c),
              const SizedBox(height: 22),
              _MenuCard(
                onVault: () => context.push('/profile/vault'),
                onBookmark: () => context.push('/profile/bookmarks'),
                onAccount: () => context.push('/profile/account-security'),
                onPortfolio: () => context.push('/profile/portfolio'),
                onSecurity: () => context.push('/profile/security'),
                onLogout: _logout,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.user});

  final AppUser user;

  String? get _headline {
    final parts = <String>[
      if ((user.major ?? '').trim().isNotEmpty) user.major!.trim(),
      if (user.semester != null) 'Semester ${user.semester}',
    ];
    if (parts.isNotEmpty) return parts.join('  ·  ');
    if ((user.university ?? '').trim().isNotEmpty)
      return user.university!.trim();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final headline = _headline;
    final bio = (user.bio ?? '').trim();
    return Column(
      children: [
        ProfileAvatar(name: user.name, url: user.avatarUrl),
        const SizedBox(height: 14),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: AppTheme.heading(22),
        ),
        if (user.username != null) ...[
          const SizedBox(height: 2),
          Text(
            '@${user.username}',
            style: const TextStyle(
              color: AppColors.blue,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 6),
        if (headline != null)
          Text(
            headline,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gray, fontSize: 14.5),
          )
        else
          GestureDetector(
            onTap: () => context.push('/profile/edit'),
            child: const Text(
              'Lengkapi jurusan dan semester',
              style: TextStyle(
                color: AppColors.blue,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            bio,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.gray,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});

  final ProfileStats? stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return Row(
      children: [
        Expanded(
          child: StatCard(value: s?.materials ?? 0, label: 'Materi selesai'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatCard(value: s?.projects ?? 0, label: 'Proyek'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatCard(value: s?.discussions ?? 0, label: 'Diskusi'),
        ),
      ],
    );
  }
}

class _FieldProgress extends StatelessWidget {
  const _FieldProgress({required this.c});

  final ProfileController c;

  void _openPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      // Sheet berada di atas provider layar ini, jadi controller dibagikan lewat .value
      builder: (_) => ChangeNotifierProvider<ProfileController>.value(
        value: c,
        child: const FieldPickerSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = c.selectedFields;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Progress per bidang', style: AppTheme.heading(18)),
            ),
            TextButton(
              onPressed: () => _openPicker(context),
              child: Text(
                selected.isEmpty ? 'Pilih bidang' : 'Atur bidang',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (selected.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line),
            ),
            child: const Text(
              'Belum ada bidang dipilih. Pilih bidang yang ingin kamu pelajari agar progresmu tercatat.',
              style: TextStyle(color: AppColors.gray, height: 1.45),
            ),
          )
        else
          for (final f in selected)
            _FieldRow(
              name: f.name,
              icon: f.icon,
              percent: c.progress[f.id]?.percentage ?? 0,
            ),
      ],
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.name,
    required this.icon,
    required this.percent,
  });

  final String name;
  final String? icon;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final color = fieldColor(icon);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                  ),
                ),
              ),
              Text(
                '${percent.round()}%',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ProgressTrack(percent: percent, color: color, height: 8),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.onVault,
    required this.onBookmark,
    required this.onAccount,
    required this.onPortfolio,
    required this.onSecurity,
    required this.onLogout,
  });

  final VoidCallback onVault;
  final VoidCallback onBookmark;
  final VoidCallback onAccount;
  final VoidCallback onPortfolio;
  final VoidCallback onSecurity;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.line),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          MenuRow(
            icon: Icons.lock_rounded,
            fg: AppColors.blue,
            bg: const Color(0xFFE8F0FE),
            title: 'Private Vault',
            subtitle: 'Dokumen pribadi, dilindungi biometrik',
            onTap: onVault,
          ),
          const MenuDivider(),
          MenuRow(
            icon: Icons.bookmark_border_rounded,
            fg: const Color(0xFFF59E0B),
            bg: const Color(0xFFFEF3C7),
            title: 'Bookmark',
            subtitle: 'Konten yang kamu simpan',
            onTap: onBookmark,
          ),
          const MenuDivider(),
          MenuRow(
            icon: Icons.article_outlined,
            fg: const Color(0xFF8B5CF6),
            bg: const Color(0xFFEDE9FE),
            title: 'Portfolio & Sertifikat',
            subtitle: 'Proyek dan pencapaian',
            onTap: onPortfolio,
          ),
          const MenuDivider(),
          MenuRow(
            icon: Icons.key_rounded,
            fg: AppColors.blue,
            bg: const Color(0xFFE8F0FE),
            title: 'Password & perangkat',
            subtitle: 'Ganti password, keluarkan perangkat lain',
            onTap: onAccount,
          ),
          const MenuDivider(),
          MenuRow(
            icon: Icons.verified_user_rounded,
            fg: AppColors.green,
            bg: const Color(0xFFD1FAE5),
            title: 'Keamanan akun',
            subtitle: 'Face Secure dan perangkat terdaftar',
            onTap: onSecurity,
          ),
          const MenuDivider(),
          MenuRow(
            icon: Icons.logout_rounded,
            fg: AppColors.red,
            bg: const Color(0xFFFEE2E2),
            title: 'Keluar',
            danger: true,
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gray),
          ),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
