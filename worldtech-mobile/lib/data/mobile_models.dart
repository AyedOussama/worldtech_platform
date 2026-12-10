import 'dart:convert';
import 'dart:math';

class TokenBundle {
  const TokenBundle({
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    required this.refreshExpiresAt,
    required this.familyExpiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final DateTime refreshExpiresAt;
  final DateTime familyExpiresAt;

  bool get accessExpired {
    return DateTime.now().isAfter(
      accessExpiresAt.subtract(const Duration(seconds: 15)),
    );
  }

  factory TokenBundle.fromJson(Map<String, dynamic> json) {
    return TokenBundle(
      accessToken: _requiredString(json, 'accessToken'),
      refreshToken: _requiredString(json, 'refreshToken'),
      accessExpiresAt: _requiredDate(json, 'accessExpiresAt'),
      refreshExpiresAt: _requiredDate(json, 'refreshExpiresAt'),
      familyExpiresAt: _requiredDate(json, 'familyExpiresAt'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'accessExpiresAt': accessExpiresAt.toUtc().toIso8601String(),
      'refreshExpiresAt': refreshExpiresAt.toUtc().toIso8601String(),
      'familyExpiresAt': familyExpiresAt.toUtc().toIso8601String(),
    };
  }

  String encode() => jsonEncode(toJson());

  factory TokenBundle.decode(String value) {
    return TokenBundle.fromJson(
      Map<String, dynamic>.from(jsonDecode(value) as Map),
    );
  }
}

class AccountView {
  const AccountView({
    required this.userId,
    required this.status,
    required this.roles,
    required this.emailVerified,
  });

  final String userId;
  final String status;
  final List<String> roles;
  final bool emailVerified;

  bool get isActiveTechnician {
    return status == 'ACTIVE' &&
        emailVerified &&
        roles.length == 1 &&
        roles.first == 'TECHNICIAN';
  }

  factory AccountView.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    if (rawRoles is! List) {
      throw const FormatException('roles');
    }
    return AccountView(
      userId: _requiredString(json, 'userId'),
      status: _requiredString(json, 'status'),
      roles: rawRoles.map((value) => value.toString()).toList(growable: false),
      emailVerified: _requiredBool(json, 'emailVerified'),
    );
  }
}

class TechnicianProfile {
  const TechnicianProfile({
    this.firstName,
    this.lastName,
    this.phone,
    this.baseCity,
    this.radiusKm,
    this.declaredSkills = const [],
  });

  final String? firstName;
  final String? lastName;
  final String? phone;
  final String? baseCity;
  final int? radiusKm;
  final List<String> declaredSkills;

  factory TechnicianProfile.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['declaredSkills'];
    if (rawSkills != null && rawSkills is! List) {
      throw const FormatException('declaredSkills');
    }
    final rawRadius = json['radiusKm'];
    if (rawRadius != null && rawRadius is! num) {
      throw const FormatException('radiusKm');
    }
    return TechnicianProfile(
      firstName: _optionalString(json['firstName']),
      lastName: _optionalString(json['lastName']),
      phone: _optionalString(json['phone']),
      baseCity: _optionalString(json['baseCity']),
      radiusKm: rawRadius == null ? null : (rawRadius as num).toInt(),
      declaredSkills: rawSkills == null
          ? const <String>[]
          : List<String>.unmodifiable(
              rawSkills.map((value) => value.toString()),
            ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'phone': phone,
      'baseCity': baseCity,
      'radiusKm': radiusKm,
      'declaredSkills': declaredSkills,
    };
  }
}

class TechnicianCvMetadata {
  const TechnicianCvMetadata({
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.uploadedAt,
  });

  final String fileName;
  final int sizeBytes;
  final String sha256;
  final DateTime uploadedAt;

  factory TechnicianCvMetadata.fromJson(Map<String, dynamic> json) {
    return TechnicianCvMetadata(
      fileName: _requiredString(json, 'fileName'),
      sizeBytes: _requiredInt(json, 'sizeBytes'),
      sha256: _requiredString(json, 'sha256'),
      uploadedAt: _requiredDate(json, 'uploadedAt'),
    );
  }
}

class TechnicianDossier {
  const TechnicianDossier({
    required this.dossierId,
    required this.state,
    required this.version,
    required this.profile,
    required this.documentsStatus,
    this.cv,
  });

  final String dossierId;
  final String state;
  final int version;
  final TechnicianProfile profile;
  final String documentsStatus;
  final TechnicianCvMetadata? cv;

  factory TechnicianDossier.fromJson(Map<String, dynamic> json) {
    final rawProfile = json['profile'];
    if (rawProfile is! Map) throw const FormatException('profile');
    final rawCv = json['cv'];
    return TechnicianDossier(
      dossierId: _requiredString(json, 'dossierId'),
      state: _requiredString(json, 'state'),
      version: _requiredInt(json, 'version'),
      profile: TechnicianProfile.fromJson(
        Map<String, dynamic>.from(rawProfile),
      ),
      documentsStatus: _requiredString(json, 'documentsStatus'),
      cv: rawCv is Map
          ? TechnicianCvMetadata.fromJson(Map<String, dynamic>.from(rawCv))
          : null,
    );
  }
}

class SubmissionReceipt {
  const SubmissionReceipt({required this.version, required this.state});

  final int version;
  final String state;

  factory SubmissionReceipt.fromJson(Map<String, dynamic> json) {
    return SubmissionReceipt(
      version: _requiredInt(json, 'version'),
      state: _requiredString(json, 'state'),
    );
  }
}

String newIdempotencyKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(24, (_) => random.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

class MissionTerms {
  const MissionTerms({this.revision, this.remuneration, this.expenses});

  /// Révision financière : la candidature et la confirmation doivent porter
  /// sur celle que le technicien a lue.
  final int? revision;
  final String? remuneration;
  final String? expenses;

  factory MissionTerms.fromJson(Map<String, dynamic> json) {
    final rawRevision = json['revision'];
    if (rawRevision != null && rawRevision is! num) {
      throw const FormatException('revision');
    }
    return MissionTerms(
      revision: rawRevision == null ? null : (rawRevision as num).toInt(),
      remuneration: _optionalString(json['remuneration']),
      expenses: _optionalString(json['expenses']),
    );
  }

  static MissionTerms? fromOptionalJson(Object? value) {
    return value is Map
        ? MissionTerms.fromJson(Map<String, dynamic>.from(value))
        : null;
  }
}

class MissionSummary {
  const MissionSummary({
    required this.id,
    required this.title,
    required this.publicSummary,
    required this.publicLabel,
    required this.skills,
    required this.windowStartsAt,
    required this.windowEndsAt,
    required this.distanceMeters,
    required this.terms,
  });

  final String id;
  final String title;
  final String publicSummary;
  final String? publicLabel;
  final List<String> skills;
  final DateTime windowStartsAt;
  final DateTime windowEndsAt;
  final num distanceMeters;
  final MissionTerms terms;

  factory MissionSummary.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    if (rawSkills is! List) {
      throw const FormatException('skills');
    }
    final rawDistance = json['distanceMeters'];
    if (rawDistance is! num) {
      throw const FormatException('distanceMeters');
    }
    final rawTerms = json['financial'];
    return MissionSummary(
      id: _requiredString(json, 'missionId'),
      title: _requiredString(json, 'title'),
      publicSummary: _requiredString(json, 'publicSummary'),
      publicLabel: _optionalString(json['publicLabel']),
      skills: rawSkills
          .map((value) => value.toString())
          .toList(growable: false),
      windowStartsAt: _requiredDate(json, 'windowStart'),
      windowEndsAt: _requiredDate(json, 'windowEnd'),
      distanceMeters: rawDistance,
      terms: rawTerms is Map
          ? MissionTerms.fromJson(Map<String, dynamic>.from(rawTerms))
          : const MissionTerms(),
    );
  }
}

class MissionPage {
  const MissionPage({required this.items, required this.nextCursor});

  final List<MissionSummary> items;
  final String? nextCursor;

  factory MissionPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('items');
    }
    return MissionPage(
      items: rawItems
          .map(
            (value) => MissionSummary.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
          )
          .toList(growable: false),
      nextCursor: _optionalString(json['nextCursor']),
    );
  }
}

