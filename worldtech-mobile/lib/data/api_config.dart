import 'package:flutter/foundation.dart';

/// Backend origin used by the technician app.
///
/// Override for a physical device or a remote environment:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:18080
class ApiConfig {
  ApiConfig._();

  static const String _configured = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_configured.isNotEmpty) return _configured;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:18080';
    }
    return 'http://127.0.0.1:18080';
  }
}
