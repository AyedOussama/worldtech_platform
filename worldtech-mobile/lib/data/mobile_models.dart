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
  const MissionTerms({this.remuneration, this.expenses});

  final String? remuneration;
  final String? expenses;

  factory MissionTerms.fromJson(Map<String, dynamic> json) {
    return MissionTerms(
      remuneration: _optionalString(json['remuneration']),
      expenses: _optionalString(json['expenses']),
    );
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
