import 'package:flutter/foundation.dart';

import '../data/mobile_api.dart';
import '../data/mobile_models.dart';
import '../data/session_store.dart';

enum SessionStatus { checking, signedOut, signedIn, unavailable }

class SessionController extends ChangeNotifier {
  SessionController({required MobileGateway api, required SessionStore store})
    : this._(api, store);

  SessionController._(this._api, this._store);

  final MobileGateway _api;
  final SessionStore _store;

  TokenBundle? _tokens;
  AccountView? _account;
  SessionStatus _status = SessionStatus.checking;
  String? _errorMessage;
  Future<void>? _bootstrapFuture;
  Future<void>? _refreshFuture;
  String? _pendingSubmitKey;
  int? _pendingSubmitVersion;
  bool _disposed = false;

  SessionStatus get status => _status;
  AccountView? get account => _account;
  String? get errorMessage => _errorMessage;
  bool get hasSession => _tokens != null;
  bool get canDiscover => _account?.isActiveTechnician ?? false;
  bool get isUnavailable => _status == SessionStatus.unavailable;
  DateTime? get accessExpiresAt => _tokens?.accessExpiresAt;

  Future<void> bootstrap() {
    final running = _bootstrapFuture;
    if (running != null) return running;

    final future = _bootstrapOnce();
    _bootstrapFuture = future;
    return future.whenComplete(() {
      if (identical(_bootstrapFuture, future)) _bootstrapFuture = null;
    });
  }

  Future<void> registerTechnician({
    required String email,
    required String password,
  }) {
    return _api.registerTechnician(email: email, password: password);
  }

  Future<void> login({required String email, required String password}) async {
    final tokens = await _api.login(email: email, password: password);
    _tokens = tokens;
    await _store.write(tokens);

    _account = null;
    _errorMessage = null;
    _status = SessionStatus.checking;
    _notify();

    try {
      _account = await _authorized(_api.me);
      _status = SessionStatus.signedIn;
    } on SessionExpiredException {
      await _clearLocal();
      rethrow;
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _clearLocal();
        throw const SessionExpiredException();
      }
      _status = SessionStatus.unavailable;
      _errorMessage = error.message;
    } catch (_) {
      _status = SessionStatus.unavailable;
      _errorMessage = 'Impossible de charger le compte.';
    }
    _notify();
  }

  Future<void> logout() async {
    final refreshToken = _tokens?.refreshToken;
    try {
      if (refreshToken != null) await _api.logout(refreshToken);
    } catch (_) {}
    await _clearLocal();
  }

  Future<void> refreshAccount() async {
    try {
      _account = await _authorized(_api.me);
      _status = SessionStatus.signedIn;
      _errorMessage = null;
    } on SessionExpiredException {
      await _clearLocal();
      rethrow;
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _clearLocal();
        throw const SessionExpiredException();
      }
      _errorMessage = error.message;
      _status = SessionStatus.unavailable;
    }
    _notify();
  }

  Future<MissionPage> nearbyMissions({
    required double latitude,
    required double longitude,
    int radiusKm = 50,
    int size = 20,
    String? cursor,
    List<String> skills = const [],
  }) {
    return _authorized(
      (token) => _api.nearbyMissions(
        accessToken: token,
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm,
        size: size,
        cursor: cursor,
        skills: skills,
      ),
    );
  }

  Future<TechnicianDossier> startTechnicianDossier() {
    return _authorized(_api.startTechnicianDossier);
  }

  Future<TechnicianDossier> loadTechnicianDossier() {
    return _authorized(_api.technicianDossier);
  }

  Future<TechnicianDossier> saveTechnicianProfile(
    TechnicianProfile profile,
    int expectedVersion,
  ) {
    return _authorized(
      (token) => _api.saveTechnicianProfile(
        accessToken: token,
        profile: profile,
        expectedVersion: expectedVersion,
      ),
    );
  }

  Future<TechnicianDossier> uploadTechnicianCv({
    required String fileName,
    required List<int> bytes,
    required int expectedVersion,
  }) {
    return _authorized(
      (token) => _api.uploadTechnicianCv(
        accessToken: token,
        fileName: fileName,
        bytes: bytes,
        expectedVersion: expectedVersion,
      ),
    );
  }

  Future<SubmissionReceipt> submitTechnicianProfile(int expectedVersion) {
    if (_pendingSubmitVersion != expectedVersion || _pendingSubmitKey == null) {
      _pendingSubmitVersion = expectedVersion;
      _pendingSubmitKey = newIdempotencyKey();
    }
    return _authorized(
      (token) => _api.submitTechnicianProfile(
        accessToken: token,
        expectedVersion: expectedVersion,
        idempotencyKey: _pendingSubmitKey!,
      ),
    );
  }

  Future<void> _bootstrapOnce() async {
    TokenBundle? stored;
    try {
      stored = await _store.read();
    } catch (_) {
      stored = null;
    }

    if (stored == null) {
      _tokens = null;
      _account = null;
      _status = SessionStatus.signedOut;
      _errorMessage = null;
      _notify();
      return;
    }

    _tokens = stored;
    _status = SessionStatus.checking;
    _errorMessage = null;
    _notify();

    try {
      _account = await _authorized(_api.me);
      _status = SessionStatus.signedIn;
    } on SessionExpiredException {
      await _clearLocal();
      return;
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _clearLocal();
        return;
      }
      _status = SessionStatus.unavailable;
      _errorMessage = error.message;
    } catch (_) {
      _status = SessionStatus.unavailable;
      _errorMessage = 'Impossible de joindre le serveur.';
    }
    _notify();
  }

  Future<T> _authorized<T>(
    Future<T> Function(String accessToken) request,
  ) async {
    if (_tokens == null) throw const SessionExpiredException();
    await _ensureFreshAccess();

    try {
      return await request(_tokens!.accessToken);
    } on ApiException catch (error) {
      if (!error.isUnauthorized) rethrow;
      await _refreshTokens();

      try {
        return await request(_tokens!.accessToken);
      } on ApiException catch (retryError) {
        if (retryError.isUnauthorized) {
          await _clearLocal();
          throw const SessionExpiredException();
        }
        rethrow;
      }
    }
  }

  Future<void> _ensureFreshAccess() async {
    final tokens = _tokens;
    if (tokens == null) throw const SessionExpiredException();
    if (!tokens.accessExpired) return;
    await _refreshTokens();
  }

  Future<void> _refreshTokens() {
    final running = _refreshFuture;
    if (running != null) return running;

    final future = _refreshOnce();
    _refreshFuture = future;
    return future.whenComplete(() {
      if (identical(_refreshFuture, future)) _refreshFuture = null;
    });
  }

  Future<void> _refreshOnce() async {
    final current = _tokens;
    if (current == null) throw const SessionExpiredException();

    try {
      final next = await _api.refresh(current.refreshToken);
      _tokens = next;
      await _store.write(next);
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _clearLocal();
        throw const SessionExpiredException();
      }
      rethrow;
    }
  }

  Future<void> _clearLocal() async {
    _tokens = null;
    _account = null;
    _status = SessionStatus.signedOut;
    _errorMessage = null;
    _pendingSubmitKey = null;
    _pendingSubmitVersion = null;
    try {
      await _store.clear();
    } catch (_) {}
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
