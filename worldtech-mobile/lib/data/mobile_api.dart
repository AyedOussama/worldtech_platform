import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_config.dart';
import 'mobile_models.dart';

abstract interface class MobileGateway {
  Future<void> registerTechnician({
    required String email,
    required String password,
  });

  Future<TokenBundle> login({required String email, required String password});

  Future<TokenBundle> refresh(String refreshToken);

  Future<void> logout(String refreshToken);

  Future<AccountView> me(String accessToken);

  Future<TechnicianDossier> startTechnicianDossier(String accessToken);

  Future<TechnicianDossier> technicianDossier(String accessToken);

  Future<TechnicianDossier> saveTechnicianProfile({
    required String accessToken,
    required TechnicianProfile profile,
    required int expectedVersion,
  });

  Future<TechnicianDossier> uploadTechnicianCv({
    required String accessToken,
    required String fileName,
    required List<int> bytes,
    required int expectedVersion,
  });

  Future<SubmissionReceipt> submitTechnicianProfile({
    required String accessToken,
    required int expectedVersion,
    required String idempotencyKey,
  });

  Future<MissionPage> nearbyMissions({
    required String accessToken,
    required double latitude,
    required double longitude,
    int radiusKm,
    int size,
    String? cursor,
    List<String> skills,
  });

  Future<CommandReceipt> applyToMission({
    required String accessToken,
    required String missionId,
    required int financialRevision,
    required String idempotencyKey,
  });

  Future<CommandReceipt> withdrawApplication({
    required String accessToken,
    required String missionId,
    required String idempotencyKey,
  });

  Future<List<OwnApplication>> myApplications(String accessToken);

  Future<List<OwnAssignment>> myAssignments(String accessToken);

  Future<CommandReceipt> confirmAssignment({
    required String accessToken,
    required String assignmentId,
    required int financialRevision,
    required String idempotencyKey,
  });

  Future<CommandReceipt> declineAssignment({
    required String accessToken,
    required String assignmentId,
    required String idempotencyKey,
  });
}

class MobileApi implements MobileGateway {
  factory MobileApi({
    http.Client? client,
    String? baseUrl,
    Duration timeout = const Duration(seconds: 20),
  }) {
    return MobileApi._(
      client ?? http.Client(),
      (baseUrl ?? ApiConfig.baseUrl).replaceFirst(RegExp(r'/+$'), ''),
      timeout,
    );
  }

  MobileApi._(this._client, this._baseUrl, this._timeout);

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;

  @override
  Future<void> registerTechnician({
    required String email,
    required String password,
  }) async {
    await _send(
      'POST',
      _uri('/api/mobile/v1/onboarding/technician/register'),
      body: {'email': email, 'password': password},
      allowEmpty: true,
    );
  }

