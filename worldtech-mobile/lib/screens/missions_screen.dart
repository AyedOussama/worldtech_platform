import 'package:material_ui/material_ui.dart';

import '../controllers/session_controller.dart';
import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../utils/display_format.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_text_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/mission_parts.dart';
import 'login_screen.dart';
import 'mission_detail_sheet.dart';
import 'my_missions_screen.dart';
import 'technician_profile_screen.dart';

class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  static const String route = '/missions';

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _QuickPlace {
  const _QuickPlace(this.label, this.latitude, this.longitude);

  final String label;
  final double latitude;
  final double longitude;
}

const List<_QuickPlace> _quickPlaces = [
  _QuickPlace('Paris', 48.8566, 2.3522),
  _QuickPlace('Lyon', 45.7640, 4.8357),
  _QuickPlace('Marseille', 43.2965, 5.3698),
  _QuickPlace('Bordeaux', 44.8378, -0.5792),
];

class _MissionsScreenState extends State<MissionsScreen> {
  final _latitudeController = TextEditingController(text: '48.8566');
  final _longitudeController = TextEditingController(text: '2.3522');

  late SessionController _session;
  bool _started = false;
  bool _loading = true;
  bool _statusBusy = false;
  double _radiusKm = 50;
  String? _nextCursor;
  String? _errorMessage;
  String? _searchError;
  String? _selectedPlace = 'Paris';
  List<MissionSummary> _missions = const [];
  TechnicianActivity _activity = const TechnicianActivity();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = SessionScope.of(context);
    if (_started) return;
    _started = true;
    _start();
  }

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_session.status == SessionStatus.checking) {
      await _session.bootstrap();
    }
    if (!mounted) return;
    if (!_session.hasSession) {
      _goToLogin();
      return;
    }
    if (_session.canDiscover) {
      await _loadMissions();
      return;
    }
    setState(() => _loading = false);
  }

  Future<void> _loadMissions({bool append = false}) async {
    FocusScope.of(context).unfocus();
    final latitude = _parseCoordinate(
      _latitudeController.text,
      minimum: -90,
      maximum: 90,
    );
    final longitude = _parseCoordinate(
      _longitudeController.text,
      minimum: -180,
      maximum: 180,
    );
    if (latitude == null || longitude == null) {
      setState(() {
        _searchError =
            'Saisissez une latitude entre -90 et 90 et une '
            'longitude entre -180 et 180.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
      _searchError = null;
    });
    if (!append) _loadActivity();

    try {
      final page = await _session.nearbyMissions(
        latitude: latitude,
        longitude: longitude,
        radiusKm: _radiusKm.round(),
        size: 20,
        cursor: append ? _nextCursor : null,
      );
      if (!mounted) return;
      setState(() {
        _missions = append
            ? [..._missions, ...page.items]
            : List<MissionSummary>.of(page.items);
        _nextCursor = page.nextCursor;
        _loading = false;
        _errorMessage = null;
      });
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
        _errorMessage = 'Impossible de charger les missions.';
      });
    }
  }

  /// Candidatures et réservations, chargées à côté de la découverte. Un échec
  /// ici ne bloque pas la liste : « Mes missions » affiche l'erreur détaillée.
  Future<void> _loadActivity() async {
    try {
      final activity = await _session.loadActivity();
      if (mounted) setState(() => _activity = activity);
    } catch (_) {
      // Session expirée : la recherche de missions redirige déjà.
    }
  }

  Future<void> _openMission(MissionSummary mission) async {
    final outcome = await showMissionDetailSheet(
      context,
      mission: mission,
      application: _activity.applicationFor(mission.id),
    );
    if (!mounted || outcome == null) return;
    if (outcome.sessionExpired) {
      _goToLogin();
      return;
    }
    if (outcome.message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(outcome.message!)));
    }
    await _loadMissions();
  }

  Future<void> _openMyMissions() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MyMissionsScreen()));
    if (!mounted || !_session.hasSession) return;
    if (_session.canDiscover) await _loadMissions();
  }

  double? _parseCoordinate(
    String raw, {
    required double minimum,
    required double maximum,
  }) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || value < minimum || value > maximum) return null;
    return value;
  }

  Future<void> _refreshStatus() async {
    setState(() => _statusBusy = true);
    try {
      await _session.refreshAccount();
      if (!mounted) return;
      if (_session.canDiscover) {
        await _loadMissions();
      } else {
        setState(() {});
      }
    } on SessionExpiredException {
      if (mounted) _goToLogin();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  Future<void> _logout() async {
    await _session.logout();
    if (!mounted) return;
    _goToLogin();
  }

  void _goToLogin() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(LoginScreen.route, (_) => false);
  }

  void _openProfile() {
    Navigator.of(context).pushNamed(TechnicianProfileScreen.route);
  }

  void _selectPlace(_QuickPlace place) {
    setState(() {
      _latitudeController.text = place.latitude.toStringAsFixed(4);
      _longitudeController.text = place.longitude.toStringAsFixed(4);
      _selectedPlace = place.label;
    });
    _loadMissions();
  }

  void _comingSoon(String feature) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$feature bientôt disponible.')));
  }

  @override
  Widget build(BuildContext context) {
    final account = _session.account;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1120;
          return Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFFF3F8FF)),
              ),
              SafeArea(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 292,
                            child: _Sidebar(
                              account: account,
                              active: _session.canDiscover,
                              onMyMissions: _openMyMissions,
                              awaitingCount: _activity
                                  .awaitingDecision(DateTime.now())
                                  .length,
                              onRefresh: _refreshStatus,
                              onLogout: _logout,
                              onProfile: _openProfile,
                              onComingSoon: _comingSoon,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                _DesktopTopBar(
                                  account: account,
                                  busy: _loading,
                                  onRefresh: _session.canDiscover
                                      ? () => _loadMissions()
                                      : _refreshStatus,
                                ),
                                Expanded(child: _buildMainList(account, wide)),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          _MobileTopBar(
                            busy: _loading,
                            onRefresh: _session.canDiscover
                                ? () => _loadMissions()
                                : _refreshStatus,
                            onMyMissions: _session.canDiscover
                                ? _openMyMissions
                                : null,
                            onProfile: _openProfile,
                            onLogout: _logout,
                          ),
                          Expanded(child: _buildMainList(account, wide)),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMainList(AccountView? account, bool wide) {
    final searchCard = _SearchCard(
      initiallyExpanded: wide,
      latitudeController: _latitudeController,
      longitudeController: _longitudeController,
      radiusKm: _radiusKm,
      selectedPlace: _selectedPlace,
      errorMessage: _searchError,
      busy: _loading,
      onRadiusChanged: (value) => setState(() => _radiusKm = value),
      onSearch: () => _loadMissions(),
      onPlaceSelected: _selectPlace,
      onCoordinateChanged: () {
        if (_selectedPlace != null) {
          setState(() => _selectedPlace = null);
        }
      },
    );
    // CustomScrollView + slivers : les cartes de mission sont construites à la
    // demande pendant le défilement (au lieu d'un Wrap qui construit tout).
    return RefreshIndicator(
      onRefresh: _session.canDiscover ? () => _loadMissions() : _refreshStatus,
      color: AppColors.blue,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              wide ? 34 : 18,
              wide ? 18 : 10,
              wide ? 34 : 18,
              36,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: _HeroBanner(
                    account: account,
                    missions: _missions,
                    radiusKm: _radiusKm,
                    loading: _loading,
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 18)),
                if (_session.isUnavailable)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _UnavailableCard(
                        message:
                            _session.errorMessage ??
                            'Le serveur est momentanément injoignable.',
                        onRetry: _refreshStatus,
                      ),
                    ),
                  ),
                if (account == null) ...[
                  if (!_session.isUnavailable)
                    const SliverToBoxAdapter(child: _LoadingCard()),
                ] else if (!_session.canDiscover)
                  SliverToBoxAdapter(
                    child: _StatusCard(
                      account: account,
                      busy: _statusBusy,
                      onRefresh: _refreshStatus,
                      onCompleteProfile: _openProfile,
                    ),
                  )
                else ...[
                  if (_activity.awaitingDecision(DateTime.now()).isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _ReservationAlert(
                          reservations: _activity.awaitingDecision(
                            DateTime.now(),
                          ),
                          onOpen: _openMyMissions,
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: _StatsRow(
                      missionCount: _missions.length,
                      radiusKm: _radiusKm,
                      statusLabel: accountStatusLabel(account.status),
                      loading: _loading && _missions.isEmpty,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 18)),
                  SliverToBoxAdapter(child: searchCard),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  _MissionsSection(
                    missions: _missions,
                    loading: _loading,
                    errorMessage: _errorMessage,
                    radiusKm: _radiusKm,
                    nextCursor: _nextCursor,
                    onRetry: () => _loadMissions(),
                    onLoadMore: () => _loadMissions(append: true),
                    activity: _activity,
                    onDetails: _openMission,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.account,
    required this.active,
    required this.onRefresh,
    required this.onLogout,
    required this.onProfile,
    required this.onComingSoon,
    required this.onMyMissions,
    this.awaitingCount = 0,
  });

  final AccountView? account;
  final bool active;
  final VoidCallback onMyMissions;
  final int awaitingCount;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLogout;
  final VoidCallback onProfile;
  final void Function(String) onComingSoon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF04162F), Color(0xFF082E6E), Color(0xFF0A3FA6)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _GridPainter(color: Color(0x0CFFFFFF), step: 30),
            ),
          ),
          const Positioned(
            top: -100,
            right: -110,
            child: _GlowOrb(size: 260, color: AppColors.cyan, opacity: 0.2),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final minHeight = constraints.maxHeight > 48
                    ? constraints.maxHeight - 48
                    : 0.0;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const AppLogo(
                              vertical: false,
                              markSize: 36,
                              onDark: true,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'ESPACE TECHNICIEN',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.4,
                                color: Colors.white.withValues(alpha: 0.42),
                              ),
                            ),
                            const SizedBox(height: 34),
                            _SidebarNavItem(
                              icon: Icons.radar_rounded,
                              label: 'Missions',
                              active: true,
                              onTap: null,
                            ),
                            const SizedBox(height: 6),
                            _SidebarNavItem(
                              icon: Icons.assignment_turned_in_outlined,
                              label: awaitingCount > 0
                                  ? 'Mes missions ($awaitingCount à confirmer)'
                                  : 'Mes missions',
                              onTap: active ? onMyMissions : null,
                            ),
                            const SizedBox(height: 6),
                            _SidebarNavItem(
                              icon: Icons.person_outline_rounded,
                              label: 'Mon profil',
                              onTap: onProfile,
                            ),
                            const SizedBox(height: 6),
                            _SidebarNavItem(
                              icon: Icons.account_balance_wallet_outlined,
                              label: 'Rémunération',
                              onTap: () => onComingSoon('La rémunération'),
                            ),
                            const SizedBox(height: 6),
                            _SidebarNavItem(
                              icon: Icons.tune_rounded,
                              label: 'Paramètres',
                              onTap: () => onComingSoon('Les paramètres'),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SidebarHelpCard(
                              onTap: () => onComingSoon('Le support WorldTech'),
                            ),
                            const SizedBox(height: 14),
                            _SidebarProfile(account: account),
                            const SizedBox(height: 12),
                            _SidebarAction(
                              icon: Icons.sync_rounded,
                              label: 'Actualiser mon statut',
                              onTap: onRefresh,
                            ),
                            const SizedBox(height: 4),
                            _SidebarAction(
                              icon: Icons.logout_rounded,
                              label: 'Se déconnecter',
                              onTap: onLogout,
                              danger: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: active ? Colors.transparent : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        splashColor: Colors.white.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            gradient: active ? AppColors.primaryGradient : null,
            color: active ? null : Colors.white.withValues(alpha: 0.04),
            borderRadius: radius,
            border: Border.all(
              color: active
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.06),
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.32),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: active
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.66),
                  ),
                ),
              ),
              if (active)
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarHelpCard extends StatelessWidget {
  const _SidebarHelpCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  size: 18,
                  color: Color(0xFF7FE3FF),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Besoin d’aide ?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Support WorldTech',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 12,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarProfile extends StatelessWidget {
  const _SidebarProfile({required this.account});

  final AccountView? account;

  @override
  Widget build(BuildContext context) {
    final label = account == null
        ? 'Chargement…'
        : account!.isActiveTechnician
        ? 'Compte vérifié'
        : accountStatusLabel(account!.status);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              gradient: AppColors.logoGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.engineering_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Technicien WorldTech',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarAction extends StatelessWidget {
  const _SidebarAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final Future<void> Function() onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? const Color(0xFFFF9AA2)
        : Colors.white.withValues(alpha: 0.62);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => onTap(),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: color,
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

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.account,
    required this.busy,
    required this.onRefresh,
  });

  final AccountView? account;
  final bool busy;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 18, 26, 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Espace missions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Bonjour, technicien. Voici ce qui se passe autour de vous.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          _StatusPill(
            label: account == null
                ? 'Connexion…'
                : account!.isActiveTechnician
                ? 'Compte actif'
                : accountStatusLabel(account!.status),
            active: account?.isActiveTechnician ?? false,
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Actualiser les missions',
            onPressed: busy ? null : () => onRefresh(),
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.navy,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({
    required this.busy,
    required this.onRefresh,
    required this.onProfile,
    required this.onLogout,
    this.onMyMissions,
  });

  final bool busy;
  final Future<void> Function() onRefresh;
  final VoidCallback? onMyMissions;
  final VoidCallback onProfile;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AppLogo(vertical: false, markSize: 31),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: busy ? null : () => onRefresh(),
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.navy,
              size: 21,
            ),
          ),
          if (onMyMissions != null)
            IconButton(
              tooltip: 'Mes missions',
              onPressed: onMyMissions,
              icon: const Icon(
                Icons.assignment_turned_in_outlined,
                color: AppColors.navy,
                size: 21,
              ),
            ),
          IconButton(
            tooltip: 'Mon profil',
            onPressed: onProfile,
            icon: const Icon(
              Icons.person_outline_rounded,
              color: AppColors.navy,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () => onLogout(),
            icon: const Icon(
              Icons.logout_rounded,
              color: AppColors.navy,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF16A76A) : const Color(0xFFE58A00);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.account,
    required this.missions,
    required this.radiusKm,
    required this.loading,
  });

  final AccountView? account;
  final List<MissionSummary> missions;
  final double radiusKm;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final canDiscover = account?.isActiveTechnician ?? false;
    final subtitle = account == null
        ? 'Chargement de votre espace technicien…'
        : !canDiscover
        ? 'Votre compte doit être validé avant de pouvoir candidater.'
        : loading && missions.isEmpty
        ? 'Recherche des missions publiées autour de vous…'
        : missions.isEmpty
        ? 'Aucune mission publiée dans votre zone pour le moment.'
        : '${missions.length} mission${missions.length > 1 ? 's' : ''} '
              'à proximité, dans un rayon de ${radiusKm.round()} km.';

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF06214A), Color(0xFF0A3FA6), Color(0xFF0B63F6)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(
                painter: _GridPainter(color: Color(0x0FFFFFFF), step: 30),
              ),
            ),
            const Positioned(
              top: -110,
              right: -80,
              child: _GlowOrb(size: 300, color: AppColors.cyan, opacity: 0.32),
            ),
            Positioned(
              right: 18,
              bottom: -24,
              child: Icon(
                Icons.radar_rounded,
                size: 150,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bolt_rounded,
                          size: 13,
                          color: Color(0xFF7FE3FF),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'TABLEAU DE BORD',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Missions autour de vous',
                    style: const TextStyle(
                      fontSize: 29,
                      height: 1.08,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 9),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroMetric(
                        icon: Icons.work_outline_rounded,
                        label: 'Missions',
                        value: loading && missions.isEmpty
                            ? '…'
                            : '${missions.length}',
                      ),
                      _HeroMetric(
                        icon: Icons.radar_rounded,
                        label: 'Rayon',
                        value: '${radiusKm.round()} km',
                      ),
                      _HeroMetric(
                        icon: Icons.verified_user_outlined,
                        label: 'Statut',
                        value: canDiscover ? 'Actif' : 'En attente',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF7FE3FF)),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.missionCount,
    required this.radiusKm,
    required this.statusLabel,
    required this.loading,
  });

  final int missionCount;
  final double radiusKm;
  final String statusLabel;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.work_history_outlined,
            value: loading ? '…' : '$missionCount',
            label: 'Missions affichées',
            color: AppColors.blue,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.radar_rounded,
            value: '${radiusKm.round()} km',
            label: 'Rayon de recherche',
            color: AppColors.cyan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.verified_user_outlined,
            value: statusLabel,
            label: 'Compte technicien',
            color: AppColors.success,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              color: AppColors.muted.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchCard extends StatefulWidget {
  const _SearchCard({
    required this.initiallyExpanded,
    required this.latitudeController,
    required this.longitudeController,
    required this.radiusKm,
    required this.selectedPlace,
    required this.errorMessage,
    required this.busy,
    required this.onRadiusChanged,
    required this.onSearch,
    required this.onPlaceSelected,
    required this.onCoordinateChanged,
  });

  final bool initiallyExpanded;
  final TextEditingController latitudeController;
  final TextEditingController longitudeController;
  final double radiusKm;
  final String? selectedPlace;
  final String? errorMessage;
  final bool busy;
  final ValueChanged<double> onRadiusChanged;
  final VoidCallback onSearch;
  final ValueChanged<_QuickPlace> onPlaceSelected;
  final VoidCallback onCoordinateChanged;

  @override
  State<_SearchCard> createState() => _SearchCardState();
}

