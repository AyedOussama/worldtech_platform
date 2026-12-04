import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:worldtech/data/mobile_api.dart';
import 'package:worldtech/data/mobile_models.dart';

Map<String, dynamic> tokenJson() {
  final now = DateTime.now().toUtc();
  return {
    'tokenType': 'Bearer',
    'accessToken': 'access-1',
    'refreshToken': 'refresh-1',
    'accessExpiresAt': now.add(const Duration(minutes: 5)).toIso8601String(),
    'refreshExpiresAt': now.add(const Duration(days: 7)).toIso8601String(),
    'familyExpiresAt': now.add(const Duration(days: 30)).toIso8601String(),
  };
}

void main() {
  test(
    'technician registration posts the minimal contract and accepts 202',
    () async {
      late http.Request captured;
      final api = MobileApi(
        baseUrl: 'http://example.test:18080',
        client: MockClient((request) async {
          captured = request;
          return http.Response('', 202);
        }),
      );

      await api.registerTechnician(
        email: 'new.tech@example.test',
        password: 'a-long-enough-password',
      );

      expect(captured.method, 'POST');
      expect(
        captured.url.path,
        '/api/mobile/v1/onboarding/technician/register',
      );
      expect(jsonDecode(captured.body) as Map<String, dynamic>, {
        'email': 'new.tech@example.test',
        'password': 'a-long-enough-password',
      });
    },
  );

  test('login posts JSON to the mobile endpoint and parses tokens', () async {
    late http.Request captured;
    final api = MobileApi(
      baseUrl: 'http://example.test:18080/',
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(tokenJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final tokens = await api.login(
      email: 'tech@example.test',
      password: 'a-long-enough-password',
    );

    expect(
      captured.url.toString(),
      'http://example.test:18080/api/mobile/v1/auth/login',
    );
    expect(captured.method, 'POST');
    expect(captured.headers['content-type'], startsWith('application/json'));
    expect(captured.headers.containsKey('cookie'), isFalse);
    expect(
      (jsonDecode(captured.body) as Map<String, dynamic>)['email'],
      'tech@example.test',
    );
    expect(tokens.accessToken, 'access-1');
    expect(tokens.refreshToken, 'refresh-1');
  });

  test('nearby missions sends bearer auth, pagination and skills', () async {
    late http.Request captured;
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'items': [
              {
                'missionId': 'mission-1',
                'title': 'Maintenance réseau',
                'publicSummary': 'Intervention préventive sur le réseau.',
                'publicLabel': 'Paris 15e',
                'skills': ['Réseau', 'Support'],
                'windowStart': '2026-11-24T09:00:00Z',
                'windowEnd': '2026-11-24T12:00:00Z',
                'publicLatitude': '48.856600',
                'publicLongitude': '2.352200',
                'distanceMeters': 2450,
                'financial': {
                  'revision': 1,
                  'remuneration': '230.00',
                  'expenses': '25.50',
                  'currency': 'EUR',
                  'taxBasis': 'HT',
                  'remunerationBasis': 'FIXED',
                  'expensesBasis': 'FIXED',
                },
              },
            ],
            'nextCursor': 'cursor-2',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final page = await api.nearbyMissions(
      accessToken: 'access-1',
      latitude: 48.8566,
      longitude: 2.3522,
      radiusKm: 75,
      size: 10,
      cursor: 'cursor-1',
      skills: const ['Réseau', 'Support'],
    );

    expect(captured.headers['authorization'], 'Bearer access-1');
    expect(captured.url.path, '/api/mobile/v1/technician/missions/nearby');
    expect(captured.url.queryParameters['latitude'], '48.856600');
    expect(captured.url.queryParameters['longitude'], '2.352200');
    expect(captured.url.queryParameters['radiusKm'], '75');
    expect(captured.url.queryParameters['size'], '10');
    expect(captured.url.queryParameters['cursor'], 'cursor-1');
    expect(captured.url.queryParametersAll['skills'], ['Réseau', 'Support']);
    expect(page.items, hasLength(1));
    expect(page.items.first.title, 'Maintenance réseau');
    expect(page.items.first.distanceMeters, 2450);
    expect(page.nextCursor, 'cursor-2');
  });

  test(
    'saves a technician profile with optimistic versioning and parses it',
    () async {
      late http.Request captured;
      final api = MobileApi(
        baseUrl: 'http://example.test:18080',
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'dossierId': 'dossier-1',
              'state': 'DRAFT',
              'version': 4,
              'profile': {
                'firstName': 'Alex',
                'lastName': 'Exemple',
                'phone': '+33 6 12 34 56 78',
                'baseCity': 'Paris',
                'radiusKm': 75,
                'declaredSkills': ['Réseau', 'Support'],
              },
              'documentsStatus': 'PROVIDED',
              'cv': {
                'fileName': 'cv.pdf',
                'sizeBytes': 2048,
                'sha256': 'a' * 64,
                'uploadedAt': '2026-01-01T10:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final dossier = await api.saveTechnicianProfile(
        accessToken: 'access-1',
        profile: const TechnicianProfile(
          firstName: 'Alex',
          lastName: 'Exemple',
          phone: '+33 6 12 34 56 78',
          baseCity: 'Paris',
          radiusKm: 75,
          declaredSkills: ['Réseau', 'Support'],
        ),
        expectedVersion: 3,
      );

      expect(captured.url.path, '/api/mobile/v1/onboarding/technician/profile');
      expect(captured.method, 'POST');
      expect(captured.headers['if-match'], '"3"');
      expect(captured.headers['authorization'], 'Bearer access-1');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body.containsKey('cvUrl'), isFalse);
      expect(body['radiusKm'], 75);
      expect(dossier.version, 4);
      expect(dossier.profile.declaredSkills, ['Réseau', 'Support']);
      expect(dossier.documentsStatus, 'PROVIDED');
      expect(dossier.cv?.fileName, 'cv.pdf');
      expect(dossier.cv?.sizeBytes, 2048);
    },
  );

  test('submits a technician dossier with version and idempotency', () async {
    late http.Request captured;
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({'version': 5, 'state': 'SUBMITTED'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final receipt = await api.submitTechnicianProfile(
      accessToken: 'access-1',
      expectedVersion: 4,
      idempotencyKey: 'idempotency-key-1234',
    );

    expect(captured.url.path, '/api/mobile/v1/onboarding/technician/submit');
    expect(captured.headers['if-match'], '"4"');
    expect(captured.headers['idempotency-key'], 'idempotency-key-1234');
    expect(receipt.version, 5);
    expect(receipt.state, 'SUBMITTED');
  });

  test(
    'uploads a technician CV as multipart with optimistic version',
    () async {
      late http.Request captured;
      final api = MobileApi(
        baseUrl: 'http://example.test:18080',
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'dossierId': 'dossier-1',
              'state': 'DRAFT',
              'version': 6,
              'profile': {
                'firstName': 'Alex',
                'lastName': 'Exemple',
                'phone': '+33 6 12 34 56 78',
                'baseCity': 'Paris',
                'radiusKm': 75,
                'declaredSkills': ['Réseau'],
              },
              'documentsStatus': 'PROVIDED',
              'cv': {
                'fileName': 'mon-cv.pdf',
                'sizeBytes': 18,
                'sha256': 'b' * 64,
                'uploadedAt': '2026-01-02T10:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final dossier = await api.uploadTechnicianCv(
        accessToken: 'access-1',
        fileName: 'mon-cv.pdf',
        bytes: utf8.encode('%PDF-1.7\n%%EOF\n'),
        expectedVersion: 5,
      );

      expect(captured.url.path, '/api/mobile/v1/onboarding/technician/cv');
      expect(captured.method, 'POST');
      expect(captured.headers['if-match'], '"5"');
      expect(captured.headers['authorization'], 'Bearer access-1');
      expect(
        captured.headers['content-type'],
        startsWith('multipart/form-data; boundary='),
      );
      final body = latin1.decode(captured.bodyBytes);
      expect(body, contains('filename="mon-cv.pdf"'));
      expect(body, contains('%PDF-1.7'));
      expect(dossier.version, 6);
      expect(dossier.cv?.fileName, 'mon-cv.pdf');
      expect(dossier.documentsStatus, 'PROVIDED');
    },
  );

  test('maps a 429 problem with Retry-After', () async {
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'code': 'TOO_MANY_REQUESTS'}),
          429,
          headers: {'retry-after': '42'},
        ),
      ),
    );

    await expectLater(
      api.login(email: 'tech@example.test', password: 'password'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 429)
            .having((error) => error.retryAfterSeconds, 'retryAfter', 42)
            .having((error) => error.message, 'message', contains('42 s')),
      ),
    );
  });

  test('maps a transport failure to a network problem', () async {
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );

    await expectLater(
      api.me('access-1'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.isNetwork, 'isNetwork', isTrue)
            .having((error) => error.statusCode, 'statusCode', isNull),
      ),
    );
  });

  test('rejects a malformed success response', () async {
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient((_) async => http.Response('not-json', 200)),
    );

    await expectLater(
      api.me('access-1'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Réponse du serveur illisible.',
        ),
      ),
    );
  });

  test('logout accepts an empty 204 response', () async {
    late http.Request captured;
    final api = MobileApi(
      baseUrl: 'http://example.test:18080',
      client: MockClient((request) async {
        captured = request;
        return http.Response('', 204);
      }),
    );

    await api.logout('refresh-1');

    expect(captured.url.path, '/api/mobile/v1/auth/logout');
    expect(
      (jsonDecode(captured.body) as Map<String, dynamic>)['refreshToken'],
      'refresh-1',
    );
  });
}
