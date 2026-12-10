import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../controllers/session_controller.dart';
import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../utils/assignment_format.dart';
import '../utils/display_format.dart';
import '../widgets/mission_parts.dart';
import '../widgets/primary_button.dart';
import 'login_screen.dart';

/// Suivi du technicien : réservations à confirmer, missions planifiées,
/// candidatures en cours et historique.
class MyMissionsScreen extends StatefulWidget {
  const MyMissionsScreen({super.key, this.now});

  /// Horloge injectable pour les tests.
  final DateTime Function()? now;

  @override
  State<MyMissionsScreen> createState() => _MyMissionsScreenState();
}

class _MyMissionsScreenState extends State<MyMissionsScreen> {
  late SessionController _session;
  bool _started = false;
  bool _loading = true;
  String? _error;
  String? _busyId;
  TechnicianActivity _activity = const TechnicianActivity();
  late DateTime _now = _clock();
  Timer? _ticker;

  DateTime _clock() => (widget.now ?? DateTime.now)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = SessionScope.of(context);
    if (_started) return;
    _started = true;
    // Le compte à rebours reste indicatif : le serveur fait foi à l'échéance.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = _clock());
    });
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_session.status == SessionStatus.checking) {
        await _session.bootstrap();
      }
      final activity = await _session.loadActivity();
      if (!mounted) return;
      setState(() {
        _activity = activity;
        _now = _clock();
        _loading = false;
      });
    } on SessionExpiredException {
      if (mounted) _goToLogin();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger vos missions.';
      });
    }
  }

  void _goToLogin() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(LoginScreen.route, (_) => false);
  }

  Future<void> _confirm(OwnAssignment assignment) async {
    final terms = assignment.currentTerms;
    final revision = terms?.revision;
    final mission = assignment.mission;
    if (terms == null || revision == null) return;
    final accepted = await confirmAction(
      context,
      title: 'Confirmer la mission ?',
      message:
          'Vous vous engagez à intervenir'
          '${mission == null ? '' : ' le ${formatWindow(mission.windowStartsAt, mission.windowEndsAt)}'}'
          ' aux conditions ci-dessous. Elles seront figées : seul WorldTech '
          'pourra ensuite libérer la mission.',
      confirmLabel: 'Je confirme',
      details: TermsPanel(terms: terms),
    );
    if (!accepted || !mounted) return;
    await _run(
      assignment.id,
      () => _session.confirmAssignment(assignment.id, revision),
      success: 'Mission confirmée. Elle apparaît dans vos missions planifiées.',
    );
  }

  Future<void> _decline(OwnAssignment assignment) async {
    final accepted = await confirmAction(
      context,
      title: 'Refuser la mission ?',
      message:
          'La réservation sera annulée et la mission proposée à d’autres '
          'techniciens. Ce refus est définitif.',
      confirmLabel: 'Refuser',
      destructive: true,
    );
    if (!accepted || !mounted) return;
    await _run(
      assignment.id,
      () => _session.declineAssignment(assignment.id),
      success: 'Mission refusée.',
    );
  }

  Future<void> _withdraw(OwnApplication application) async {
    final missionId = application.mission?.id;
    if (missionId == null) return;
    final accepted = await confirmAction(
      context,
      title: 'Retirer votre candidature ?',
      message:
          'WorldTech ne pourra plus vous retenir pour cette mission. Vous '
          'pourrez candidater de nouveau tant qu’elle reste publiée.',
      confirmLabel: 'Retirer',
      destructive: true,
    );
    if (!accepted || !mounted) return;
    await _run(
      application.id,
      () => _session.withdrawApplication(missionId),
      success: 'Candidature retirée.',
    );
  }

  Future<void> _run(
    String id,
    Future<Object?> Function() command, {
    required String success,
  }) async {
    setState(() => _busyId = id);
    String message;
    var reload = true;
    try {
      await command();
      message = success;
    } on SessionExpiredException {
      if (mounted) _goToLogin();
      return;
    } catch (error) {
      message = commandFailureMessage(error);
      // Résultat inconnu : on garde l'écran tel quel pour un nouvel essai.
      reload = shouldReloadAfter(error);
    }
    if (!mounted) return;
    setState(() => _busyId = null);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    if (reload) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF3F8FF),
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Mes missions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.blue,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth > 800
                ? (constraints.maxWidth - 760) / 2
                : 18.0;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 36),
              children: _content(),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (_loading && _activity.isEmpty) {
      return const [
        SurfaceCard(
          child: Column(
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              SizedBox(height: 12),
              Text(
                'Chargement de vos missions…',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ];
    }
    if (_error != null && _activity.isEmpty) {
      return [
        SurfaceCard(
          child: Column(
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ];
    }
    if (_activity.isEmpty) {
      return [
        SurfaceCard(
          child: Column(
            children: [
              const Icon(
                Icons.assignment_outlined,
                size: 36,
                color: AppColors.blue,
              ),
              const SizedBox(height: 12),
              const Text(
                'Aucune candidature pour le moment',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Ouvrez une mission à proximité pour lire ses conditions et '
                'candidater.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.radar_rounded, size: 18),
                label: const Text('Voir les missions'),
              ),
            ],
          ),
        ),
      ];
    }

    final awaiting = _activity.awaitingDecision(_now);
    final lapsed = _activity.lapsed(_now);
    final confirmed = _activity.confirmed;
    final pending = _activity.pendingApplications;
    final closedAssignments = _activity.closedAssignments;
    final closedApplications = _activity.closedApplications;

    return [
      if (_error != null) ...[
        NoticeBox(
          warning: true,
          icon: Icons.cloud_off_rounded,
          text: '$_error Les informations ci-dessous peuvent être anciennes.',
        ),
        const SizedBox(height: 14),
      ],
      if (awaiting.isNotEmpty || lapsed.isNotEmpty) ...[
        _SectionTitle('À confirmer', count: awaiting.length),
        for (final assignment in awaiting) ...[
          _ReservationCard(
            assignment: assignment,
            now: _now,
            busy: _busyId == assignment.id,
            locked: _busyId != null,
            onConfirm: () => _confirm(assignment),
            onDecline: () => _decline(assignment),
          ),
          const SizedBox(height: 14),
        ],
        for (final assignment in lapsed) ...[
          _LapsedCard(assignment: assignment),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 8),
      ],
      if (confirmed.isNotEmpty) ...[
        _SectionTitle('Missions planifiées', count: confirmed.length),
        for (final assignment in confirmed) ...[
          _ConfirmedCard(assignment: assignment),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 8),
      ],
      if (pending.isNotEmpty) ...[
        _SectionTitle('Candidatures en cours', count: pending.length),
        for (final application in pending) ...[
          _ApplicationCard(
            application: application,
            busy: _busyId == application.id,
            locked: _busyId != null,
            onWithdraw: () => _withdraw(application),
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 8),
      ],
      if (closedAssignments.isNotEmpty || closedApplications.isNotEmpty) ...[
        const _SectionTitle('Historique'),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (final assignment in closedAssignments)
                _HistoryRow(
                  title: assignment.mission?.title ?? 'Mission indisponible',
                  label: assignmentStateLabel(assignment.state),
                  date: assignment.decidedAt ?? assignment.expiresAt,
                  tone: assignment.state == AssignmentState.released
                      ? PillTone.danger
                      : PillTone.neutral,
                ),
              for (final application in closedApplications)
                _HistoryRow(
                  title: application.mission?.title ?? 'Mission indisponible',
                  label: applicationStateLabel(application.state),
                  date: application.updatedAt,
                  tone: PillTone.neutral,
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Semantics(
        header: true,
        child: Text(
          count == null ? title : '$title ($count)',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class _MissionHeader extends StatelessWidget {
  const _MissionHeader({required this.mission, required this.pill});

  final TechnicianMission? mission;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    final value = mission;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pill,
        const SizedBox(height: 10),
        Text(
          value?.title ?? 'Mission indisponible',
          style: const TextStyle(
            fontSize: 16,
            height: 1.25,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        if (value != null) ...[
          if (value.publicLabel != null) ...[
            const SizedBox(height: 6),
            InfoRow(icon: Icons.location_on_outlined, text: value.publicLabel!),
          ],
          const SizedBox(height: 6),
          InfoRow(
            icon: Icons.event_outlined,
            text: formatWindow(value.windowStartsAt, value.windowEndsAt),
            emphasized: true,
          ),
        ],
      ],
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.assignment,
    required this.now,
    required this.busy,
    required this.locked,
    required this.onConfirm,
    required this.onDecline,
  });

  final OwnAssignment assignment;
  final DateTime now;
  final bool busy;
  final bool locked;
  final VoidCallback onConfirm;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final terms = assignment.currentTerms;
    final canConfirm = terms?.revision != null && !locked;
    final urgent =
        assignment.expiresAt.difference(now) < const Duration(hours: 2);
    return SurfaceCard(
      borderColor: const Color(0xFFFFD79A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MissionHeader(
            mission: assignment.mission,
            pill: const StatePill(
              label: 'Réservée pour vous',
              tone: PillTone.warning,
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            label:
                'Échéance de confirmation : '
                '${formatDateTime(assignment.expiresAt, now: now)}. '
                '${formatRemaining(assignment.expiresAt, now)}.',
            excludeSemantics: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 20,
                    color: Color(0xFFB45F00),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Confirmez avant le '
                          '${formatDateTime(assignment.expiresAt, now: now)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7A4100),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRemaining(assignment.expiresAt, now),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: urgent
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: const Color(0xFFB45F00),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (terms != null)
            TermsPanel(terms: terms, title: 'Conditions à confirmer')
          else
            const NoticeBox(
              warning: true,
              text: 'Conditions indisponibles. Actualisez avant de confirmer.',
            ),
          const SizedBox(height: 12),
          const Text(
            'WorldTech vous a retenu. Sans réponse avant l’échéance, la '
            'réservation expire et la mission est de nouveau proposée. Si '
            'les conditions changent entre-temps, vous devrez relire les '
            'nouvelles avant de confirmer.',
            style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: busy ? 'Envoi…' : 'Confirmer la mission',
            icon: Icons.check_circle_outline_rounded,
            height: 50,
            onPressed: canConfirm ? onConfirm : null,
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Refuser',
            height: 48,
            onPressed: locked ? null : onDecline,
          ),
        ],
      ),
    );
  }
}

class _LapsedCard extends StatelessWidget {
  const _LapsedCard({required this.assignment});

  final OwnAssignment assignment;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MissionHeader(
            mission: assignment.mission,
            pill: const StatePill(
              label: 'Délai dépassé',
              tone: PillTone.neutral,
            ),
          ),
          const SizedBox(height: 12),
          NoticeBox(
            text:
                'L’échéance du ${formatDateTime(assignment.expiresAt)} est '
                'passée : cette réservation ne peut plus être confirmée.',
          ),
        ],
      ),
    );
  }
}

class _ConfirmedCard extends StatelessWidget {
  const _ConfirmedCard({required this.assignment});

  final OwnAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final accepted = assignment.acceptedTerms;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MissionHeader(
            mission: assignment.mission,
            pill: const StatePill(label: 'Confirmée', tone: PillTone.success),
          ),
          if (assignment.decidedAt != null) ...[
            const SizedBox(height: 6),
            InfoRow(
              icon: Icons.check_rounded,
              text: 'Confirmée le ${formatDateTime(assignment.decidedAt!)}',
            ),
          ],
          if (accepted != null) ...[
            const SizedBox(height: 12),
            TermsPanel(
              terms: accepted,
              title: 'Conditions acceptées',
              locked: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    required this.application,
    required this.busy,
    required this.locked,
    required this.onWithdraw,
  });

  final OwnApplication application;
  final bool busy;
  final bool locked;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final terms = application.currentTerms;
    final changed =
        terms?.revision != null &&
        terms!.revision != application.seenFinancialRevision;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MissionHeader(
            mission: application.mission,
            pill: const StatePill(label: 'Candidature envoyée'),
          ),
          const SizedBox(height: 6),
          InfoRow(
            icon: Icons.send_outlined,
            text: 'Envoyée le ${formatDateTime(application.updatedAt)}',
          ),
          if (terms != null) ...[
            const SizedBox(height: 12),
            TermsPanel(terms: terms, title: 'Conditions actuelles'),
          ],
          if (changed) ...[
            const SizedBox(height: 10),
            NoticeBox(
              warning: true,
              text:
                  'Les conditions ont changé depuis votre candidature '
                  '(révision ${application.seenFinancialRevision}). Si vous '
                  'êtes retenu, vous confirmerez les conditions en vigueur.',
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: locked || application.mission == null
                  ? null
                  : onWithdraw,
              icon: busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.undo_rounded, size: 17),
              label: Text(busy ? 'Retrait…' : 'Retirer ma candidature'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC6303A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.title,
    required this.label,
    required this.date,
    required this.tone,
  });

  final String title;
  final String label;
  final DateTime date;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    // Wrap : sur un téléphone étroit, l'état passe sous la date.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatePill(label: label, tone: tone),
              Text(
                formatDateTime(date),
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