  @override
  Future<TokenBundle> login({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      'POST',
      _uri('/api/mobile/v1/auth/login'),
      body: {'email': email, 'password': password},
    );
    return _readModel(
      response,
      () => TokenBundle.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<TokenBundle> refresh(String refreshToken) async {
    final response = await _send(
      'POST',
      _uri('/api/mobile/v1/auth/refresh'),
      body: {'refreshToken': refreshToken},
    );
    return _readModel(
      response,
      () => TokenBundle.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<void> logout(String refreshToken) async {
    await _send(
      'POST',
      _uri('/api/mobile/v1/auth/logout'),
      body: {'refreshToken': refreshToken},
      allowEmpty: true,
    );
  }

  @override
  Future<AccountView> me(String accessToken) async {
    final response = await _send(
      'GET',
      _uri('/api/mobile/v1/me'),
      accessToken: accessToken,
    );
    return _readModel(
      response,
      () => AccountView.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<TechnicianDossier> startTechnicianDossier(String accessToken) async {
    final response = await _send(
      'POST',
      _uri('/api/mobile/v1/onboarding/technician/start'),
      accessToken: accessToken,
    );
    return _readModel(
      response,
      () => TechnicianDossier.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<TechnicianDossier> technicianDossier(String accessToken) async {
    final response = await _send(
      'GET',
      _uri('/api/mobile/v1/onboarding/technician'),
      accessToken: accessToken,
    );
    return _readModel(
      response,
      () => TechnicianDossier.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<TechnicianDossier> saveTechnicianProfile({
    required String accessToken,
    required TechnicianProfile profile,
    required int expectedVersion,
  }) async {
    final response = await _send(
      'POST',
      _uri('/api/mobile/v1/onboarding/technician/profile'),
      body: profile.toJson(),
      accessToken: accessToken,
      extraHeaders: {'If-Match': '"$expectedVersion"'},
    );
    return _readModel(
      response,
      () => TechnicianDossier.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<TechnicianDossier> uploadTechnicianCv({
    required String accessToken,
    required String fileName,
    required List<int> bytes,
    required int expectedVersion,
  }) async {
    final uri = _uri('/api/mobile/v1/onboarding/technician/cv');
    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $accessToken',
          'If-Match': '"$expectedVersion"',
        })
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: fileName,
            contentType: MediaType('application', 'pdf'),
          ),
        );
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(_timeout);
      _throwIfFailure(response);
      if (response.bodyBytes.isEmpty) {
        throw const ApiException(
          message: 'Le serveur a renvoyé une réponse vide.',
        );
      }
      final dossier = _readModel<TechnicianDossier>(
        response,
        () => TechnicianDossier.fromJson(_jsonObject(response)),
      );
      return dossier;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        message: 'Le serveur met trop de temps à répondre.',
        isNetwork: true,
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Serveur injoignable. Vérifiez votre connexion.',
        isNetwork: true,
      );
    } catch (_) {
      throw const ApiException(
        message: 'Serveur injoignable. Vérifiez votre connexion.',
        isNetwork: true,
      );
    }
  }

  @override
  Future<SubmissionReceipt> submitTechnicianProfile({
    required String accessToken,
    required int expectedVersion,
    required String idempotencyKey,
  }) async {
    final response = await _send(
      'POST',
      _uri('/api/mobile/v1/onboarding/technician/submit'),
      accessToken: accessToken,
      extraHeaders: {
        'If-Match': '"$expectedVersion"',
        'Idempotency-Key': idempotencyKey,
      },
    );
    return _readModel(
      response,
      () => SubmissionReceipt.fromJson(_jsonObject(response)),
    );
  }

  @override
  Future<MissionPage> nearbyMissions({
    required String accessToken,
    required double latitude,
    required double longitude,
    int radiusKm = 50,
    int size = 20,
    String? cursor,
    List<String> skills = const [],
  }) async {
    final uri = _uri(
      '/api/mobile/v1/technician/missions/nearby',
      query: {
        'latitude': latitude.toStringAsFixed(6),
        'longitude': longitude.toStringAsFixed(6),
        'radiusKm': '$radiusKm',
        'size': '$size',
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      },
      repeatedQuery: {if (skills.isNotEmpty) 'skills': skills},
    );
    final response = await _send('GET', uri, accessToken: accessToken);
    return _readModel(
      response,
      () => MissionPage.fromJson(_jsonObject(response)),
    );
  }

  static const String _technicianRoot = '/api/mobile/v1/technician';

  /// Taille maximale acceptée par le serveur : l'historique d'un technicien
  /// tient sur une page.
  static const int _historySize = 100;

  @override
  Future<CommandReceipt> applyToMission({
    required String accessToken,
    required String missionId,
    required int financialRevision,
    required String idempotencyKey,
  }) {
    return _command(
      '$_technicianRoot/missions/${Uri.encodeComponent(missionId)}/applications',
      accessToken: accessToken,
      idempotencyKey: idempotencyKey,
      body: {'financialRevision': financialRevision},
    );
  }

  @override
  Future<CommandReceipt> withdrawApplication({
    required String accessToken,
    required String missionId,
    required String idempotencyKey,
  }) {
    return _command(
      '$_technicianRoot/missions/${Uri.encodeComponent(missionId)}'
      '/applications/withdraw',
      accessToken: accessToken,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<List<OwnApplication>> myApplications(String accessToken) async {
    final response = await _send(
      'GET',
      _uri(
        '$_technicianRoot/applications',
        query: {'page': '0', 'size': '$_historySize'},
      ),
      accessToken: accessToken,
    );
    return _readModel(
      response,
      () => parseItems(_jsonObject(response), OwnApplication.fromJson),
    );
  }

  @override
  Future<List<OwnAssignment>> myAssignments(String accessToken) async {
    final response = await _send(
      'GET',
      _uri(
        '$_technicianRoot/assignments',
        query: {'page': '0', 'size': '$_historySize'},
      ),
      accessToken: accessToken,
    );
    return _readModel(
      response,
      () => parseItems(_jsonObject(response), OwnAssignment.fromJson),
    );
  }

  @override
  Future<CommandReceipt> confirmAssignment({
    required String accessToken,
    required String assignmentId,
    required int financialRevision,
    required String idempotencyKey,
  }) {
    return _command(
      '$_technicianRoot/assignments/${Uri.encodeComponent(assignmentId)}'
      '/confirm',
      accessToken: accessToken,
      idempotencyKey: idempotencyKey,
      body: {'financialRevision': financialRevision},
    );
  }

  @override
  Future<CommandReceipt> declineAssignment({
    required String accessToken,
    required String assignmentId,
    required String idempotencyKey,
  }) {
    return _command(
      '$_technicianRoot/assignments/${Uri.encodeComponent(assignmentId)}'
      '/decline',
      accessToken: accessToken,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<CommandReceipt> _command(
    String path, {
    required String accessToken,
    required String idempotencyKey,
    Map<String, Object?>? body,
  }) async {
    final response = await _send(
      'POST',
      _uri(path),
      body: body,
      accessToken: accessToken,
      extraHeaders: {'Idempotency-Key': idempotencyKey},
    );
    return _readModel(
      response,
      () => CommandReceipt.fromJson(_jsonObject(response)),
    );
  }

  Uri _uri(
    String path, {
    Map<String, String>? query,
    Map<String, List<String>>? repeatedQuery,
  }) {
    final uri = Uri.parse('$_baseUrl$path');
    if (query == null && repeatedQuery == null) return uri;

    final parts = <String>[
      if (query != null)
        for (final entry in query.entries)
          '${Uri.encodeQueryComponent(entry.key)}='
              '${Uri.encodeQueryComponent(entry.value)}',
      if (repeatedQuery != null)
        for (final entry in repeatedQuery.entries)
          for (final value in entry.value)
            '${Uri.encodeQueryComponent(entry.key)}='
                '${Uri.encodeQueryComponent(value)}',
    ];
    return Uri.parse('${uri.toString()}?${parts.join('&')}');
  }

  Future<http.Response> _send(
    String method,
    Uri uri, {
    Object? body,
    String? accessToken,
    bool allowEmpty = false,
    Map<String, String>? extraHeaders,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      ...?extraHeaders,
    };

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(_timeout);
      _throwIfFailure(response);
      if (!allowEmpty && response.bodyBytes.isEmpty) {
        throw const ApiException(
          message: 'Le serveur a renvoyé une réponse vide.',
        );
      }
      return response;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        message: 'Le serveur met trop de temps à répondre.',
        isNetwork: true,
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Serveur injoignable. Vérifiez votre connexion.',
        isNetwork: true,
      );
    } catch (_) {
      throw const ApiException(
        message: 'Serveur injoignable. Vérifiez votre connexion.',
        isNetwork: true,
      );
    }
  }

  void _throwIfFailure(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    final problem = _tryJsonObject(response);
    final code = problem?['code'] is String ? problem!['code'] as String : null;
    final retryAfter = int.tryParse(response.headers['retry-after'] ?? '');
    throw ApiException(
      statusCode: response.statusCode,
      code: code,
      retryAfterSeconds: retryAfter,
      message: _messageFor(response.statusCode, code, retryAfter),
    );
  }

  String _messageFor(int status, String? code, int? retryAfter) {
    if (status == 429) {
      if (retryAfter != null && retryAfter > 0) {
        return 'Trop de tentatives. Réessayez dans $retryAfter s.';
      }
      return 'Trop de tentatives. Réessayez dans quelques instants.';
    }
    if (status == 401) {
      return 'E-mail ou mot de passe incorrect, ou session expirée.';
    }
    final assignmentMessage = _assignmentMessage(code);
    if (assignmentMessage != null) return assignmentMessage;
    if (status == 403) {
      return 'Ce compte n’a pas accès à cette opération. Vérifiez votre statut et votre adresse e-mail.';
    }
    if (status == 404) {
      return 'Ressource introuvable.';
    }
    if (status >= 500) {
      return 'Le service est momentanément indisponible.';
    }
    if (code == 'TECHNICIAN_VERSION_STALE') {
      return 'Le dossier a changé. Rechargez-le avant de réessayer.';
    }
    if (code == 'TECHNICIAN_PROFILE_INCOMPLETE') {
      return 'Complétez tous les champs du profil et ajoutez au moins une compétence.';
    }
    if (code == 'TECHNICIAN_STATE_CONFLICT') {
      return 'Ce dossier n’est plus modifiable dans son état actuel.';
    }
    if (code == 'TECHNICIAN_CV_INVALID') {
      return 'Le fichier choisi n’est pas un PDF valide.';
    }
    if (code == 'TECHNICIAN_CV_TOO_LARGE') {
      return 'Le CV dépasse la limite de 5 Mo.';
    }
    if (code == 'TECHNICIAN_CV_NOT_FOUND') {
      return 'Aucun CV PDF n’est encore téléversé.';
    }
    if (code == 'INVALID_IDEMPOTENCY_KEY' || code == 'IDEMPOTENCY_CONFLICT') {
      return 'Cette demande a déjà été traitée ou a expiré. Actualisez avant de réessayer.';
    }
    if (code == 'INVALID_TECHNICIAN_INPUT' ||
        code == 'INVALID_REQUEST' ||
        code == 'INVALID_CLIENT_INPUT') {
      return 'Les informations envoyées sont invalides.';
    }
    return 'La requête n’a pas pu aboutir.';
  }

  /// Codes du lot 08 : 404 ne distingue pas « inexistant » de « pas à vous ».
  String? _assignmentMessage(String? code) {
    return switch (code) {
      'ASSIGNMENT_TERMS_CHANGED' =>
        'Les conditions de la mission ont changé. Relisez-les avant de '
            'continuer.',
      'ASSIGNMENT_EXPIRED' =>
        'Le délai de confirmation est dépassé : la réservation n’est plus '
            'valable.',
      'ASSIGNMENT_STATE_CONFLICT' =>
        'La mission a changé d’état entre-temps. Actualisez la liste.',
      'TECHNICIAN_NOT_ELIGIBLE' =>
        'Votre compte ne permet pas cette action pour le moment.',
      'MISSION_UNAVAILABLE' => 'Cette mission n’est plus disponible.',
      'APPLICATION_NOT_FOUND' => 'Candidature introuvable.',
      'ASSIGNMENT_NOT_FOUND' => 'Réservation introuvable.',
      'INVALID_ASSIGNMENT_INPUT' => 'Les informations envoyées sont invalides.',
      _ => null,
    };
  }

  Map<String, dynamic> _jsonObject(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return Map<String, dynamic>.from(decoded as Map);
  }

  Map<String, dynamic>? _tryJsonObject(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  T _readModel<T>(http.Response response, T Function() parse) {
    try {
      return parse();
    } catch (_) {
      throw const ApiException(message: 'Réponse du serveur illisible.');
    }
  }
}