class _SearchCardState extends State<_SearchCard> {
  late bool _expanded = widget.initiallyExpanded;
  // Valeur locale pendant le glissement : seul ce bloc se reconstruit ; l'écran
  // entier n'est notifié qu'au relâchement du curseur (onChangeEnd).
  late double _draftRadius = widget.radiusKm;

  @override
  void didUpdateWidget(covariant _SearchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initiallyExpanded != widget.initiallyExpanded) {
      _expanded = widget.initiallyExpanded;
    }
    if (oldWidget.radiusKm != widget.radiusKm) {
      _draftRadius = widget.radiusKm;
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.selectedPlace ?? 'Position personnalisée';
    return _Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.softBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        size: 16,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Zone de recherche',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (_expanded)
                      Text(
                        'Ajustez votre position',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted.withValues(alpha: 0.8),
                        ),
                      ),
                    const SizedBox(width: 4),
                    Icon(
                      _expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 20,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!_expanded) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 13,
                  color: AppColors.blue,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Text(
                  '${_draftRadius.round()} km',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blue,
                  ),
                ),
              ],
            ),
          ],
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final place in _quickPlaces)
                            _PlaceChip(
                              label: place.label,
                              selected: widget.selectedPlace == place.label,
                              onTap: widget.busy
                                  ? null
                                  : () => widget.onPlaceSelected(place),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final fields = Row(
                            children: [
                              Expanded(
                                child: AppTextField(
                                  controller: widget.latitudeController,
                                  hint: 'Latitude',
                                  icon: Icons.north_rounded,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) =>
                                      widget.onCoordinateChanged(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: AppTextField(
                                  controller: widget.longitudeController,
                                  hint: 'Longitude',
                                  icon: Icons.east_rounded,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  textInputAction: TextInputAction.done,
                                  onChanged: (_) =>
                                      widget.onCoordinateChanged(),
                                ),
                              ),
                            ],
                          );

                          final radius = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Rayon',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${_draftRadius.round()} km',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ],
                              ),
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: AppColors.blue,
                                  inactiveTrackColor: AppColors.softBlue,
                                  thumbColor: Colors.white,
                                  overlayColor: AppColors.blue.withValues(
                                    alpha: 0.12,
                                  ),
                                  trackHeight: 4,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 8,
                                    elevation: 2,
                                  ),
                                ),
                                child: Slider(
                                  value: _draftRadius,
                                  min: 10,
                                  max: 200,
                                  divisions: 19,
                                  label: '${_draftRadius.round()} km',
                                  onChanged: widget.busy
                                      ? null
                                      : (value) => setState(
                                          () => _draftRadius = value,
                                        ),
                                  onChangeEnd: widget.busy
                                      ? null
                                      : widget.onRadiusChanged,
                                ),
                              ),
                              const SizedBox(height: 2),
                              PrimaryButton(
                                label: widget.busy
                                    ? 'Recherche…'
                                    : 'Rechercher',
                                icon: Icons.search_rounded,
                                height: 50,
                                onPressed: widget.busy ? null : widget.onSearch,
                              ),
                            ],
                          );

                          if (constraints.maxWidth >= 620) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: fields),
                                const SizedBox(width: 26),
                                Expanded(flex: 2, child: radius),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              fields,
                              const SizedBox(height: 18),
                              radius,
                            ],
                          );
                        },
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          if (widget.errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              widget.errorMessage!,
              style: const TextStyle(
                fontSize: 12,
                height: 1.35,
                color: Color(0xFFE5484D),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaceChip extends StatelessWidget {
  const _PlaceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.blue : AppColors.softBlue,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_rounded : Icons.place_outlined,
                size: 13,
                color: selected ? Colors.white : AppColors.blue,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.blueDeep,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MissionsSection extends StatelessWidget {
  const _MissionsSection({
    required this.missions,
    required this.loading,
    required this.errorMessage,
    required this.radiusKm,
    required this.nextCursor,
    required this.onRetry,
    required this.onLoadMore,
    required this.activity,
    required this.onDetails,
  });

  final List<MissionSummary> missions;
  final TechnicianActivity activity;
  final bool loading;
  final String? errorMessage;
  final double radiusKm;
  final String? nextCursor;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final void Function(MissionSummary) onDetails;

  /// Retourne un sliver : la liste n'instancie que les cartes visibles.
  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _header()),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (loading && missions.isEmpty)
          const SliverToBoxAdapter(child: _LoadingCard())
        else if (errorMessage != null)
          SliverToBoxAdapter(
            child: _ErrorCard(message: errorMessage!, onRetry: onRetry),
          )
        else if (missions.isEmpty)
          const SliverToBoxAdapter(child: _EmptyCard())
        else
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.crossAxisExtent;
              final columns = width >= 1180
                  ? 3
                  : width >= 720
                  ? 2
                  : 1;
              if (columns == 1) {
                // Téléphone : liste paresseuse, une carte par ligne.
                return SliverList.separated(
                  itemCount: missions.length,
                  itemBuilder: (context, index) => _MissionCard(
                    key: ValueKey(missions[index].id),
                    mission: missions[index],
                    application: activity.applicationFor(missions[index].id),
                    onDetails: () => onDetails(missions[index]),
                  ),
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 16),
                );
              }
              // Tablette / bureau : grille à hauteur libre, lignes construites
              // à la demande.
              final rows = (missions.length / columns).ceil();
              return SliverList.separated(
                itemCount: rows,
                itemBuilder: (context, row) {
                  final start = row * columns;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var column = 0; column < columns; column++) ...[
                        if (column > 0) const SizedBox(width: 16),
                        Expanded(
                          child: start + column < missions.length
                              ? _MissionCard(
                                  key: ValueKey(missions[start + column].id),
                                  mission: missions[start + column],
                                  application: activity.applicationFor(
                                    missions[start + column].id,
                                  ),
                                  onDetails: () =>
                                      onDetails(missions[start + column]),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  );
                },
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
              );
            },
          ),
        if (nextCursor != null && missions.isNotEmpty)
          SliverToBoxAdapter(child: _loadMore()),
      ],
    );
  }

  Widget _header() {
    return Row(
      children: [
        const Flexible(
          child: Text(
            'À proximité',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: AppColors.ink,
            ),
          ),
        ),
        if (missions.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.softBlue,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${missions.length}',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.blueDeep,
              ),
            ),
          ),
        ],
        const Spacer(),
        Text(
          '${radiusKm.round()} km',
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.muted.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }

  Widget _loadMore() {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(
        child: OutlinedButton.icon(
          onPressed: loading ? null : onLoadMore,
          icon: loading
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.expand_more_rounded, size: 18),
          label: Text(loading ? 'Chargement…' : 'Afficher plus de missions'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.blueDeep,
            side: const BorderSide(color: AppColors.border, width: 1.2),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    super.key,
    required this.mission,
    required this.onDetails,
    this.application,
  });

  final MissionSummary mission;
  final OwnApplication? application;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final expenses = mission.terms.expenses;
    return _Surface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.blue.withValues(alpha: 0.14),
                      AppColors.cyan.withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppColors.blue.withValues(alpha: 0.08),
                  ),
                ),
                child: Icon(
                  _missionIcon(mission),
                  size: 21,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mission.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    if (mission.publicLabel != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: AppColors.muted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              mission.publicLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Badge(
                label: formatDistance(mission.distanceMeters),
                icon: Icons.near_me_rounded,
              ),
            ],
          ),
          if (mission.publicSummary.isNotEmpty) ...[
            const SizedBox(height: 13),
            Text(
              mission.publicSummary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: AppColors.muted,
              ),
            ),
          ],
          const SizedBox(height: 13),
          _InfoLine(
            icon: Icons.event_outlined,
            text: formatWindow(mission.windowStartsAt, mission.windowEndsAt),
            emphasized: true,
          ),
          if (mission.skills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final skill in mission.skills.take(4))
                  _Badge(label: skill, soft: true),
              ],
            ),
          ],
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F9FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _MoneyBlock(
                    label: 'Rémunération HT',
                    value: formatMoney(mission.terms.remuneration),
                    emphasized: true,
                  ),
                ),
                Container(width: 1, height: 32, color: AppColors.border),
                const SizedBox(width: 12),
                Expanded(
                  child: _MoneyBlock(
                    label: 'Frais HT',
                    value: expenses == null
                        ? 'Non renseignés'
                        : formatMoney(expenses),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Wrap : sur un écran étroit, le bouton passe sous l'état.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (_applicationPill() case final pill?)
                pill
              else
                const SizedBox(),
              TextButton.icon(
                onPressed: onDetails,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(
                  application?.state == ApplicationState.submitted
                      ? 'Voir ma candidature'
                      : 'Voir et candidater',
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.blue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _applicationPill() {
    return switch (application?.state) {
      ApplicationState.submitted => const StatePill(
        label: 'Candidature envoyée',
      ),
      ApplicationState.withdrawn => const StatePill(
        label: 'Candidature retirée',
        tone: PillTone.neutral,
      ),
      ApplicationState.notSelected => const StatePill(
        label: 'Non retenue',
        tone: PillTone.neutral,
      ),
      _ => null,
    };
  }

  IconData _missionIcon(MissionSummary mission) {
    final text = '${mission.title} ${mission.skills.join(' ')}'.toLowerCase();
    if (text.contains('réseau') || text.contains('reseau')) {
      return Icons.router_outlined;
    }
    if (text.contains('support')) return Icons.headset_mic_outlined;
    if (text.contains('sécurité') || text.contains('securite')) {
      return Icons.security_rounded;
    }
    return Icons.build_circle_outlined;
  }
}

/// Réservation(s) en attente : l'action la plus urgente du technicien.
class _ReservationAlert extends StatelessWidget {
  const _ReservationAlert({required this.reservations, required this.onOpen});

  final List<OwnAssignment> reservations;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final first = reservations.first;
    final count = reservations.length;
    final title = count == 1
        ? 'Une mission vous est réservée'
        : '$count missions vous sont réservées';
    final detail = count == 1
        ? '${first.mission?.title ?? 'Mission'} · à confirmer avant le '
              '${formatDateTime(first.expiresAt)}.'
        : 'La plus proche échéance : ${formatDateTime(first.expiresAt)}.';
    return SurfaceCard(
      borderColor: const Color(0xFFFFD79A),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.timer_outlined,
                  color: Color(0xFFB45F00),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Examiner et confirmer',
            icon: Icons.arrow_forward_rounded,
            height: 46,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.account,
    required this.busy,
    required this.onRefresh,
    required this.onCompleteProfile,
  });

  final AccountView account;
  final bool busy;
  final VoidCallback onRefresh;
  final VoidCallback onCompleteProfile;

  @override
  Widget build(BuildContext context) {
    final message = switch (account.status) {
      'PENDING' =>
        'Votre compte technicien est en attente de validation. '
            'Les missions seront accessibles dès son activation.',
      'SUSPENDED' =>
        'Votre compte est suspendu. Contactez le support WorldTech.',
      'REJECTED' =>
        'Votre demande de compte a été refusée. Contactez le support.',
      _ => 'Votre adresse e-mail doit être vérifiée avant de continuer.',
    };
    return _Surface(
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.blue.withValues(alpha: 0.16),
                  AppColors.cyan.withValues(alpha: 0.1),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.hourglass_top_rounded,
              color: AppColors.blue,
              size: 29,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            accountStatusLabel(account.status),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.muted.withValues(alpha: 0.95),
            ),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: busy ? 'Vérification…' : 'Actualiser mon statut',
            icon: Icons.sync_rounded,
            height: 50,
            onPressed: busy ? null : onRefresh,
          ),
          if (account.status == 'PENDING') ...[
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'Compléter mon dossier',
              height: 50,
              onPressed: onCompleteProfile,
            ),
          ],
        ],
      ),
    );
  }
}

class _UnavailableCard extends StatelessWidget {
  const _UnavailableCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              color: Color(0xFFE58A00),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.muted,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              color: Color(0xFFE5484D),
              size: 25,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return const _Surface(
      child: Column(
        children: [
          Icon(Icons.travel_explore_rounded, size: 36, color: AppColors.blue),
          SizedBox(height: 12),
          Text(
            'Aucune mission dans cette zone',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Essayez d’élargir le rayon ou de déplacer le point de recherche.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const _Surface(
      child: Column(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.blue,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'Recherche des missions publiées…',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _MoneyBlock extends StatelessWidget {
  const _MoneyBlock({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: AppColors.muted.withValues(alpha: 0.9),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: emphasized ? 16 : 13,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
            color: emphasized ? AppColors.blueDeep : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    this.emphasized = false,
  });

  final IconData icon;
  final String text;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: emphasized ? AppColors.blue : AppColors.muted,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
              color: emphasized ? AppColors.navy : AppColors.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, this.icon, this.soft = false});

  final String label;
  final IconData? icon;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: soft
            ? AppColors.softBlue
            : AppColors.blue.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: AppColors.blue),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.blueDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.055),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.color, this.step = 30});

  final Color color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = color;
    for (var x = 0.0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.step != step;
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
