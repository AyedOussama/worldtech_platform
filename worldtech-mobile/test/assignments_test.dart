import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:worldtech/controllers/session_controller.dart';
import 'package:worldtech/data/mobile_api.dart';
import 'package:worldtech/data/mobile_models.dart';
import 'package:worldtech/screens/login_screen.dart';
import 'package:worldtech/screens/mission_detail_sheet.dart';
import 'package:worldtech/screens/missions_screen.dart';
import 'package:worldtech/screens/my_missions_screen.dart';
import 'package:worldtech/session_scope.dart';
import 'package:worldtech/theme/app_theme.dart';
import 'package:worldtech/utils/display_format.dart';

import 'support/fakes.dart';

const _missionId = '5e2f07b9-6fea-430b-b57c-b63fc74c8b19';

http.Response _json(Object body, [int status = 200]) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, dynamic> _missionJson() => {
  'missionId': _missionId,
  'title': 'Maintenance réseau',
  'publicSummary': 'Résumé',
  'skills': ['Réseau'],
  'windowStart': '2026-12-20T08:00:00Z',
  'windowEnd': '2026-12-20T11:00:00Z',
  'publicLatitude': '48.85',
  'publicLongitude': '2.35',
  'publicLabel': 'Paris 15e',
  'published': false,
};

Map<String, dynamic> _termsJson(int revision, String remuneration) => {
  'revision': revision,
  'remuneration': remuneration,
  'expenses': null,
  'currency': 'EUR',
  'taxBasis': 'HT',
  'remunerationBasis': 'FIXED',
  'expensesBasis': 'FIXED',
};

const _networkError = ApiException(
  message: 'Serveur injoignable.',
  isNetwork: true,
);

ApiException _conflict(String code) =>
    ApiException(statusCode: 409, code: code, message: 'conflit $code');

