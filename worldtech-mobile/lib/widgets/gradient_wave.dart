import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class BackgroundGlow extends StatelessWidget {
  const BackgroundGlow({
    super.key,
    this.alignment = const Alignment(1.1, -1.1),
    this.size = 340,
    this.color = AppColors.cyan,
  });

  final Alignment alignment;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GradientWaves extends StatelessWidget {
  const GradientWaves({super.key, this.height = 220});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _WavesPainter()),
        ),
      ),
    );
  }
}

class _WavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final far = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.2, h * 0.38, w * 0.38, h * 0.8, w * 0.6, h * 0.58)
      ..cubicTo(w * 0.78, h * 0.4, w * 0.9, h * 0.62, w, h * 0.5)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      far,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFBFE0FF).withValues(alpha: 0.35),
            const Color(0xFFE8F4FF).withValues(alpha: 0.05),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.4, w, h * 0.6)),
    );

    final near = Path()
      ..moveTo(0, h * 0.8)
      ..cubicTo(w * 0.24, h * 0.58, w * 0.44, h * 0.95, w * 0.66, h * 0.76)
      ..cubicTo(w * 0.82, h * 0.62, w * 0.92, h * 0.82, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      near,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFD6EBFF).withValues(alpha: 0.55),
            const Color(0xFFF4FAFF).withValues(alpha: 0.15),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.7, w, h * 0.3)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
