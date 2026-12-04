import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'mobile_models.dart';

abstract interface class SessionStore {
  Future<TokenBundle?> read();
  Future<void> write(TokenBundle tokens);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'worldtech.mobile.session.v1';

  final FlutterSecureStorage _storage;

  @override
  Future<TokenBundle?> read() async {
    final value = await _storage.read(key: _key);
    if (value == null || value.isEmpty) return null;
    try {
      return TokenBundle.decode(value);
    } catch (_) {
      await _storage.delete(key: _key);
      return null;
    }
  }

  @override
  Future<void> write(TokenBundle tokens) {
    return _storage.write(key: _key, value: tokens.encode());
  }

  @override
  Future<void> clear() {
    return _storage.delete(key: _key);
  }
}