/// Projection publique d'une mission vue depuis une candidature ou une
/// affectation : ni adresse, ni contact.
class TechnicianMission {
  const TechnicianMission({
    required this.id,
    required this.title,
    required this.publicSummary,
    required this.publicLabel,
    required this.skills,
    required this.windowStartsAt,
    required this.windowEndsAt,
    required this.published,
  });

  final String id;
  final String title;
  final String publicSummary;
  final String? publicLabel;
  final List<String> skills;
  final DateTime windowStartsAt;
  final DateTime windowEndsAt;
  final bool published;

  factory TechnicianMission.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    if (rawSkills is! List) throw const FormatException('skills');
    return TechnicianMission(
      id: _requiredString(json, 'missionId'),
      title: _requiredString(json, 'title'),
      publicSummary: _optionalString(json['publicSummary']) ?? '',
      publicLabel: _optionalString(json['publicLabel']),
      skills: List<String>.unmodifiable(rawSkills.map((v) => v.toString())),
      windowStartsAt: _requiredDate(json, 'windowStart'),
      windowEndsAt: _requiredDate(json, 'windowEnd'),
      published: json['published'] == true,
    );
  }

  static TechnicianMission? fromOptionalJson(Object? value) {
    return value is Map
        ? TechnicianMission.fromJson(Map<String, dynamic>.from(value))
        : null;
  }
}