void main() {
  group('MobileApi lot 08', () {
    test('apply posts the seen revision with an idempotency key', () async {
      late http.Request captured;
      final api = MobileApi(
        baseUrl: 'http://example.test',
        client: MockClient((request) async {
          captured = request;
          return _json({
            'resourceId': 'app-1',
            'version': 1,
            'state': 'SUBMITTED',
          });
        }),
      );

      final receipt = await api.applyToMission(
        accessToken: 'token',
        missionId: _missionId,
        financialRevision: 3,
        idempotencyKey: 'key-1',
      );

      expect(captured.method, 'POST');
      expect(
        captured.url.path,
        '/api/mobile/v1/technician/missions/$_missionId/applications',
      );
      expect(captured.headers['Idempotency-Key'], 'key-1');
      expect(captured.headers['Authorization'], 'Bearer token');
      expect(jsonDecode(captured.body), {'financialRevision': 3});
      expect(receipt.state, 'SUBMITTED');
    });

    test('withdraw and decline send no body', () async {
      final requests = <http.Request>[];
      final api = MobileApi(
        baseUrl: 'http://example.test',
        client: MockClient((request) async {
          requests.add(request);
          return _json({'resourceId': 'x', 'version': 2, 'state': 'OK'});
        }),
      );

      await api.withdrawApplication(
        accessToken: 't',
        missionId: _missionId,
        idempotencyKey: 'k1',
      );
      await api.declineAssignment(
        accessToken: 't',
        assignmentId: 'asg-1',
        idempotencyKey: 'k2',
      );

      expect(
        requests[0].url.path,
        '/api/mobile/v1/technician/missions/$_missionId/applications/withdraw',
      );
      expect(
        requests[1].url.path,
        '/api/mobile/v1/technician/assignments/asg-1/decline',
      );
      expect(requests.every((r) => r.body.isEmpty), isTrue);
      expect(requests[1].headers['Idempotency-Key'], 'k2');
    });

    test('assignments parse reservation and accepted terms', () async {
      late Uri captured;
      final api = MobileApi(
        baseUrl: 'http://example.test',
        client: MockClient((request) async {
          captured = request.url;
          return _json({
            'items': [
              {
                'assignmentId': 'asg-1',
                'state': 'RESERVED',
                'reservedAt': '2026-12-09T08:00:00Z',
                'expiresAt': '2026-12-10T08:00:00Z',
                'decidedAt': null,
                'mission': _missionJson(),
                'currentTerms': _termsJson(2, '260.00'),
                'acceptedTerms': null,
              },
              {
                'assignmentId': 'asg-0',
                'state': 'CONFIRMED',
                'reservedAt': '2026-12-01T08:00:00Z',
                'expiresAt': '2026-12-02T08:00:00Z',
                'decidedAt': '2026-12-01T09:00:00Z',
                'mission': _missionJson(),
                'currentTerms': null,
                'acceptedTerms': _termsJson(1, '230.00'),
              },
            ],
            'page': 0,
            'size': 100,
          });
        }),
      );

      final items = await api.myAssignments('t');

      expect(captured.path, '/api/mobile/v1/technician/assignments');
      expect(captured.queryParameters['size'], '100');
      expect(items.first.state, AssignmentState.reserved);
      expect(items.first.currentTerms?.revision, 2);
      expect(items.first.mission?.title, 'Maintenance réseau');
      expect(items.last.state, AssignmentState.confirmed);
      expect(items.last.acceptedTerms?.remuneration, '230.00');
      expect(items.last.decidedAt, DateTime.utc(2026, 12, 1, 9));
    });

    test('discovery exposes the financial revision', () {
      final summary = MissionSummary.fromJson({
        ..._missionJson(),
        'distanceMeters': 1200,
        'financial': _termsJson(4, '230.00'),
      });
      expect(summary.terms.revision, 4);
    });

    test('lot 08 problem codes get explicit messages', () async {
      Future<ApiException> failWith(int status, String code) async {
        final api = MobileApi(
          baseUrl: 'http://example.test',
          client: MockClient(
            (_) async => _json({'status': status, 'code': code}, status),
          ),
        );
        try {
          await api.confirmAssignment(
            accessToken: 't',
            assignmentId: 'a',
            financialRevision: 1,
            idempotencyKey: 'k',
          );
        } on ApiException catch (error) {
          return error;
        }
        fail('expected an ApiException');
      }

      expect(
        (await failWith(409, 'ASSIGNMENT_TERMS_CHANGED')).message,
        contains('conditions de la mission ont changé'),
      );
      expect(
        (await failWith(409, 'ASSIGNMENT_EXPIRED')).message,
        contains('délai de confirmation est dépassé'),
      );
      expect(
        (await failWith(404, 'ASSIGNMENT_NOT_FOUND')).message,
        'Réservation introuvable.',
      );
    });
  });

  group('SessionController idempotency keys', () {
    Future<SessionController> signedIn(FakeGateway gateway) async {
      final controller = SessionController(
        api: gateway,
        store: MemorySessionStore(testTokens()),
      );
      await controller.bootstrap();
      return controller;
    }

    test('a network failure keeps the key, a final answer drops it', () async {
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      final controller = await signedIn(gateway);
      addTearDown(controller.dispose);
      final id = gateway.assignments.single.id;

      gateway.confirmError = _networkError;
      await expectLater(controller.confirmAssignment(id, 2), throwsA(anything));
      gateway.confirmError = null;
      await controller.confirmAssignment(id, 2);
      expect(gateway.commandKeys[0], gateway.commandKeys[1]);

      gateway.declineError = _conflict('ASSIGNMENT_STATE_CONFLICT');
      await expectLater(controller.declineAssignment(id), throwsA(anything));
      await expectLater(controller.declineAssignment(id), throwsA(anything));
      expect(gateway.commandKeys[2], isNot(gateway.commandKeys[3]));
    });

    test('a new revision gets a new key', () async {
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      final controller = await signedIn(gateway);
      addTearDown(controller.dispose);
      final id = gateway.assignments.single.id;

      gateway.confirmError = _networkError;
      await expectLater(controller.confirmAssignment(id, 2), throwsA(anything));
      await expectLater(controller.confirmAssignment(id, 3), throwsA(anything));
      expect(gateway.commandKeys[0], isNot(gateway.commandKeys[1]));
    });

    test('withdrawing settles a pending application key', () async {
      final gateway = FakeGateway();
      final controller = await signedIn(gateway);
      addTearDown(controller.dispose);

      gateway.applyError = _networkError;
      await expectLater(
        controller.applyToMission(_missionId, 1),
        throwsA(anything),
      );
      gateway.applyError = null;
      // Le serveur avait reçu la candidature : le technicien la retire…
      await controller.withdrawApplication(_missionId);
      // … puis candidate de nouveau : la clé d'avant ne doit pas être rejouée.
      await controller.applyToMission(_missionId, 1);

      expect(gateway.commandKeys.first, isNot(gateway.commandKeys.last));
    });
  });

  test('remaining time is rounded down and never negative', () {
    final now = DateTime.utc(2026, 12, 9, 10);
    expect(
      formatRemaining(now.add(const Duration(days: 2, hours: 3)), now),
      'Il reste 2 j 3 h',
    );
    expect(
      formatRemaining(now.add(const Duration(hours: 5, minutes: 7)), now),
      'Il reste 5 h 07',
    );
    expect(
      formatRemaining(now.add(const Duration(minutes: 42)), now),
      'Il reste 42 min',
    );
    expect(formatRemaining(now, now), 'Délai dépassé');
  });

  group('screens', () {
    Future<void> phone(
      WidgetTester tester, [
      Size size = const Size(390, 844),
    ]) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Future<SessionController> pump(
      WidgetTester tester,
      FakeGateway gateway,
      Widget home,
    ) async {
      final controller = SessionController(
        api: gateway,
        store: MemorySessionStore(testTokens()),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        SessionScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: home,
            routes: {LoginScreen.route: (_) => const LoginScreen()},
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('a technician applies from the mission sheet', (tester) async {
      await phone(tester);
      final gateway = FakeGateway();
      await pump(tester, gateway, const MissionsScreen());

      await tester.scrollUntilVisible(
        find.text('Voir et candidater'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voir et candidater'));
      await tester.pumpAndSettle();

      expect(find.text('Conditions proposées'), findsOneWidget);
      await tester.ensureVisible(find.text('Candidater à ces conditions'));
      await tester.tap(find.text('Candidater à ces conditions'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(gateway.applyCalls, 1);
      expect(gateway.lastApplyRevision, 1);
      expect(
        find.text('Candidature envoyée. Suivez-la dans « Mes missions ».'),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(find.text('Voir ma candidature'), findsOneWidget);
      expect(find.text('Candidature envoyée'), findsOneWidget);
    });

    testWidgets('changed terms close the sheet and reload the list', (
      tester,
    ) async {
      await phone(tester);
      final gateway = FakeGateway()
        ..applyError = const ApiException(
          statusCode: 409,
          code: 'ASSIGNMENT_TERMS_CHANGED',
          message: 'Les conditions de la mission ont changé.',
        );
      await pump(tester, gateway, const MissionsScreen());
      final loadsBefore = gateway.nearbyCalls;

      await tester.scrollUntilVisible(
        find.text('Voir et candidater'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voir et candidater'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Candidater à ces conditions'));
      await tester.tap(find.text('Candidater à ces conditions'));
      await tester.pumpAndSettle();

      expect(find.text('Conditions proposées'), findsNothing);
      expect(
        find.text('Les conditions de la mission ont changé.'),
        findsOneWidget,
      );
      expect(gateway.nearbyCalls, loadsBefore + 1);
    });

    testWidgets('a started window cannot be applied to', (tester) async {
      await phone(tester);
      final gateway = FakeGateway();
      final mission = gateway.page.items.single;
      await pump(
        tester,
        gateway,
        Scaffold(
          body: MissionDetailSheet(
            mission: mission,
            application: null,
            now: () => mission.windowStartsAt.add(const Duration(minutes: 1)),
          ),
        ),
      );

      expect(find.text('Candidater à ces conditions'), findsNothing);
      expect(
        find.textContaining('créneau d’intervention a commencé'),
        findsOneWidget,
      );
    });

    testWidgets('a reservation is highlighted on the missions screen', (
      tester,
    ) async {
      await phone(tester);
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      await pump(tester, gateway, const MissionsScreen());

      expect(find.text('Une mission vous est réservée'), findsOneWidget);
      await tester.tap(find.text('Examiner et confirmer'));
      await tester.pumpAndSettle();
      expect(find.text('À confirmer (1)'), findsOneWidget);
    });

    testWidgets('a technician confirms the current revision', (tester) async {
      await phone(tester);
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      await pump(tester, gateway, const MyMissionsScreen());

      expect(find.textContaining('Confirmez avant le'), findsOneWidget);
      expect(find.textContaining('Il reste 22 h'), findsOneWidget);
      expect(find.text('260,00 €'), findsOneWidget);

      await tester.ensureVisible(find.text('Confirmer la mission'));
      await tester.tap(find.text('Confirmer la mission'));
      await tester.pumpAndSettle();
      expect(find.text('Confirmer la mission ?'), findsOneWidget);
      await tester.tap(find.text('Je confirme'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(gateway.confirmCalls, 1);
      expect(gateway.lastConfirmRevision, 2);
      expect(find.text('Missions planifiées (1)'), findsOneWidget);
      expect(find.text('Conditions acceptées'), findsOneWidget);
      expect(find.text('Confirmer la mission'), findsNothing);
    });

    testWidgets('cancelling the dialog sends nothing', (tester) async {
      await phone(tester);
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      await pump(tester, gateway, const MyMissionsScreen());

      await tester.ensureVisible(find.text('Refuser'));
      await tester.tap(find.text('Refuser'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(gateway.declineCalls, 0);
      expect(find.text('Confirmer la mission'), findsOneWidget);
    });

    testWidgets('a technician declines a reservation', (tester) async {
      await phone(tester);
      final gateway = FakeGateway()..assignments = [sampleReservation()];
      await pump(tester, gateway, const MyMissionsScreen());

      await tester.ensureVisible(find.text('Refuser'));
      await tester.tap(find.text('Refuser'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Refuser'));
      await tester.pumpAndSettle();

      expect(gateway.declineCalls, 1);
      expect(find.text('Historique'), findsOneWidget);
      expect(find.text('Refusée'), findsOneWidget);
    });

    testWidgets('changed terms on confirm reload the reservation', (
      tester,
    ) async {
      await phone(tester);
      final gateway = FakeGateway()
        ..assignments = [sampleReservation()]
        ..confirmError = const ApiException(
          statusCode: 409,
          code: 'ASSIGNMENT_TERMS_CHANGED',
          message: 'Les conditions de la mission ont changé.',
        );
      await pump(tester, gateway, const MyMissionsScreen());
      expect(gateway.activityCalls, 1);
      // L'ADMIN a révisé les conditions entre-temps.
      gateway.assignments = [
        sampleReservation(revision: 3, remuneration: '300.00'),
      ];

      await tester.ensureVisible(find.text('Confirmer la mission'));
      await tester.tap(find.text('Confirmer la mission'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Je confirme'));
      await tester.pumpAndSettle();

      expect(
        find.text('Les conditions de la mission ont changé.'),
        findsOneWidget,
      );
      expect(gateway.activityCalls, 2);
      expect(find.text('300,00 €'), findsOneWidget);
      expect(find.text('Confirmer la mission'), findsOneWidget);
    });

    testWidgets('a network failure keeps the reservation for a retry', (
      tester,
    ) async {
      await phone(tester);
      final gateway = FakeGateway()
        ..assignments = [sampleReservation()]
        ..confirmError = _networkError;
      await pump(tester, gateway, const MyMissionsScreen());

      await tester.ensureVisible(find.text('Confirmer la mission'));
      await tester.tap(find.text('Confirmer la mission'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Je confirme'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('ne sera pas appliquée deux fois'),
        findsOneWidget,
      );
      expect(gateway.activityCalls, 1);
      expect(find.text('Confirmer la mission'), findsOneWidget);
    });

    testWidgets('a lapsed reservation can no longer be confirmed', (
      tester,
    ) async {
      await phone(tester);
      final gateway = FakeGateway()
        ..assignments = [
          sampleReservation(
            expiresAt: DateTime.now().toUtc().subtract(
              const Duration(minutes: 5),
            ),
          ),
        ];
      await pump(tester, gateway, const MyMissionsScreen());

      expect(find.text('Délai dépassé'), findsOneWidget);
      expect(find.text('Confirmer la mission'), findsNothing);
    });

    testWidgets('a pending application can be withdrawn', (tester) async {
      await phone(tester);
      final gateway = FakeGateway();
      final controller = await pump(tester, gateway, const MyMissionsScreen());
      await controller.applyToMission(_missionId, 1);
      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();

      expect(find.text('Candidatures en cours (1)'), findsOneWidget);
      await tester.ensureVisible(find.text('Retirer ma candidature'));
      await tester.tap(find.text('Retirer ma candidature'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
      await tester.pumpAndSettle();

      expect(gateway.withdrawCalls, 1);
      expect(find.text('Candidature retirée'), findsOneWidget);
    });

    testWidgets('my missions does not overflow on small screens', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      for (final size in const [Size(320, 568), Size(1440, 1000)]) {
        await phone(tester, size);
        final gateway = FakeGateway()
          ..assignments = [
            sampleReservation(),
            sampleReservation(
              id: 'lapsed',
              expiresAt: now.subtract(const Duration(minutes: 1)),
            ),
            OwnAssignment(
              id: 'confirmed',
              state: AssignmentState.confirmed,
              reservedAt: now,
              expiresAt: now,
              decidedAt: now,
              mission: sampleTechnicianMission(
                title:
                    'Une mission au titre particulièrement long pour '
                    'vérifier le retour à la ligne',
              ),
              acceptedTerms: const MissionTerms(
                revision: 1,
                remuneration: '1250000.00',
              ),
            ),
            OwnAssignment(
              id: 'released',
              state: AssignmentState.released,
              reservedAt: now,
              expiresAt: now,
              decidedAt: now,
              mission: sampleTechnicianMission(),
            ),
          ];
        await pump(tester, gateway, const MyMissionsScreen());
        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'overflow at $size');
      }
    });
  });
}
