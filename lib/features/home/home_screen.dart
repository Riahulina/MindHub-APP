import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/app_refresh.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../auth/auth_controller.dart';
import 'home_controller.dart';
import 'home_repository.dart';
import 'models.dart';
import 'post_widgets.dart';
import '../notifications/notification_bell.dart';
import '../portfolio/portfolio_models.dart';
import '../portfolio/portfolio_repository.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (c) => HomeController(
        HomeRepository(c.read<ApiClient>()),
        c.read<AppRefresh>(),
      )..load(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  Future<void> _open(BuildContext context, LearningPost p) async {
    await context.push('/posts/${p.id}');
    if (context.mounted) context.read<HomeController>().load(silent: true);
  }

  void _failed(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan. Coba lagi.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<HomeController>();
    final user = context.watch<AuthController>().user;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => c.load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (c.loading)
              const Padding(
                padding: EdgeInsets.only(top: 120),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (c.error != null)
              _ErrorState(message: c.error!, onRetry: () => c.load())
            else ...[
              _Hero(name: user?.firstName ?? '', c: c),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 22),
                    const _QuickActions(),
                    const SizedBox(height: 26),
                    _BadgeStrip(key: ValueKey(c.completedMaterials)),
                    if (c.recommended != null) ...[
                      const SizedBox(height: 28),
                      const _SectionTitle(
                        'Pilihan untukmu',
                        'Dipilih sesuai bidang yang kamu ikuti',
                      ),
                      const SizedBox(height: 14),
                      _RecommendedCard(
                        post: c.recommended!,
                        onTap: () => _open(context, c.recommended!),
                      ),
                    ],
                    const SizedBox(height: 28),
                    const _SectionTitle(
                      'Postingan terbaru',
                      'Dari komunitas MIND-HUB',
                    ),
                    const SizedBox(height: 14),
                    if (c.latest.isEmpty)
                      const _EmptyPosts()
                    else
                      for (final p in c.latest)
                        PostCard(
                          post: p,
                          onTap: () => _open(context, p),
                          onLike: () async {
                            if (!await c.toggleLike(p) && context.mounted) {
                              _failed(context);
                            }
                          },
                          onBookmark: () async {
                            if (!await c.toggleBookmark(p) && context.mounted) {
                              _failed(context);
                            }
                          },
                        ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name, required this.c});

  final String name;
  final HomeController c;

  @override
  Widget build(BuildContext context) {
    final empty = c.progress.isEmpty;
    final value = (c.overallPercent / 100).clamp(0.0, 1.0).toDouble();
    final left = c.totalMaterials - c.completedMaterials;

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF06124A), Color(0xFF1E48C8)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -60,
              right: -50,
              child: _glow(220, AppColors.sky.withValues(alpha: 0.38)),
            ),
            Positioned(
              bottom: -90,
              left: -60,
              child: _glow(
                240,
                const Color(0xFF7C5CFF).withValues(alpha: 0.30),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_greeting()} 👋',
                              style: GoogleFonts.inter(
                                color: const Color(0xFFC7DBFF),
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              name.isEmpty ? 'Hai!' : name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.heading(28, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push('/notifications'),
                          child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: NotificationBell(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (empty)
                    _glass(
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.rocket_launch_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mulai perjalananmu',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Pilih bidang di tab Class untuk mulai melacak progres belajarmu.',
                                  style: GoogleFonts.inter(
                                    color: const Color(0xFFC7DBFF),
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _glass(
                      child: Row(
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: value),
                            duration: const Duration(milliseconds: 1100),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => SizedBox(
                              width: 112,
                              height: 112,
                              child: CustomPaint(
                                painter: _RingPainter(v),
                                child: Center(
                                  child: Text(
                                    '${(v * 100).round()}%',
                                    style: AppTheme.heading(
                                      26,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Progres belajarmu',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${c.completedMaterials} dari ${c.totalMaterials} materi selesai',
                                  style: GoogleFonts.inter(
                                    color: const Color(0xFFC7DBFF),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _StatPill(
                                      Icons.layers_rounded,
                                      '${c.progress.length} bidang',
                                    ),
                                    _StatPill(
                                      left > 0
                                          ? Icons.flag_rounded
                                          : Icons.emoji_events_rounded,
                                      left > 0 ? '$left lagi' : 'Tuntas!',
                                    ),
                                  ],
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
          ],
        ),
      ),
    );
  }

  Widget _glass({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
    ),
    child: child,
  );

  Widget _glow(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawArc(arc, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [AppColors.sky, Colors.white],
      ).createShader(rect);
    canvas.drawArc(arc, -math.pi / 2, math.pi * 2 * value, false, fg);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

class _StatPill extends StatelessWidget {
  const _StatPill(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 5,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.sky, AppColors.blue],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTheme.heading(18)),
              Text(
                subtitle,
                style: const TextStyle(color: AppColors.gray, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecommendedCard extends StatelessWidget {
  const _RecommendedCard({required this.post, required this.onTap});

  final LearningPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, Color(0xFF2F6BF0)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -40,
                top: -40,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.22),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (post.fieldName != null)
                    Pill(
                      post.fieldName!,
                      fg: Colors.white,
                      bg: const Color(0x33FFFFFF),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.heading(21, color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${postTypeLabel(post.postType)}  ·  ${post.authorName}',
                    style: const TextStyle(
                      color: Color(0xFFCFE0FF),
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.likesCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Buka',
                              style: GoogleFonts.poppins(
                                color: AppColors.blue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.blue,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPosts extends StatelessWidget {
  const _EmptyPosts();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.line),
    ),
    child: const Row(
      children: [
        Icon(Icons.forum_outlined, color: AppColors.muted),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Belum ada postingan. Konten baru dari komunitas akan muncul di sini.',
            style: TextStyle(color: AppColors.gray, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 100),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.muted),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.gray),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: 180,
          child: ElevatedButton(
            onPressed: onRetry,
            child: const Text('Coba lagi'),
          ),
        ),
      ],
    ),
  );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, List<Color>)>[
      (
        Icons.auto_awesome_rounded,
        'Tanya AI',
        '/ai',
        [const Color(0xFF7C5CFF), const Color(0xFF5B8CFF)],
      ),
      (
        Icons.lock_rounded,
        'Vault',
        '/profile/vault',
        [const Color(0xFF1E48C8), AppColors.sky],
      ),
      (
        Icons.workspace_premium_rounded,
        'Portofolio',
        '/profile/portfolio',
        [const Color(0xFFFF8A4C), const Color(0xFFFFB020)],
      ),
      (
        Icons.bookmark_rounded,
        'Tersimpan',
        '/profile/bookmarks',
        [const Color(0xFF10B981), const Color(0xFF5EEAD4)],
      ),
    ];
    return Row(
      children: [
        for (final it in items)
          Expanded(
            child: GestureDetector(
              onTap: () => context.push(it.$3),
              behavior: HitTestBehavior.opaque,
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        colors: it.$4,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: it.$4.first.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(it.$1, color: Colors.white, size: 28),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    it.$2,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Level + badge terbaru. Disembunyikan diam-diam kalau gagal dimuat.
class _BadgeStrip extends StatefulWidget {
  const _BadgeStrip({super.key});

  @override
  State<_BadgeStrip> createState() => _BadgeStripState();
}

class _BadgeStripState extends State<_BadgeStrip> {
  List<BadgeInfo>? _badges;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await PortfolioRepository(
        context.read<ApiClient>(),
      ).badges();
      if (mounted) setState(() => _badges = list);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  static const _colors = [
    [Color(0xFFFF8A4C), Color(0xFFFFB020)],
    [Color(0xFF7C5CFF), Color(0xFF5B8CFF)],
    [Color(0xFF10B981), Color(0xFF5EEAD4)],
    [Color(0xFFEC4899), Color(0xFFF59E0B)],
  ];

  @override
  Widget build(BuildContext context) {
    if (_failed || _badges == null) return const SizedBox.shrink();
    final badges = _badges!;
    final level = 1 + badges.length ~/ 3;
    final into = badges.length % 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: _SectionTitle(
                'Pencapaianmu',
                'Kumpulkan badge dengan menyelesaikan materi',
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navy, AppColors.blue],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Level $level',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: into / 3,
            minHeight: 7,
            color: AppColors.blue,
            backgroundColor: AppColors.pale,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${3 - into} badge lagi menuju Level ${level + 1}',
          style: const TextStyle(color: AppColors.gray, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        if (badges.isEmpty)
          GestureDetector(
            onTap: () => context.push('/profile/portfolio'),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    color: AppColors.muted,
                    size: 30,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Selesaikan materi pertamamu untuk mendapat badge pertama.',
                      style: TextStyle(color: AppColors.gray, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: badges.length > 8 ? 8 : badges.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final b = badges[i];
                final col = _colors[i % _colors.length];
                return GestureDetector(
                  onTap: () => context.push('/profile/portfolio'),
                  child: Container(
                    width: 112,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: col,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Text(
                            b.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