enum ApplicationState { submitted, withdrawn, selected, notSelected }

enum AssignmentState { reserved, confirmed, declined, expired, released }

ApplicationState _applicationState(String value) {
  return switch (value) {
    'SUBMITTED' => ApplicationState.submitted,
    'WITHDRAWN' => ApplicationState.withdrawn,
    'SELECTED' => ApplicationState.selected,
    'NOT_SELECTED' => ApplicationState.notSelected,
    _ => throw FormatException('application state $value'),
  };
}

AssignmentState _assignmentState(String value) {
  return switch (value) {
    'RESERVED' => AssignmentState.reserved,
    'CONFIRMED' => AssignmentState.confirmed,
    'DECLINED' => AssignmentState.declined,
    'EXPIRED' => AssignmentState.expired,
    'RELEASED' => AssignmentState.released,
    _ => throw FormatException('assignment state $value'),
  };
}

class OwnApplication {
  const OwnApplication({
    required this.id,
    required this.state,
    required this.seenFinancialRevision,
    required this.createdAt,
    required this.updatedAt,
    required this.mission,
    this.currentTerms,
  });

  final String id;
  final ApplicationState state;
  final int seenFinancialRevision;
  final DateTime createdAt;
  final DateTime updatedAt;
  final TechnicianMission? mission;
  final MissionTerms? currentTerms;

  factory OwnApplication.fromJson(Map<String, dynamic> json) {
    return OwnApplication(
      id: _requiredString(json, 'applicationId'),
      state: _applicationState(_requiredString(json, 'state')),
      seenFinancialRevision: _requiredInt(json, 'seenFinancialRevision'),
      createdAt: _requiredDate(json, 'createdAt'),
      updatedAt: _requiredDate(json, 'updatedAt'),
      mission: TechnicianMission.fromOptionalJson(json['mission']),
      currentTerms: MissionTerms.fromOptionalJson(json['currentTerms']),
    );
  }
}

class OwnAssignment {
  const OwnAssignment({
    required this.id,
    required this.state,
    required this.reservedAt,
    required this.expiresAt,
    required this.mission,
    this.decidedAt,
    this.currentTerms,
    this.acceptedTerms,
  });

  final String id;
  final AssignmentState state;
  final DateTime reservedAt;
  final DateTime expiresAt;
  final DateTime? decidedAt;
  final TechnicianMission? mission;

  /// Conditions courantes, présentes seulement pendant la réservation.
  final MissionTerms? currentTerms;

  /// Instantané figé au moment de la confirmation.
  final MissionTerms? acceptedTerms;

  /// Réservation encore confirmable à l'instant [now] : l'échéance n'est pas
  /// atteinte, même si le job d'expiration ne l'a pas encore traitée.
  bool awaitingDecision(DateTime now) {
    return state == AssignmentState.reserved && now.isBefore(expiresAt);
  }

