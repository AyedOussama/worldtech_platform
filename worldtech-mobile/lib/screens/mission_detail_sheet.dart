import 'package:material_ui/material_ui.dart';

import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../utils/assignment_format.dart';
import '../utils/display_format.dart';
import '../widgets/mission_parts.dart';
import '../widgets/primary_button.dart';

/// Résultat renvoyé à l'écran des missions quand la fiche se ferme.
class MissionSheetOutcome {
  const MissionSheetOutcome({this.message, this.sessionExpired = false});

  final String? message;
  final bool sessionExpired;
}

Future<MissionSheetOutcome?> showMissionDetailSheet(
  BuildContext context, {
  required MissionSummary mission,
  OwnApplication? application,
}) {
  return showModalBottomSheet<MissionSheetOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) =>
        MissionDetailSheet(mission: mission, application: application),
  );
}

class MissionDetailSheet extends StatefulWidget {
  const MissionDetailSheet({
    super.key,
    required this.mission,
    required this.application,
    this.now,
  });

  final MissionSummary mission;
  final OwnApplication? application;

  /// Horloge injectable pour les tests.
  final DateTime Function()? now;

  @override
  State<MissionDetailSheet> createState() => _MissionDetailSheetState();
}

class _MissionDetailSheetState extends State<MissionDetailSheet> {
  bool _busy = false;
  String? _error;

  MissionSummary get _mission => widget.mission;
  DateTime get _now => (widget.now ?? DateTime.now)();

  Future<void> _apply() async {
    final revision = _mission.terms.revision;
    if (revision == null) return;
    await _run(
      () => SessionScope.read(context).applyToMission(_mission.id, revision),
      success: 'Candidature envoyée. Suivez-la dans « Mes missions ».',
    );
  }

  Future<void> _withdraw() async {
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
      () => SessionScope.read(context).withdrawApplication(_mission.id),
      success: 'Candidature retirée.',
    );
  }

  Future<void> _run(
    Future<Object?> Function() command, {
    required String success,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await command();
      if (!mounted) return;
      Navigator.of(context).pop(MissionSheetOutcome(message: success));
    } on SessionExpiredException {
      if (!mounted) return;
      Navigator.of(context)
          .pop(const MissionSheetOutcome(sessionExpired: true));
    } catch (error) {
      if (!mounted) return;
      final message = commandFailureMessage(error);
      if (shouldReloadAfter(error)) {
        // Les conditions ou l'état affichés sont périmés : l'écran recharge.
        Navigator.of(context).pop(MissionSheetOutcome(message: message));
        return;
      }
      setState(() {
        _busy = false;
        _error = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mission = _mission;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            mission.title,
            style: const TextStyle(
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (mission.publicLabel != null) ...[
            InfoRow(
              icon: Icons.location_on_outlined,
              text:
                  '${mission.publicLabel!} · à '
                  '${formatDistance(mission.distanceMeters)}',
            ),
            const SizedBox(height: 6),
          ],
          InfoRow(
            icon: Icons.event_outlined,
            text: formatWindow(mission.windowStartsAt, mission.windowEndsAt),
            emphasized: true,
          ),
          if (mission.publicSummary.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              mission.publicSummary,
              style: const TextStyle(
                fontSize: 13,
                height: 1.55,
                color: AppColors.muted,
              ),
            ),
          ],
          if (mission.skills.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final skill in mission.skills) StatePill(label: skill),
              ],
            ),
          ],
          const SizedBox(height: 18),
          TermsPanel(terms: mission.terms, title: 'Conditions proposées'),
          const SizedBox(height: 10),
          const NoticeBox(
            icon: Icons.lock_person_outlined,
            text:
                'Seule une zone approximative est affichée : l’adresse exacte '
                'et les contacts du site ne sont pas communiqués à ce stade.',
          ),
          const SizedBox(height: 18),
          ..._actions(),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: NoticeBox(
                text: _error!,
                icon: Icons.error_outline_rounded,
                warning: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _actions() {
    final application = widget.application;
    final state = application?.state;
    if (state == ApplicationState.selected) {
      return const [
        NoticeBox(
          icon: Icons.verified_outlined,
          text:
              'Vous avez été retenu pour cette mission. Confirmez-la depuis '
              '« Mes missions » avant l’échéance.',
        ),
      ];
    }
    if (state == ApplicationState.submitted) {
      return [
        NoticeBox(
          icon: Icons.mark_email_read_outlined,
          text:
              'Candidature envoyée ${formatDateTime(application!.updatedAt)}. '
              'WorldTech vous réservera la mission si vous êtes retenu ; vous '
              'aurez alors un délai pour la confirmer.',
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: _busy ? 'Retrait…' : 'Retirer ma candidature',
          height: 50,
          onPressed: _busy ? null : _withdraw,
        ),
      ];
    }
    if (!_mission.windowStartsAt.isAfter(_now)) {
      return const [
        NoticeBox(
          warning: true,
          text:
              'Le créneau d’intervention a commencé : il n’est plus '
              'possible de candidater.',
        ),
      ];
    }
    if (_mission.terms.revision == null) {
      return const [
        NoticeBox(
          warning: true,
          text:
              'Les conditions de cette mission sont incomplètes. '
              'Actualisez la liste avant de candidater.',
        ),
      ];
    }
    return [
      Text(
        state == null
            ? 'Votre candidature porte sur les conditions ci-dessus. Si '
                  'elles changent avant l’envoi, vous devrez les relire. Vous '
                  'pourrez la retirer tant que vous n’êtes pas retenu.'
            : 'Vous pouvez candidater de nouveau, aux conditions ci-dessus. '
                  'Vous pourrez retirer votre candidature tant que vous '
                  'n’êtes pas retenu.',
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: AppColors.muted,
        ),
      ),
      const SizedBox(height: 12),
      PrimaryButton(
        label: _busy ? 'Envoi…' : 'Candidater à ces conditions',
        icon: Icons.send_rounded,
        height: 52,
        onPressed: _busy ? null : _apply,
      ),
    ];
  }
}
