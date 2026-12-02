import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';

/// Logo MIND-HUB: kotak gradien berhuruf M, cincin orbit, dan kilau.
class MindHubLogo extends StatelessWidget {
  const MindHubLogo({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    final box = size * 1.55;
    return SizedBox(
      width: box,
      height: box,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size(box, box), painter: _OrbitPainter()),
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.28),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.sky, Color(0xFF1D4ED8)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x66020617), blurRadius: 30, offset: Offset(0, 14)),
              ],
            ),
            child: Text(
              'M',
              style: GoogleFonts.poppins(
                fontSize: size * 0.62,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1,
              ),
            ),
          ),
          Positioned(
            top: box * 0.16,
            right: box * 0.16,
            child: Icon(Icons.auto_awesome, color: Colors.white, size: size * 0.27),
          ),
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.25);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.028
      ..color = const Color(0xCCBFD7FF);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: size.width * 0.98, height: size.height * 0.42),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
