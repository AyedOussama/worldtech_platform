import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class SplashGlobe extends StatelessWidget {
  const SplashGlobe({super.key, this.height = 320});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white],
            stops: [0.0, 0.45, 1.0],
          ).createShader(rect),
          child: CustomPaint(painter: _SplashGlobePainter()),
        ),
      ),
    );
  }
}

class _SplashGlobePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 1.08);
    final radius = w * 0.48;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.55),
          radius: 0.95,
          colors: [Color(0xFFD9EDFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = AppColors.blue.withValues(alpha: 0.16);

    canvas.drawCircle(center, radius, line);
    for (final factor in [0.99, 0.7, 0.38]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2 * factor,
          height: radius * 2,
        ),
        line,
      );
    }
    for (final factor in [0.3, 0.62, 0.9]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2,
          height: radius * 2 * factor,
        ),
        line,
      );
    }

    final nodes = <Offset>[
      Offset(w * 0.22, h * 0.7),
      Offset(w * 0.31, h * 0.5),
      Offset(w * 0.43, h * 0.62),
      Offset(w * 0.52, h * 0.44),
      Offset(w * 0.62, h * 0.58),
      Offset(w * 0.72, h * 0.48),
      Offset(w * 0.81, h * 0.66),
      Offset(w * 0.47, h * 0.78),
      Offset(w * 0.66, h * 0.8),
    ];

    const links = <List<int>>[
      [0, 1],
      [1, 2],
      [2, 3],
      [3, 4],
      [4, 5],
      [5, 6],
      [1, 3],
      [2, 4],
      [4, 6],
      [2, 7],
      [7, 8],
      [8, 6],
      [4, 8],
    ];

    final linkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.cyan.withValues(alpha: 0.32);

    for (final link in links) {
      canvas.drawLine(nodes[link[0]], nodes[link[1]], linkPaint);
    }

    for (final node in nodes) {
      canvas.drawCircle(
        node,
        7,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.cyan.withValues(alpha: 0.35),
              AppColors.cyan.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: node, radius: 7)),
      );
      canvas.drawCircle(node, 2.3, Paint()..color = AppColors.blue);
    }

    final orbit = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.62),
          width: w * 0.92,
          height: h * 0.34,
        ),
      );
    canvas.drawPath(
      orbit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = AppColors.cyan.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class OnboardingHero extends StatelessWidget {
  const OnboardingHero({super.key, this.height = 320, this.imagePath});

  final double height;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(gradient: AppColors.deepGradient),
            ),
            Positioned.fill(child: CustomPaint(painter: _TechGridPainter())),
            Positioned(
              top: -60,
              left: -40,
              child: _Glow(color: AppColors.cyan, size: 240, opacity: 0.5),
            ),
            Positioned(
              bottom: -70,
              right: -50,
              child: _Glow(color: AppColors.blue, size: 260, opacity: 0.55),
            ),
            Positioned.fill(child: CustomPaint(painter: _NetworkPainter())),
            Positioned(
              right: 16,
              top: 30,
              child: _ServerRack(width: 76, units: 4),
            ),
            Positioned(
              left: 18,
              bottom: 26,
              child: _ServerRack(width: 58, units: 3),
            ),
            Center(child: _HoloShield()),
            if (imagePath != null)
              Positioned.fill(
                child: Image.asset(imagePath!, fit: BoxFit.cover),
              ),
          ],
        ),
      ),
    );
  }
}

class _HoloShield extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(170, 170),
            painter: _OrbitPainter(color: AppColors.cyan),
          ),
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.cyan, AppColors.blue],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.55),
                  blurRadius: 34,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: Colors.white,
              size: 38,
            ),
          ),
          Positioned(
            top: 18,
            right: 22,
            child: _GlowDot(color: AppColors.cyan),
          ),
          Positioned(
            bottom: 26,
            left: 18,
            child: _GlowDot(color: Colors.white, size: 8),
          ),
        ],
      ),
    );
  }
}

class LoginIllustration extends StatelessWidget {
  const LoginIllustration({super.key, this.height = 190});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _OrbitPainter(color: AppColors.cyan)),
          ),
          Positioned(
            right: 26,
            top: 30,
            child: _ServerRack(width: 64, units: 3),
          ),
          Positioned(
            left: 24,
            bottom: 34,
            child: _GlowDot(color: AppColors.cyan, size: 10),
          ),
          Positioned(
            right: 60,
            bottom: 30,
            child: _GlowDot(color: Colors.white, size: 7),
          ),
          Align(
            alignment: const Alignment(-0.12, 0.12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 152,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                      bottomLeft: Radius.circular(4),
                      bottomRight: Radius.circular(4),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0A2A5E), Color(0xFF0B4EA8)],
                    ),
                    border: Border.all(
                      color: AppColors.cyan.withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.blue.withValues(alpha: 0.35),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _TechGridPainter()),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppColors.cyan, AppColors.blue],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.cyan.withValues(alpha: 0.6),
                              blurRadius: 22,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                      Positioned(
                        left: 14,
                        bottom: 12,
                        child: Row(
                          children: List.generate(
                            4,
                            (i) => Container(
                              width: 10,
                              height: 3,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 178,
                  height: 9,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(10),
                      bottomRight: Radius.circular(10),
                    ),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFDCEBFA), Color(0xFFB9D6F2)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SignupIllustration extends StatelessWidget {
  const SignupIllustration({super.key, this.size = 140});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _OrbitPainter(color: AppColors.cyan)),
          ),
          Positioned(
            right: 6,
            bottom: 10,
            child: _PhoneMock(width: size * 0.34, height: size * 0.74),
          ),
          Positioned(
            left: 4,
            top: 12,
            child: Transform.rotate(
              angle: -0.16,
              child: _BadgeCard(width: size * 0.56, height: size * 0.68),
            ),
          ),
          Positioned(
            left: 2,
            bottom: 8,
            child: _GlowDot(color: AppColors.blue, size: 8),
          ),
        ],
      ),
    );
  }
}

