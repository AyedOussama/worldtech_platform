import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/session_controller.dart';
import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../utils/display_format.dart';
import '../widgets/app_text_field.dart';
import '../widgets/primary_button.dart';
import 'login_screen.dart';
import 'missions_screen.dart';

class TechnicianProfileScreen extends StatefulWidget {
  const TechnicianProfileScreen({super.key});

  static const String route = '/profile';

  @override
  State<TechnicianProfileScreen> createState() =>
      _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState extends State<TechnicianProfileScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  final _skillsController = TextEditingController();

  static const int _maxCvBytes = 5 * 1024 * 1024;

  late final Listenable _formFields;
  late SessionController _session;
  bool _started = false;
  bool _loading = true;
  bool _saving = false;
  bool _submitting = false;
  bool _pickingCv = false;
  // Notifier dédié : le glissement du curseur ne reconstruit que le curseur
  // et le résumé, pas tout l'écran à chaque image.
  final _radius = ValueNotifier<double>(50);
  TechnicianDossier? _dossier;
  List<int>? _pendingCvBytes;
  String? _pendingCvName;
  String? _errorMessage;
  String? _noticeMessage;

  bool get _busy => _saving || _submitting || _pickingCv;

  bool get _editable {
    final state = _dossier?.state;
    return state == 'DRAFT' || state == 'NEEDS_INFORMATION';
  }

