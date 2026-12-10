import 'package:worldtech/data/mobile_api.dart';
import 'package:worldtech/data/mobile_models.dart';
import 'package:worldtech/data/session_store.dart';

TokenBundle testTokens({
  DateTime? accessExpiresAt,
  String accessToken = 'access-token',
  String refreshToken = 'refresh-token',
}) {
  final now = DateTime.now().toUtc();
  return TokenBundle(
    accessToken: accessToken,
    refreshToken: refreshToken,
    accessExpiresAt: accessExpiresAt ?? now.add(const Duration(minutes: 5)),
    refreshExpiresAt: now.add(const Duration(days: 7)),
    familyExpiresAt: now.add(const Duration(days: 30)),
  );
}

AccountView activeTechnician() {
  return const AccountView(
    userId: '8bbb9301-a0b6-4b99-b0fd-7eb5804fa4c3',
    status: 'ACTIVE',
    roles: ['TECHNICIAN'],
    emailVerified: true,
  );
}

AccountView pendingTechnician() {
  return const AccountView(
    userId: 'pending-technician',
    status: 'PENDING',
    roles: ['TECHNICIAN'],
    emailVerified: true,
  );
}

TechnicianCvMetadata sampleTechnicianCv({
  String fileName = 'cv.pdf',
  int sizeBytes = 2048,
}) {
  return TechnicianCvMetadata(
    fileName: fileName,
    sizeBytes: sizeBytes,
    sha256: 'a' * 64,
    uploadedAt: DateTime.utc(2026, 1, 1, 10),
  );
}

TechnicianDossier sampleTechnicianDossier({
  String state = 'DRAFT',
  int version = 3,
  TechnicianProfile? profile,
  TechnicianCvMetadata? cv,
  bool withCv = true,
}) {
  final value = profile ?? sampleTechnicianProfile();
  final metadata = withCv ? (cv ?? sampleTechnicianCv()) : null;
  return TechnicianDossier(
    dossierId: 'dossier-technicien-1',
    state: state,
    version: version,
    profile: value,
    documentsStatus: metadata == null ? 'MISSING' : 'PROVIDED',
    cv: metadata,
  );
}

TechnicianProfile sampleTechnicianProfile({
  String? firstName = 'Alex',
  String? lastName = 'Exemple',
  String? phone = '+33 6 12 34 56 78',
  String? baseCity = 'Paris',
  int? radiusKm = 50,
  List<String> declaredSkills = const ['Réseau', 'Support'],
}) {
  return TechnicianProfile(
    firstName: firstName,
    lastName: lastName,
    phone: phone,
    baseCity: baseCity,
    radiusKm: radiusKm,
    declaredSkills: declaredSkills,
  );
}

MissionPage sampleMissionPage({
  String id = '5e2f07b9-6fea-430b-b57c-b63fc74c8b19',
  String? nextCursor,
}) {
  final now = DateTime.now().toUtc();
  return MissionPage(
    items: [
      MissionSummary(
        id: id,
        title: 'Maintenance réseau démo',
        publicSummary: 'Intervention préventive sur le réseau du site.',
        publicLabel: 'Paris 15e',
        skills: const ['Réseau', 'Support'],
        windowStartsAt: now.add(const Duration(days: 1)),
        windowEndsAt: now.add(const Duration(days: 1, hours: 3)),
        distanceMeters: 2450,
        terms: const MissionTerms(
          revision: 1,
          remuneration: '230.00',
          expenses: '25.50',
        ),
      ),
    ],
    nextCursor: nextCursor,
  );
}

TechnicianMission sampleTechnicianMission({
  String id = '5e2f07b9-6fea-430b-b57c-b63fc74c8b19',
  String title = 'Maintenance réseau démo',
}) {
  final now = DateTime.now().toUtc();
  return TechnicianMission(
    id: id,
    title: title,
    publicSummary: 'Intervention préventive sur le réseau du site.',
    publicLabel: 'Paris 15e',
    skills: const ['Réseau'],
    windowStartsAt: now.add(const Duration(days: 1)),
    windowEndsAt: now.add(const Duration(days: 1, hours: 3)),
    published: false,
  );
}

OwnAssignment sampleReservation({
  String id = 'a1f2c3d4-0000-4000-8000-000000000001',
  DateTime? expiresAt,
  int revision = 2,
  String remuneration = '260.00',
}) {
  final now = DateTime.now().toUtc();
  return OwnAssignment(
    id: id,
    state: AssignmentState.reserved,
    reservedAt: now.subtract(const Duration(hours: 1)),
    expiresAt: expiresAt ?? now.add(const Duration(hours: 23)),
    mission: sampleTechnicianMission(),
    currentTerms: MissionTerms(
      revision: revision,
      remuneration: remuneration,
      expenses: '25.50',
    ),
  );
}