class _PhoneMock extends StatelessWidget {
  const _PhoneMock({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF0A2A5E),
        borderRadius: BorderRadius.circular(width * 0.26),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width * 0.22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF5FF), Color(0xFFD4EAFF)],
          ),
        ),
        child: Center(
          child: Container(
            width: width * 0.5,
            height: width * 0.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [AppColors.cyan, AppColors.blue],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.4),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Icon(
              Icons.verified_user_outlined,
              color: Colors.white,
              size: width * 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: height * 0.26,
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            child: Container(
              width: width * 0.22,
              height: width * 0.22,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.person,
                color: AppColors.blue,
                size: width * 0.16,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(width * 0.08),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(width * 0.55, 4),
                SizedBox(height: height * 0.05),
                _line(width * 0.7, 3),
                SizedBox(height: height * 0.035),
                _line(width * 0.45, 3),
                SizedBox(height: height * 0.05),
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 7,
                        color: AppColors.success,
                      ),
                    ),
                    SizedBox(width: width * 0.06),
                    _line(width * 0.4, 3),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFDCE7F5),
        borderRadius: BorderRadius.circular(height),
      ),
    );
  }
}

class _ServerRack extends StatelessWidget {
  const _ServerRack({required this.width, required this.units});

  final double width;
  final int units;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF081F45).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.cyan.withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: List.generate(units, (i) {
          return Container(
            height: width * 0.19,
            margin: EdgeInsets.only(bottom: i == units - 1 ? 0 : 5),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 3,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i.isEven ? AppColors.success : AppColors.cyan,
                    boxShadow: [
                      BoxShadow(
                        color: (i.isEven ? AppColors.success : AppColors.cyan)
                            .withValues(alpha: 0.8),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Row(
                    children: List.generate(
                      3,
                      (j) => Expanded(
                        child: Container(
                          height: 2,
                          margin: EdgeInsets.only(left: j == 0 ? 0 : 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size, this.opacity = 0.4});

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _GlowDot extends StatelessWidget {
  const _GlowDot({required this.color, this.size = 9});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.8),
            blurRadius: size * 1.6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class _TechGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.055);

    const step = 26.0;
    for (var x = 0.0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NetworkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[
      Offset(size.width * 0.16, size.height * 0.28),
      Offset(size.width * 0.34, size.height * 0.16),
      Offset(size.width * 0.28, size.height * 0.62),
      Offset(size.width * 0.62, size.height * 0.86),
      Offset(size.width * 0.84, size.height * 0.24),
      Offset(size.width * 0.9, size.height * 0.68),
      Offset(size.width * 0.5, size.height * 0.42),
    ];

    const links = <List<int>>[
      [0, 1],
      [0, 2],
      [1, 6],
      [2, 6],
      [2, 3],
      [3, 5],
      [4, 5],
      [4, 6],
      [6, 5],
    ];

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.cyan.withValues(alpha: 0.2);
    for (final link in links) {
      canvas.drawLine(points[link[0]], points[link[1]], line);
    }

    for (final point in points) {
      canvas.drawCircle(
        point,
        5,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.cyan.withValues(alpha: 0.5),
              AppColors.cyan.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: point, radius: 5)),
      );
      canvas.drawCircle(
        point,
        1.7,
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color.withValues(alpha: 0.28);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.32);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.92,
        height: size.height * 0.46,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.7,
        height: size.height * 0.34,
      ),
      paint..color = color.withValues(alpha: 0.16),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) =>
      oldDelegate.color != color;
}

class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );

    void arc(Color color, double start, double sweep) {
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt
          ..color = color,
      );
    }

    arc(const Color(0xFFEA4335), -math.pi * 0.75, math.pi * 0.5);
    arc(const Color(0xFFFBBC05), -math.pi * 1.25, math.pi * 0.5);
    arc(const Color(0xFF34A853), math.pi * 0.75, math.pi * 0.5);
    arc(const Color(0xFF4285F4), -math.pi * 0.25, math.pi * 0.5);

    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.48,
        size.height * 0.42,
        size.width * 0.42,
        stroke * 1.15,
      ),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