  factory OwnAssignment.fromJson(Map<String, dynamic> json) {
    final rawDecided = _optionalString(json['decidedAt']);
    return OwnAssignment(
      id: _requiredString(json, 'assignmentId'),
      state: _assignmentState(_requiredString(json, 'state')),
      reservedAt: _requiredDate(json, 'reservedAt'),
      expiresAt: _requiredDate(json, 'expiresAt'),
      decidedAt: rawDecided == null ? null : DateTime.parse(rawDecided),
      mission: TechnicianMission.fromOptionalJson(json['mission']),
      currentTerms: MissionTerms.fromOptionalJson(json['currentTerms']),
      acceptedTerms: MissionTerms.fromOptionalJson(json['acceptedTerms']),
    );
  }
}

/// Accusé d'une commande technicien : version de la candidature ou de
/// l'affectation.
class CommandReceipt {
  const CommandReceipt({
    required this.resourceId,
    required this.version,
    required this.state,
  });

  final String resourceId;
  final int version;
  final String state;

  factory CommandReceipt.fromJson(Map<String, dynamic> json) {
    return CommandReceipt(
      resourceId: _requiredString(json, 'resourceId'),
      version: _requiredInt(json, 'version'),
      state: _requiredString(json, 'state'),
    );
  }
}

/// Candidatures et affectations du technicien, triées par le serveur de la
/// plus récente à la plus ancienne.
class TechnicianActivity {
  const TechnicianActivity({
    this.applications = const [],
    this.assignments = const [],
  });

  final List<OwnApplication> applications;
  final List<OwnAssignment> assignments;

  /// Dernière candidature connue pour la mission (une seule logique par
  /// couple mission/technicien).
  OwnApplication? applicationFor(String missionId) {
    for (final application in applications) {
      if (application.mission?.id == missionId) return application;
    }
    return null;
  }

  List<OwnAssignment> awaitingDecision(DateTime now) {
    final items = [
      for (final assignment in assignments)
        if (assignment.awaitingDecision(now)) assignment,
    ];
    items.sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    return items;
  }

  /// Réservations échues que le job d'expiration n'a pas encore closes.
  List<OwnAssignment> lapsed(DateTime now) {
    return [
      for (final assignment in assignments)
        if (assignment.state == AssignmentState.reserved &&
            !assignment.awaitingDecision(now))
          assignment,
    ];
  }

  List<OwnAssignment> get confirmed {
    final items = [
      for (final assignment in assignments)
        if (assignment.state == AssignmentState.confirmed) assignment,
    ];
    items.sort(
      (a, b) => _windowStart(a.mission).compareTo(_windowStart(b.mission)),
    );
    return items;
  }

  List<OwnApplication> get pendingApplications {
    return [
      for (final application in applications)
        if (application.state == ApplicationState.submitted) application,
    ];
  }

  List<OwnAssignment> get closedAssignments {
    return [
      for (final assignment in assignments)
        if (assignment.state == AssignmentState.declined ||
            assignment.state == AssignmentState.expired ||
            assignment.state == AssignmentState.released)
          assignment,
    ];
  }

  /// Candidatures closes. Une candidature retenue est suivie par son
  /// affectation et n'apparaît pas ici.
  List<OwnApplication> get closedApplications {
    return [
      for (final application in applications)
        if (application.state == ApplicationState.withdrawn ||
            application.state == ApplicationState.notSelected)
          application,
    ];
  }

  bool get isEmpty => applications.isEmpty && assignments.isEmpty;

  static DateTime _windowStart(TechnicianMission? mission) {
    return mission?.windowStartsAt ?? DateTime.utc(9999);
  }
}

List<T> parseItems<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) parse,
) {
  final rawItems = json['items'];
  if (rawItems is! List) throw const FormatException('items');
  return rawItems
      .map((value) => parse(Map<String, dynamic>.from(value as Map)))
      .toList(growable: false);
}

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.retryAfterSeconds,
    this.isNetwork = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final int? retryAfterSeconds;
  final bool isNetwork;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'Votre session a expiré. Reconnectez-vous.';
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = _optionalString(json[key]);
  if (value == null) throw FormatException(key);
  return value;
}

String? _optionalString(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  return null;
}

DateTime _requiredDate(Map<String, dynamic> json, String key) {
  final value = _requiredString(json, key);
  return DateTime.parse(value);
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num) throw FormatException(key);
  return value.toInt();
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException(key);
  return value;
}