class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.tokens]);

  TokenBundle? tokens;
  int reads = 0;
  int writes = 0;
  int clears = 0;
  bool throwOnRead = false;

  @override
  Future<TokenBundle?> read() async {
    reads++;
    if (throwOnRead) throw StateError('read failed');
    return tokens;
  }

  @override
  Future<void> write(TokenBundle value) async {
    writes++;
    tokens = value;
  }

  @override
  Future<void> clear() async {
    clears++;
    tokens = null;
  }
}

class FakeGateway implements MobileGateway {
  FakeGateway({TokenBundle? tokens, AccountView? account, MissionPage? page})
    : tokens = tokens ?? testTokens(),
      account = account ?? activeTechnician(),
      page = page ?? sampleMissionPage();

  TokenBundle tokens;
  TokenBundle? refreshedTokens;
  AccountView account;
  MissionPage page;
  TechnicianDossier dossier = sampleTechnicianDossier();

  Object? loginError;
  Object? registerError;
  Object? refreshError;
  Object? meError;
  Object? nearbyError;
  Object? logoutError;
  Object? startDossierError;
  Object? dossierError;
  Object? saveProfileError;
  Object? uploadCvError;
  Object? submitProfileError;

  int loginCalls = 0;
  int registerCalls = 0;
  int refreshCalls = 0;
  int meCalls = 0;
  int nearbyCalls = 0;
  int logoutCalls = 0;
  int startDossierCalls = 0;
  int dossierCalls = 0;
  int saveProfileCalls = 0;
  int uploadCvCalls = 0;
  int submitProfileCalls = 0;
  int nearbyFailuresRemaining = 0;

  TechnicianProfile? lastSavedProfile;
  int? lastProfileVersion;
  String? lastCvName;
  List<int>? lastCvBytes;
  int? lastCvVersion;
  int? lastSubmitVersion;
  String? lastIdempotencyKey;

  double? lastLatitude;
  double? lastLongitude;
  int? lastRadiusKm;
  int? lastSize;
  String? lastCursor;
  List<String>? lastSkills;

  Duration refreshDelay = Duration.zero;

  @override
  Future<void> registerTechnician({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    if (registerError != null) throw registerError!;
  }

  @override
  Future<TokenBundle> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (loginError != null) throw loginError!;
    return tokens;
  }

  @override
  Future<TokenBundle> refresh(String refreshToken) async {
    refreshCalls++;
    if (refreshDelay > Duration.zero) await Future<void>.delayed(refreshDelay);
    if (refreshError != null) throw refreshError!;
    final next = refreshedTokens ?? tokens;
    tokens = next;
    return next;
  }

  @override
  Future<void> logout(String refreshToken) async {
    logoutCalls++;
    if (logoutError != null) throw logoutError!;
  }

  @override
  Future<AccountView> me(String accessToken) async {
    meCalls++;
    if (meError != null) throw meError!;
    return account;
  }

  @override
  Future<TechnicianDossier> startTechnicianDossier(String accessToken) async {
    startDossierCalls++;
    if (startDossierError != null) throw startDossierError!;
    dossier = sampleTechnicianDossier(version: 1);
    return dossier;
  }

  @override
  Future<TechnicianDossier> technicianDossier(String accessToken) async {
    dossierCalls++;
    if (dossierError != null) throw dossierError!;
    return dossier;
  }

  @override
  Future<TechnicianDossier> saveTechnicianProfile({
    required String accessToken,
    required TechnicianProfile profile,
    required int expectedVersion,
  }) async {
    saveProfileCalls++;
    lastSavedProfile = profile;
    lastProfileVersion = expectedVersion;
    if (saveProfileError != null) throw saveProfileError!;
    dossier = TechnicianDossier(
      dossierId: dossier.dossierId,
      state: 'DRAFT',
      version: expectedVersion + 1,
      profile: profile,
      documentsStatus: dossier.cv == null ? 'MISSING' : 'PROVIDED',
      cv: dossier.cv,
    );
    return dossier;
  }

  @override
  Future<TechnicianDossier> uploadTechnicianCv({
    required String accessToken,
    required String fileName,
    required List<int> bytes,
    required int expectedVersion,
  }) async {
    uploadCvCalls++;
    lastCvName = fileName;
    lastCvBytes = bytes;
    lastCvVersion = expectedVersion;
    if (uploadCvError != null) throw uploadCvError!;
    final metadata = TechnicianCvMetadata(
      fileName: fileName,
      sizeBytes: bytes.length,
      sha256: 'b' * 64,
      uploadedAt: DateTime.utc(2026, 1, 2, 10),
    );
    dossier = TechnicianDossier(
      dossierId: dossier.dossierId,
      state: 'DRAFT',
      version: expectedVersion + 1,
      profile: dossier.profile,
      documentsStatus: 'PROVIDED',
      cv: metadata,
    );
    return dossier;
  }