  @override
  void initState() {
    super.initState();
    _formFields = Listenable.merge([
      _firstNameController,
      _lastNameController,
      _phoneController,
      _cityController,
      _skillsController,
      _radius,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = SessionScope.of(context);
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _skillsController.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_session.status == SessionStatus.checking) {
      await _session.bootstrap();
    }
    if (!mounted) return;
    if (!_session.hasSession) {
      _goToLogin();
      return;
    }
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      TechnicianDossier dossier;
      try {
        dossier = await _session.loadTechnicianDossier();
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
        dossier = await _session.startTechnicianDossier();
      }
      if (!mounted) return;
      _applyDossier(dossier);
      setState(() => _loading = false);
    } on SessionExpiredException {
      if (mounted) _goToLogin();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Impossible de charger votre dossier technicien.';
      });
    }
  }

  void _applyDossier(TechnicianDossier dossier) {
    _dossier = dossier;
    final profile = dossier.profile;
    _firstNameController.text = profile.firstName ?? '';
    _lastNameController.text = profile.lastName ?? '';
    _phoneController.text = profile.phone ?? '';
    _cityController.text = profile.baseCity ?? '';
    _skillsController.text = profile.declaredSkills.join(', ');
    _radius.value = (profile.radiusKm ?? 50).clamp(10, 200).toDouble();
  }

  Future<void> _persist({required bool submit}) async {
    final current = _dossier;
    if (current == null || _busy) return;
    FocusScope.of(context).unfocus();
    final validation = _validateProfile(forSubmit: submit);
    if (validation != null) {
      setState(() {
        _errorMessage = validation;
        _noticeMessage = null;
      });
      return;
    }

    setState(() {
      _saving = !submit;
      _submitting = submit;
      _errorMessage = null;
      _noticeMessage = null;
    });

    try {
      var saved = await _session.saveTechnicianProfile(
        _profileFromForm(),
        current.version,
      );
      final pendingBytes = _pendingCvBytes;
      final pendingName = _pendingCvName;
      if (pendingBytes != null && pendingName != null) {
        saved = await _session.uploadTechnicianCv(
          fileName: pendingName,
          bytes: pendingBytes,
          expectedVersion: saved.version,
        );
        _pendingCvBytes = null;
        _pendingCvName = null;
      }
      if (!mounted) return;
      _applyDossier(saved);
      if (submit) {
        final receipt = await _session.submitTechnicianProfile(saved.version);
        await _session.refreshAccount();
        if (!mounted) return;
        setState(() {
          _dossier = TechnicianDossier(
            dossierId: saved.dossierId,
            state: receipt.state,
            version: receipt.version,
            profile: saved.profile,
            documentsStatus: saved.documentsStatus,
            cv: saved.cv,
          );
          _noticeMessage =
              'Votre dossier est soumis. Un administrateur va le vérifier.';
        });
      } else {
        setState(() {
          _dossier = saved;
          _noticeMessage = 'Brouillon enregistré.';
        });
      }
    } on SessionExpiredException {
      if (mounted) _goToLogin();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'L’enregistrement a échoué. Réessayez.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _submitting = false;
        });
      }
    }
  }

  TechnicianProfile _profileFromForm() {
    final skills = _skillsController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    String? optional(TextEditingController controller) {
      final value = controller.text.trim();
      return value.isEmpty ? null : value;
    }

    return TechnicianProfile(
      firstName: optional(_firstNameController),
      lastName: optional(_lastNameController),
      phone: optional(_phoneController),
      baseCity: optional(_cityController),
      radiusKm: _radius.value.round(),
      declaredSkills: skills,
    );
  }

  String? _validateProfile({required bool forSubmit}) {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final phone = _phoneController.text.trim();
    final city = _cityController.text.trim();
    final skills = _skillsController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);

    if (firstName.length > 100 ||
        lastName.length > 100 ||
        phone.length > 40 ||
        city.length > 200) {
      return 'Un des champs dépasse la longueur autorisée.';
    }
    if (skills.length > 20) {
      return 'Déclarez au maximum 20 compétences.';
    }
    if (skills.any((skill) => skill.length > 80)) {
      return 'Chaque compétence est limitée à 80 caractères.';
    }
    if (!forSubmit) return null;

    final hasCv = _pendingCvBytes != null || _dossier?.cv != null;
    if (firstName.isEmpty ||
        lastName.isEmpty ||
        phone.isEmpty ||
        city.isEmpty ||
        !hasCv ||
        skills.isEmpty) {
      return 'Complétez tous les champs et téléversez un CV PDF avant de soumettre.';
    }
    return null;
  }

  Future<void> _pickCv() async {
    if (!_editable || _busy) return;
    setState(() {
      _pickingCv = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      const group = XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
      );
      final file = await openFile(acceptedTypeGroups: [group]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxCvBytes) {
        setState(() => _errorMessage = 'Le CV dépasse la limite de 5 Mo.');
        return;
      }
      if (!_looksLikePdf(bytes)) {
        setState(
          () => _errorMessage = 'Le fichier choisi n’est pas un PDF valide.',
        );
        return;
      }
      setState(() {
        _pendingCvBytes = bytes;
        _pendingCvName = file.name.isEmpty ? 'cv.pdf' : file.name;
        _noticeMessage =
            'CV prêt. Il sera téléversé à l’enregistrement du dossier.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de lire le fichier choisi. Réessayez.';
      });
    } finally {
      if (mounted) setState(() => _pickingCv = false);
    }
  }

  bool _looksLikePdf(List<int> bytes) {
    if (bytes.length < 5) return false;
    const prefix = [0x25, 0x50, 0x44, 0x46, 0x2D];
    for (var index = 0; index < prefix.length; index++) {
      if (bytes[index] != prefix[index]) return false;
    }
    const marker = [0x25, 0x25, 0x45, 0x4F, 0x46];
    final from = bytes.length - 2048 < 0 ? 0 : bytes.length - 2048;
    for (var index = from; index <= bytes.length - marker.length; index++) {
      var matches = true;
      for (var offset = 0; offset < marker.length; offset++) {
        if (bytes[index + offset] != marker[offset]) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }

  Future<void> _refreshStatus() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      await _session.refreshAccount();
      await _load();
    } on SessionExpiredException {
      if (mounted) _goToLogin();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = error.message;
      });
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Se déconnecter ?'),
        content: const Text(
          'Vous devrez vous reconnecter pour accéder à vos missions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _session.logout();
    if (!mounted) return;
    _goToLogin();
  }

  void _goToLogin() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(LoginScreen.route, (_) => false);
  }

  void _goBack() {
    Navigator.of(context).pushReplacementNamed(MissionsScreen.route);
  }

  String _fullName() {
    return [
      _firstNameController.text.trim(),
      _lastNameController.text.trim(),
    ].where((part) => part.isNotEmpty).join(' ');
  }

  String _initials() {
    final first = _firstNameController.text.trim();
    final last = _lastNameController.text.trim();
    final letters = [
      if (first.isNotEmpty) first.substring(0, 1).toUpperCase(),
      if (last.isNotEmpty) last.substring(0, 1).toUpperCase(),
    ];
    return letters.join();
  }

  int _completionPercent(bool hasCv) {
    final checks = [
      _firstNameController.text.trim().isNotEmpty,
      _lastNameController.text.trim().isNotEmpty,
      _phoneController.text.trim().isNotEmpty,
      _cityController.text.trim().isNotEmpty,
      _skillsController.text.trim().isNotEmpty,
      hasCv,
    ];
    return ((checks.where((done) => done).length / checks.length) * 100)
        .round();
  }

  @override
  Widget build(BuildContext context) {
    final dossier = _dossier;
    final hasCv = _pendingCvBytes != null || dossier?.cv != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        titleSpacing: 2,
        title: const Text(
          'Mon profil technicien',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          tooltip: 'Retour aux missions',
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: _busy ? null : _logout,
            icon: const Icon(Icons.logout_rounded, size: 21),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7FBFF), Color(0xFFEDF5FF)],
          ),
        ),
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.blue),
              )
            : RefreshIndicator(
                onRefresh: _refreshStatus,
                color: AppColors.blue,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListenableBuilder(
                              listenable: _formFields,
                              builder: (context, _) => _AccountHero(
                                fullName: _fullName(),
                                initials: _initials(),
                                state: dossier?.state,
                                active: _session.canDiscover,
                                radiusKm: _radius.value.round(),
                                hasCv: hasCv,
                                completion: _completionPercent(hasCv),
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (_errorMessage != null) ...[
                              _Feedback(message: _errorMessage!, error: true),
                              const SizedBox(height: 14),
                            ],
                            if (_noticeMessage != null) ...[
                              _Feedback(message: _noticeMessage!, error: false),
                              const SizedBox(height: 14),
                            ],
                            if (dossier != null) ...[
                              _ProfileForm(
                                editable: _editable && !_busy,
                                radius: _radius,
                                firstNameController: _firstNameController,
                                lastNameController: _lastNameController,
                                phoneController: _phoneController,
                                cityController: _cityController,
                                skillsController: _skillsController,
                                cv: dossier.cv,
                                pendingCvName: _pendingCvName,
                                pendingCvSize: _pendingCvBytes?.length,
                                pickingCv: _pickingCv,
                                onPickCv: _pickCv,
                                onRadiusChanged: (value) =>
                                    _radius.value = value,
                              ),
                              const SizedBox(height: 14),
                              _ActionsCard(
                                editable: _editable,
                                busy: _busy,
                                saving: _saving,
                                submitting: _submitting,
                                canDiscover: _session.canDiscover,
                                onSubmit: () => _persist(submit: true),
                                onSave: () => _persist(submit: false),
                                onPrimary: _session.canDiscover
                                    ? _goBack
                                    : _refreshStatus,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _AccountHero extends StatelessWidget {
  const _AccountHero({
    required this.fullName,
    required this.initials,
    required this.state,
    required this.active,
    required this.radiusKm,
    required this.hasCv,
    required this.completion,
  });

  final String fullName;
  final String initials;
  final String? state;
  final bool active;
  final int radiusKm;
  final bool hasCv;
  final int completion;

  Color get _accent {
    if (active || state == 'APPROVED') return const Color(0xFF38D996);
    return switch (state) {
      'REJECTED' => const Color(0xFFFF8080),
      'NEEDS_INFORMATION' => const Color(0xFFFFC46B),
      'SUBMITTED' => const Color(0xFF8EC5FF),
      _ => const Color(0xFFB9D7FF),
    };
  }

  String get _title {
    if (active) return 'Compte technicien actif';
    return switch (state) {
      'NEEDS_INFORMATION' => 'Complément demandé',
      'SUBMITTED' => 'Dossier en cours de vérification',
      'APPROVED' => 'Dossier validé',
      'REJECTED' => 'Dossier refusé',
      _ => 'Complétez votre dossier',
    };
  }

  String get _subtitle {
    if (active) {
      return 'Votre compte est validé. Vous pouvez consulter les missions autour de vous.';
    }
    return switch (state) {
      'SUBMITTED' => 'Votre dossier a été transmis. La découverte des missions sera disponible après validation.',
      'NEEDS_INFORMATION' =>
        'Corrigez votre profil puis soumettez-le à nouveau.',
      'APPROVED' => 'Votre dossier est validé. Actualisez votre statut pour accéder aux missions.',
      'REJECTED' => 'Votre demande a été refusée. Contactez le support WorldTech pour plus d’informations.',
      _ => 'Renseignez vos informations, vos compétences et téléversez votre CV PDF.',
    };
  }

  String get _badge {
    if (active) return 'ACTIF';
    return switch (state) {
      'DRAFT' => 'BROUILLON',
      'SUBMITTED' => 'EN ATTENTE',
      'NEEDS_INFORMATION' => 'COMPLÉMENT DEMANDÉ',
      'APPROVED' => 'VALIDÉ',
      'REJECTED' => 'REFUSÉ',
      _ => 'À COMPLÉTER',
    };
  }

  String get _shortState {
    if (active) return 'Actif';
    return switch (state) {
      'SUBMITTED' => 'En attente',
      'NEEDS_INFORMATION' => 'À compléter',
      'APPROVED' => 'Validé',
      'REJECTED' => 'Refusé',
      _ => 'Brouillon',
    };
  }

  @override
  Widget build(BuildContext context) {
    final progress = (completion / 100).clamp(0.0, 1.0);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF041A3A), Color(0xFF0A3FA6), Color(0xFF0B63F6)],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.2),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -50,
            child: _GlowCircle(
              size: 210,
              color: AppColors.cyan.withValues(alpha: 0.2),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -50,
            child: _GlowCircle(
              size: 190,
              color: AppColors.blue.withValues(alpha: 0.22),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.32),
                            Colors.white.withValues(alpha: 0.12),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.38),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 14,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Text(
                        initials.isEmpty ? 'W' : initials,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName.isEmpty ? 'Profil à compléter' : fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Compte technicien',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.68),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _StatusPill(label: _badge, color: _accent),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  _title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Complétude du dossier',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    Text(
                      '$completion%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 7,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF19C3FF), Colors.white],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        icon: Icons.radar_rounded,
                        label: 'RAYON',
                        value: '$radiusKm km',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HeroStat(
                        icon: Icons.description_outlined,
                        label: 'CV',
                        value: hasCv ? 'Fourni' : 'À ajouter',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HeroStat(
                        icon: Icons.verified_user_outlined,
                        label: 'STATUT',
                        value: _shortState,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.62)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: Colors.white.withValues(alpha: 0.62),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileForm extends StatelessWidget {
  const _ProfileForm({
    required this.editable,
    required this.radius,
    required this.firstNameController,
    required this.lastNameController,
    required this.phoneController,
    required this.cityController,
    required this.skillsController,
    required this.cv,
    required this.pendingCvName,
    required this.pendingCvSize,
    required this.pickingCv,
    required this.onPickCv,
    required this.onRadiusChanged,
  });

  final bool editable;
  final ValueNotifier<double> radius;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController phoneController;
  final TextEditingController cityController;
  final TextEditingController skillsController;
  final TechnicianCvMetadata? cv;
  final String? pendingCvName;
  final int? pendingCvSize;
  final bool pickingCv;
  final VoidCallback onPickCv;
  final ValueChanged<double> onRadiusChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionCard(
          icon: Icons.person_outline_rounded,
          title: 'Identité',
          subtitle: editable
              ? 'Les informations affichées sur votre dossier.'
              : 'Ce dossier n’est plus modifiable dans son état actuel.',
          tint: AppColors.blue,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fields = [
                _Field(
                  label: 'Prénom',
                  child: AppTextField(
                    controller: firstNameController,
                    hint: 'Prénom',
                    icon: Icons.person_outline_rounded,
                    enabled: editable,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                _Field(
                  label: 'Nom',
                  child: AppTextField(
                    controller: lastNameController,
                    hint: 'Nom',
                    icon: Icons.badge_outlined,
                    enabled: editable,
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ];
              if (constraints.maxWidth < 560) {
                return Column(
                  children: [fields[0], const SizedBox(height: 14), fields[1]],
                );
              }
              return Row(
                children: [
                  Expanded(child: fields[0]),
                  const SizedBox(width: 12),
                  Expanded(child: fields[1]),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          icon: Icons.contact_phone_outlined,
          title: 'Contact',
          subtitle: 'Comment WorldTech peut vous joindre.',
          tint: const Color(0xFF0E9F6E),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fields = [
                _Field(
                  label: 'Téléphone',
                  child: AppTextField(
                    controller: phoneController,
                    hint: '+33 6 12 34 56 78',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    enabled: editable,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                _Field(
                  label: 'Ville de base',
                  child: AppTextField(
                    controller: cityController,
                    hint: 'Paris',
                    icon: Icons.location_city_outlined,
                    enabled: editable,
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ];
              if (constraints.maxWidth < 560) {
                return Column(
                  children: [fields[0], const SizedBox(height: 14), fields[1]],
                );
              }
              return Row(
                children: [
                  Expanded(child: fields[0]),
                  const SizedBox(width: 12),
                  Expanded(child: fields[1]),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          icon: Icons.radar_rounded,
          title: 'Zone d’intervention',
          subtitle: 'La distance maximale autour de votre ville de base.',
          tint: const Color(0xFF7C5CFC),
          child: ValueListenableBuilder<double>(
            valueListenable: radius,
            builder: (context, radiusKm, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Rayon sélectionné',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C5CFC).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.near_me_outlined,
                            size: 14,
                            color: Color(0xFF7C5CFC),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${radiusKm.round()} km',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF7C5CFC),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFF7C5CFC),
                    inactiveTrackColor: const Color(0xFFEDE9FF),
                    thumbColor: Colors.white,
                    overlayColor: const Color(0xFF7C5CFC)
                        .withValues(alpha: 0.12),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                      elevation: 2,
                    ),
                  ),
                  child: Slider(
                    value: radiusKm,
                    min: 10,
                    max: 200,
                    divisions: 19,
                    label: '${radiusKm.round()} km',
                    onChanged: editable ? onRadiusChanged : null,
                  ),
                ),
                const Row(
                  children: [
                    Text(
                      '10 km',
                      style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                    ),
                    Spacer(),
                    Text(
                      '200 km',
                      style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          icon: Icons.auto_awesome_outlined,
          title: 'Compétences',
          subtitle: 'Séparez-les par des virgules, 20 maximum.',
          tint: const Color(0xFFF59E0B),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: skillsController,
                hint: 'Réseau, Support, Windows Server',
                icon: Icons.construction_outlined,
                enabled: editable,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: skillsController,
                builder: (context, value, _) {
                  final skills = value.text
                      .split(',')
                      .map((skill) => skill.trim())
                      .where((skill) => skill.isNotEmpty)
                      .toSet()
                      .toList(growable: false);
                  if (skills.isEmpty) {
                    return const Text(
                      'Ajoutez vos compétences pour les voir apparaître ici.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    );
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final skill in skills) _SkillChip(label: skill),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          icon: Icons.picture_as_pdf_outlined,
          title: 'CV PDF',
          subtitle: 'Document privé, relu par un administrateur.',
          tint: AppColors.navy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FBFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.softBlue,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        size: 22,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pendingCvName ?? cv?.fileName ?? 'Aucun CV PDF',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            pendingCvName != null
                                ? '${pendingCvSize == null ? 'PDF sélectionné' : formatFileSize(pendingCvSize!)} · en attente d’enregistrement'
                                : cv != null
                                ? '${formatFileSize(cv!.sizeBytes)} · téléversé le ${formatDay(cv!.uploadedAt)}'
                                : 'Ajoutez un PDF pour compléter votre dossier.',
                            style: const TextStyle(
                              fontSize: 10.5,
                              height: 1.4,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MiniBadge(
                      label: pendingCvName != null
                          ? 'PRÊT'
                          : cv != null
                          ? 'TÉLÉVERSÉ'
                          : 'MANQUANT',
                      color: pendingCvName != null
                          ? AppColors.success
                          : cv != null
                          ? AppColors.blue
                          : const Color(0xFFF59E0B),
                    ),
                  ],
                ),
              ),
              if (editable) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: pickingCv ? null : onPickCv,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.blue,
                    backgroundColor: AppColors.softBlue.withValues(alpha: 0.6),
                    side: BorderSide(
                      color: AppColors.blue.withValues(alpha: 0.22),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: pickingCv
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(
                    pickingCv
                        ? 'Sélection…'
                        : cv == null && pendingCvName == null
                        ? 'Choisir un PDF'
                        : 'Remplacer le CV',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, size: 15, color: AppColors.muted),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'PDF uniquement, 5 Mo maximum. Le fichier reste privé et sera relu par un administrateur ; aucun antivirus n’est encore disponible.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.tint,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE3EEFB)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.045),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _SkillChip extends StatelessWidget {
  const _SkillChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.softBlue,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.blue.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 13, color: AppColors.blue),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: color,
        ),
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({
    required this.editable,
    required this.busy,
    required this.saving,
    required this.submitting,
    required this.canDiscover,
    required this.onSubmit,
    required this.onSave,
    required this.onPrimary,
  });

  final bool editable;
  final bool busy;
  final bool saving;
  final bool submitting;
  final bool canDiscover;
  final VoidCallback onSubmit;
  final VoidCallback onSave;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final title = editable
        ? 'Finaliser mon dossier'
        : canDiscover
        ? 'Votre espace technicien'
        : 'Suivre mon dossier';
    final subtitle = editable
        ? 'Vérifiez vos informations puis envoyez votre dossier à un administrateur.'
        : canDiscover
        ? 'Votre compte est actif. Retrouvez les missions proches de vous.'
        : 'Actualisez votre statut pour connaître la décision de l’administration.';

    return _SectionCard(
      icon: editable
          ? Icons.rocket_launch_outlined
          : Icons.space_dashboard_outlined,
      title: title,
      subtitle: subtitle,
      tint: AppColors.blue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (editable) ...[
            PrimaryButton(
              label: submitting
                  ? 'Envoi du dossier…'
                  : 'Soumettre pour validation',
              icon: submitting
                  ? Icons.hourglass_top_rounded
                  : Icons.send_rounded,
              onPressed: busy ? null : onSubmit,
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              label: saving ? 'Enregistrement…' : 'Enregistrer le brouillon',
              onPressed: busy ? null : onSave,
            ),
            const SizedBox(height: 10),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: AppColors.muted,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Vous pourrez encore modifier votre dossier tant qu’il n’est pas validé.',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.4,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ] else
            PrimaryButton(
              label: canDiscover
                  ? 'Accéder aux missions'
                  : 'Actualiser mon statut',
              icon: canDiscover ? Icons.radar_rounded : Icons.sync_rounded,
              onPressed: busy ? null : onPrimary,
            ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 7),
        child,
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? const Color(0xFFE5484D) : AppColors.success;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.check_circle_outline,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, height: 1.45, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
