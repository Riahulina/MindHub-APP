import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../widgets/logo.dart';
import 'auth_controller.dart';

/// Dipakai dua kali: sebagai splash (loading = true) dan sebagai layar perkenalan "Get Started".
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, this.loading = false});

  final bool loading;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const _soft = Color(0xFFC7DBFF);

  final _page = PageController();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat(reverse: true);
  int _index = 0;

  static const _titles = [
    'Belajar terarah,\ntanpa bingung mulai dari mana',
    'Tumbuh bareng\nkomunitas yang saling bantu',
    'Datamu aman,\nhanya kamu yang pegang kuncinya',
  ];
  static const _bodies = [
    'Pilih bidangmu, ikuti roadmap langkah demi langkah, kumpulkan badge, dan bangun portofolio dari progres belajarmu.',
    'Diskusi di grup, tanya jawab, dan bagikan referensi bersama mahasiswa lain yang punya minat yang sama.',
    'Chat, catatan, dan berkas pribadimu dienkripsi. Vault dibuka dengan biometrik, dan admin tidak bisa membacanya.',
  ];

  @override
  void dispose() {
    _page.dispose();
    _float.dispose();
    super.dispose();
  }

  void _go(String route) {
    context.read<AuthController>().markWelcomeSeen();
    context.go(route);
  }

  void _next() {
    if (_index >= _titles.length - 1) {
      _go('/register');
    } else {
      _page.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF06124A), Color(0xFF1E48C8)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: _glow(260, AppColors.sky.withValues(alpha: 0.35)),
            ),
            Positioned(
              bottom: -110,
              left: -90,
              child: _glow(
                300,
                const Color(0xFF7C5CFF).withValues(alpha: 0.28),
              ),
            ),
            SafeArea(child: widget.loading ? _splash() : _intro()),
          ],
        ),
      ),
    );
  }

  Widget _glow(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  );

  Widget _splash() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          const Spacer(flex: 3),
          const MindHubLogo(size: 128),
          const SizedBox(height: 8),
          Text('MIND-HUB', style: AppTheme.heading(40, color: Colors.white)),
          const SizedBox(height: 8),
          Text(
            'Learn · Connect · Grow',
            style: GoogleFonts.inter(fontSize: 16, color: _soft),
          ),
          const Spacer(flex: 4),
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 56),
        ],
      ),
    );
  }

  Widget _intro() {
    final last = _index == _titles.length - 1;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
          child: Row(
            children: [
              const MindHubLogo(size: 44),
              const SizedBox(width: 4),
              Text(
                'MIND-HUB',
                style: AppTheme.heading(18, color: Colors.white),
              ),
              const Spacer(),
              AnimatedOpacity(
                opacity: last ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: TextButton(
                  onPressed: last
                      ? null
                      : () => _page.animateToPage(
                          _titles.length - 1,
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOutCubic,
                        ),
                  child: Text(
                    'Lewati',
                    style: GoogleFonts.inter(
                      color: _soft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _page,
            itemCount: _titles.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 300,
                          height: 300,
                          child: AnimatedBuilder(
                            animation: _float,
                            builder: (context, _) {
                              final dy =
                                  (Curves.easeInOut.transform(_float.value) -
                                      0.5) *
                                  14;
                              return Transform.translate(
                                offset: Offset(0, dy),
                                child: _illustration(i),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _titles[i],
                    textAlign: TextAlign.center,
                    style: AppTheme.heading(
                      24,
                      color: Colors.white,
                    ).copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _bodies[i],
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      height: 1.5,
                      color: _soft,
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _titles.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == _index ? 26 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _index
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.navy,
            ),
            onPressed: _next,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(last ? 'Daftar Gratis' : 'Lanjut'),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => _go('/login'),
          child: Text.rich(
            TextSpan(
              style: GoogleFonts.inter(fontSize: 15, color: _soft),
              children: const [
                TextSpan(text: 'Sudah punya akun?  '),
                TextSpan(
                  text: 'Masuk',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _illustration(int i) {
    switch (i) {
      case 0:
        return _roadmapArt();
      case 1:
        return _communityArt();
      default:
        return _securityArt();
    }
  }

  // ---------- Ilustrasi 1: roadmap ----------
  Widget _roadmapArt() {
    return Stack(
      children: [
        Positioned(
          left: 14,
          right: 14,
          top: 46,
          child: Column(
            children: [
              _stepRow(
                Icons.check_rounded,
                AppColors.green,
                'Dasar Pemrograman',
                'Selesai',
                done: true,
              ),
              const SizedBox(height: 12),
              _stepRow(
                Icons.play_arrow_rounded,
                AppColors.blue,
                'Mini Project',
                'Sedang dijalani',
                active: true,
              ),
              const SizedBox(height: 12),
              _stepRow(
                Icons.lock_rounded,
                Colors.white54,
                'Portofolio',
                'Terkunci',
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 6,
          child: _Glass(
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: Color(0xFFFFB020),
                  size: 20,
                ),
                const SizedBox(width: 6),
                Text(
                  '5 hari beruntun',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 6,
          left: 18,
          child: _Glass(
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.workspace_premium_rounded,
                  color: Color(0xFFFFD166),
                  size: 20,
                ),
                const SizedBox(width: 6),
                Text(
                  'Badge baru!',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepRow(
    IconData icon,
    Color color,
    String title,
    String sub, {
    bool done = false,
    bool active = false,
  }) {
    return _Glass(
      radius: 20,
      highlight: active,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: done || active ? 1 : 0.25),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(sub, style: GoogleFonts.inter(color: _soft, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Ilustrasi 2: komunitas ----------
  Widget _communityArt() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 230,
          height: 230,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1.5,
            ),
          ),
        ),
        Container(
          width: 120,
          height: 120,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [AppColors.sky, AppColors.blue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(Icons.forum_rounded, color: Colors.white, size: 56),
        ),
        const Positioned(
          top: 24,
          left: 36,
          child: _Avatar('R', Color(0xFFFF7A59)),
        ),
        const Positioned(
          top: 62,
          right: 22,
          child: _Avatar('A', Color(0xFF22C1A6)),
        ),
        const Positioned(
          bottom: 72,
          left: 8,
          child: _Avatar('D', Color(0xFFA78BFA)),
        ),
        const Positioned(
          bottom: 40,
          right: 42,
          child: _Avatar('S', Color(0xFFFFB020)),
        ),
        Positioned(
          top: 0,
          right: 30,
          child: _Glass(
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'Ada yang paham Laravel?',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 50,
          child: _Glass(
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'Gabung grup belajar',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------- Ilustrasi 3: keamanan ----------
  Widget _securityArt() {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: 4,
          child: _glow(220, AppColors.sky.withValues(alpha: 0.5)),
        ),
        Positioned(
          top: 44,
          child: Container(
            width: 124,
            height: 124,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [AppColors.sky, AppColors.blue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.sky.withValues(alpha: 0.5),
                  blurRadius: 40,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(
              Icons.lock_rounded,
              color: Colors.white,
              size: 58,
            ),
          ),
        ),
        Positioned(
          bottom: 14,
          left: 0,
          right: 0,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: const [
              _Chip(Icons.enhanced_encryption_rounded, 'Terenkripsi'),
              _Chip(Icons.fingerprint_rounded, 'Biometrik'),
              _Chip(Icons.folder_special_rounded, 'Vault pribadi'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({
    required this.child,
    required this.padding,
    this.radius = 20,
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: highlight ? 0.20 : 0.10),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: highlight ? 0.45 : 0.18),
        ),
      ),
      child: child,
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.letter, this.color);

  final String letter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
      child: Text(
        letter,
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 20,
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return _Glass(
      radius: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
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
