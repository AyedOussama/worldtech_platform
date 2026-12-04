import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const Color blue = Color(0xFF0B63F6);
  static const Color blueDeep = Color(0xFF0A3FA6);
  static const Color cyan = Color(0xFF19C3FF);
  static const Color navy = Color(0xFF0A2A5E);
  static const Color ink = Color(0xFF0B2545);
  static const Color muted = Color(0xFF5E7186);
  static const Color border = Color(0xFFDCE7F5);
  static const Color softBlue = Color(0xFFEAF3FF);
  static const Color fieldFill = Color(0xFFFBFDFF);
  static const Color success = Color(0xFF21C07A);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF0B63F6), Color(0xFF12A8FF)],
  );

  static const LinearGradient logoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B63F6), Color(0xFF19C3FF)],
  );

  static const LinearGradient deepGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A2A5E), Color(0xFF0B4EA8)],
  );

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFF3F9FF)],
  );
}