  @override
  Future<SubmissionReceipt> submitTechnicianProfile({
    required String accessToken,
    required int expectedVersion,
    required String idempotencyKey,
  }) async {
    submitProfileCalls++;
    lastSubmitVersion = expectedVersion;
    lastIdempotencyKey = idempotencyKey;
    if (submitProfileError != null) throw submitProfileError!;
    dossier = TechnicianDossier(
      dossierId: dossier.dossierId,
      state: 'SUBMITTED',
      version: expectedVersion + 1,
      profile: dossier.profile,
      documentsStatus: dossier.documentsStatus,
      cv: dossier.cv,
    );
    return SubmissionReceipt(version: dossier.version, state: dossier.state);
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
    nearbyCalls++;
    lastLatitude = latitude;
    lastLongitude = longitude;
    lastRadiusKm = radiusKm;
    lastSize = size;
    lastCursor = cursor;
    lastSkills = skills;
    if (nearbyFailuresRemaining > 0) {
      nearbyFailuresRemaining--;
      throw nearbyError!;
    }
    return page;
  }

  // Lot 08 : candidatures et affectations, en mémoire.
  List<OwnApplication> applications = [];
  List<OwnAssignment> assignments = [];
  Object? applyError;
  Object? withdrawError;
  Object? confirmError;
  Object? declineError;
  Object? activityError;
  int applyCalls = 0;
  int withdrawCalls = 0;
  int confirmCalls = 0;
  int declineCalls = 0;
  int activityCalls = 0;
  int? lastApplyRevision;
  int? lastConfirmRevision;
  final List<String> commandKeys = [];

  @override
  Future<CommandReceipt> applyToMission({
    required String accessToken,
    required String missionId,
    required int financialRevision,
    required String idempotencyKey,
  }) async {
    applyCalls++;
    lastApplyRevision = financialRevision;
    commandKeys.add(idempotencyKey);
    if (applyError != null) throw applyError!;
    final summary = page.items.firstWhere((m) => m.id == missionId);
    final now = DateTime.now().toUtc();
    final application = OwnApplication(
      id: 'application-$missionId',
      state: ApplicationState.submitted,
      seenFinancialRevision: financialRevision,
      createdAt: now,
      updatedAt: now,
      mission: TechnicianMission(
        id: summary.id,
        title: summary.title,
        publicSummary: summary.publicSummary,
        publicLabel: summary.publicLabel,
        skills: summary.skills,
        windowStartsAt: summary.windowStartsAt,
        windowEndsAt: summary.windowEndsAt,
        published: true,
      ),
      currentTerms: summary.terms,
    );
    applications = [
      application,
      ...applications.where((a) => a.mission?.id != missionId),
    ];
    return CommandReceipt(
      resourceId: application.id,
      version: 1,
      state: 'SUBMITTED',
    );
  }

  @override
  Future<CommandReceipt> withdrawApplication({
    required String accessToken,
    required String missionId,
    required String idempotencyKey,
  }) async {
    withdrawCalls++;
    commandKeys.add(idempotencyKey);
    if (withdrawError != null) throw withdrawError!;
    applications = [
      for (final a in applications)
        if (a.mission?.id == missionId)
          OwnApplication(
            id: a.id,
            state: ApplicationState.withdrawn,
            seenFinancialRevision: a.seenFinancialRevision,
            createdAt: a.createdAt,
            updatedAt: DateTime.now().toUtc(),
            mission: a.mission,
            currentTerms: a.currentTerms,
          )
        else
          a,
    ];
    return CommandReceipt(
      resourceId: 'application-$missionId',
      version: 2,
      state: 'WITHDRAWN',
    );
  }

  @override
  Future<List<OwnApplication>> myApplications(String accessToken) async {
    activityCalls++;
    if (activityError != null) throw activityError!;
    return applications;
  }

  @override
  Future<List<OwnAssignment>> myAssignments(String accessToken) async {
    if (activityError != null) throw activityError!;
    return assignments;
  }

  @override
  Future<CommandReceipt> confirmAssignment({
    required String accessToken,
    required String assignmentId,
    required int financialRevision,
    required String idempotencyKey,
  }) async {
    confirmCalls++;
    lastConfirmRevision = financialRevision;
    commandKeys.add(idempotencyKey);
    if (confirmError != null) throw confirmError!;
    _decide(assignmentId, AssignmentState.confirmed, keepTerms: true);
    return CommandReceipt(
      resourceId: assignmentId,
      version: 2,
      state: 'CONFIRMED',
    );
  }

  @override
  Future<CommandReceipt> declineAssignment({
    required String accessToken,
    required String assignmentId,
    required String idempotencyKey,
  }) async {
    declineCalls++;
    commandKeys.add(idempotencyKey);
    if (declineError != null) throw declineError!;
    _decide(assignmentId, AssignmentState.declined, keepTerms: false);
    return CommandReceipt(
      resourceId: assignmentId,
      version: 2,
      state: 'DECLINED',
    );
  }

  void _decide(String id, AssignmentState state, {required bool keepTerms}) {
    assignments = [
      for (final a in assignments)
        if (a.id == id)
          OwnAssignment(
            id: a.id,
            state: state,
            reservedAt: a.reservedAt,
            expiresAt: a.expiresAt,
            decidedAt: DateTime.now().toUtc(),
            mission: a.mission,
            acceptedTerms: keepTerms ? a.currentTerms : null,
          )
        else
          a,
    ];
  }
}
