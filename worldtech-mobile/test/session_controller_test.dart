import 'package:flutter_test/flutter_test.dart';

import 'package:worldtech/controllers/session_controller.dart';
import 'package:worldtech/data/mobile_models.dart';

import 'support/fakes.dart';

void main() {
  test('bootstrap without stored tokens signs out', () async {
    final gateway = FakeGateway();
    final store = MemorySessionStore();
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.bootstrap();

    expect(controller.status, SessionStatus.signedOut);
    expect(controller.hasSession, isFalse);
    expect(gateway.meCalls, 0);
  });

  test('bootstrap restores a valid session', () async {
    final gateway = FakeGateway();
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.bootstrap();

    expect(controller.status, SessionStatus.signedIn);
    expect(controller.hasSession, isTrue);
    expect(controller.canDiscover, isTrue);
    expect(gateway.refreshCalls, 0);
    expect(gateway.meCalls, 1);
  });

  test('bootstrap refreshes an expired access token', () async {
    final gateway = FakeGateway();
    final store = MemorySessionStore(
      testTokens(
        accessExpiresAt: DateTime.now().toUtc().subtract(
          const Duration(minutes: 1),
        ),
      ),
    );
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.bootstrap();

    expect(controller.status, SessionStatus.signedIn);
    expect(gateway.refreshCalls, 1);
    expect(store.writes, 1);
    expect(store.tokens, isNotNull);
  });

  test('login persists tokens and loads the active technician', () async {
    final gateway = FakeGateway();
    final store = MemorySessionStore();
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.login(email: 'tech@example.test', password: 'password');

    expect(controller.status, SessionStatus.signedIn);
    expect(controller.canDiscover, isTrue);
    expect(controller.account?.userId, isNotEmpty);
    expect(store.tokens, isNotNull);
    expect(store.writes, 1);
    expect(gateway.loginCalls, 1);
  });

  test(
    'a pending technician can sign in but cannot discover missions',
    () async {
      final gateway = FakeGateway(account: pendingTechnician());
      final store = MemorySessionStore();
      final controller = SessionController(api: gateway, store: store);
      addTearDown(controller.dispose);

      await controller.login(
        email: 'pending@example.test',
        password: 'password',
      );

      expect(controller.status, SessionStatus.signedIn);
      expect(controller.hasSession, isTrue);
      expect(controller.canDiscover, isFalse);
    },
  );

  test('a 401 on missions refreshes once and retries', () async {
    final gateway = FakeGateway()
      ..nearbyError = const ApiException(statusCode: 401, message: 'expired')
      ..nearbyFailuresRemaining = 1;
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.bootstrap();

    final page = await controller.nearbyMissions(
      latitude: 48.8566,
      longitude: 2.3522,
    );

    expect(page.items, isNotEmpty);
    expect(gateway.nearbyCalls, 2);
    expect(gateway.refreshCalls, 1);
  });

  test('concurrent expired calls share one refresh', () async {
    final expired = testTokens(
      accessExpiresAt: DateTime.now().toUtc().subtract(
        const Duration(minutes: 1),
      ),
    );
    final gateway = FakeGateway(tokens: expired)
      ..refreshedTokens = expired
      ..refreshDelay = const Duration(milliseconds: 30);
    final store = MemorySessionStore();
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.login(email: 'tech@example.test', password: 'password');
    final refreshesAfterLogin = gateway.refreshCalls;

    await Future.wait([
      controller.nearbyMissions(latitude: 48.8566, longitude: 2.3522),
      controller.nearbyMissions(latitude: 48.8566, longitude: 2.3522),
    ]);

    expect(gateway.refreshCalls, refreshesAfterLogin + 1);
    expect(gateway.nearbyCalls, 2);
  });

  test('a rejected refresh clears the local session', () async {
    final gateway = FakeGateway()
      ..refreshError = const ApiException(statusCode: 401, message: 'expired');
    final store = MemorySessionStore(
      testTokens(
        accessExpiresAt: DateTime.now().toUtc().subtract(
          const Duration(minutes: 1),
        ),
      ),
    );
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);

    await controller.bootstrap();

    expect(controller.status, SessionStatus.signedOut);
    expect(controller.hasSession, isFalse);
    expect(store.tokens, isNull);
    expect(store.clears, greaterThanOrEqualTo(1));
  });

  test('logout clears local tokens even when the server is offline', () async {
    final gateway = FakeGateway()
      ..logoutError = const ApiException(message: 'offline', isNetwork: true);
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.bootstrap();

    await controller.logout();

    expect(controller.status, SessionStatus.signedOut);
    expect(controller.hasSession, isFalse);
    expect(store.tokens, isNull);
    expect(gateway.logoutCalls, 1);
  });

  test(
    'a network error during bootstrap keeps tokens but marks unavailable',
    () async {
      final gateway = FakeGateway()
        ..meError = const ApiException(message: 'offline', isNetwork: true);
      final store = MemorySessionStore(testTokens());
      final controller = SessionController(api: gateway, store: store);
      addTearDown(controller.dispose);

      await controller.bootstrap();

      expect(controller.status, SessionStatus.unavailable);
      expect(controller.hasSession, isTrue);
      expect(store.tokens, isNotNull);
    },
  );

  test('submission reuses its idempotency key for the same version', () async {
    final gateway = FakeGateway(account: pendingTechnician());
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.bootstrap();

    await controller.submitTechnicianProfile(3);
    final firstKey = gateway.lastIdempotencyKey;
    await controller.submitTechnicianProfile(3);
    expect(gateway.lastIdempotencyKey, firstKey);

    await controller.submitTechnicianProfile(4);
    expect(gateway.lastIdempotencyKey, isNot(firstKey));
    expect(gateway.lastIdempotencyKey, isNotEmpty);
    expect(gateway.submitProfileCalls, 3);
  });

  test('saves the profile with the expected version', () async {
    final gateway = FakeGateway(account: pendingTechnician());
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.bootstrap();

    final saved = await controller.saveTechnicianProfile(
      sampleTechnicianProfile(),
      7,
    );

    expect(gateway.lastProfileVersion, 7);
    expect(gateway.lastSavedProfile?.firstName, 'Alex');
    expect(saved.version, 8);
    expect(gateway.saveProfileCalls, 1);
  });

  test('uploads the CV with the expected version', () async {
    final gateway = FakeGateway(account: pendingTechnician());
    final store = MemorySessionStore(testTokens());
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.bootstrap();

    final saved = await controller.uploadTechnicianCv(
      fileName: 'mon-cv.pdf',
      bytes: const [0x25, 0x50, 0x44, 0x46, 0x2D],
      expectedVersion: 8,
    );

    expect(gateway.lastCvName, 'mon-cv.pdf');
    expect(gateway.lastCvVersion, 8);
    expect(gateway.uploadCvCalls, 1);
    expect(saved.cv?.fileName, 'mon-cv.pdf');
    expect(saved.version, 9);
  });

  test('refreshAccount promotes a pending account to active', () async {
    final gateway = FakeGateway(account: pendingTechnician());
    final store = MemorySessionStore();
    final controller = SessionController(api: gateway, store: store);
    addTearDown(controller.dispose);
    await controller.login(email: 'pending@example.test', password: 'password');
    expect(controller.canDiscover, isFalse);

    gateway.account = activeTechnician();
    await controller.refreshAccount();

    expect(controller.canDiscover, isTrue);
    expect(controller.status, SessionStatus.signedIn);
  });
}
