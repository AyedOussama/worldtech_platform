import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_logo.dart';

class AuthFeature {
  const AuthFeature(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;
}

const List<AuthFeature> kDefaultAuthFeatures = [
  AuthFeature(
    Icons.radar_rounded,
    'Missions qualifiées',
    'Des interventions publiées par WorldTech, proches de vous.',
  ),
  AuthFeature(
    Icons.account_balance_wallet_outlined,
    'Rémunération claire',
    'Montants et frais affichés avant chaque candidature.',
  ),
  AuthFeature(
    Icons.verified_user_outlined,
    'Espace sécurisé',
    'Connexion chiffrée, session révocable à tout moment.',
  ),
];

class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.onBack,
    this.brandTitle = 'Votre prochaine mission\ncommence ici.',
    this.brandSubtitle =
        'WorldTech connecte les techniciens aux interventions informatiques '
        'qui leur correspondent vraiment.',
    this.features = kDefaultAuthFeatures,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final VoidCallback? onBack;
  final String brandTitle;
  final String brandSubtitle;
  final List<AuthFeature> features;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF061B3A),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1020;
          if (wide) {
            return Row(
              children: [
                Expanded(
                  flex: 11,
                  child: _BrandPanel(
                    title: brandTitle,
                    subtitle: brandSubtitle,
                    features: features,
                  ),
                ),
                Expanded(
                  flex: 9,
                  child: _FormSide(
                    eyebrow: eyebrow,
                    title: title,
                    subtitle: subtitle,
                    footer: footer,
                    onBack: onBack,
                    child: child,
                  ),
                ),
              ],
            );
          }

          return Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFFF3F8FF)),
              ),
              SingleChildScrollView(
                padding: EdgeInsets.only(
                  bottom: 24 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  children: [
                    _MobileHero(
                      title: brandTitle,
                      subtitle: brandSubtitle,
                      features: features,
                    ),
                    Transform.translate(
                      offset: const Offset(0, -26),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _FormCard(
                          eyebrow: eyebrow,
                          title: title,
                          subtitle: subtitle,
                          footer: footer,
                          onBack: onBack,
                          compact: true,
                          child: child,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({
    required this.title,
    required this.subtitle,
    required this.features,
  });

  final String title;
  final String subtitle;
  final List<AuthFeature> features;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF04162F), Color(0xFF082E6E), Color(0xFF0B63F6)],
          stops: [0, 0.52, 1],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _GridPainter())),
          const Positioned(
            top: -130,
            right: -90,
            child: _Orb(size: 430, color: AppColors.cyan, opacity: 0.34),
          ),
          const Positioned(
            bottom: -150,
            left: -110,
            child: _Orb(size: 480, color: Color(0xFF2E8BFF), opacity: 0.38),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(52, 38, 52, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const AppLogo(
                        vertical: false,
                        markSize: 38,
                        onDark: true,
                      ),
                      _GlassPill(
                        icon: Icons.engineering_rounded,
                        label: 'Espace technicien',
                      ),
                    ],
                  ),
                  const SizedBox(height: 64),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 46,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 530),
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.65,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withValues(alpha: 0.74),
                      ),
                    ),
                  ),
                  const SizedBox(height: 34),
                  for (final feature in features) ...[
                    _FeatureTile(feature: feature),
                    const SizedBox(height: 18),
                  ],
                  const SizedBox(height: 12),
                  const _MissionPreview(),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 15,
                        color: Color(0xFF7FE3FF),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Connexion chiffrée · Sessions révocables · Données protégées',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileHero extends StatelessWidget {
  const _MobileHero({
    required this.title,
    required this.subtitle,
    required this.features,
  });

  final String title;
  final String subtitle;
  final List<AuthFeature> features;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 900;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF04162F), Color(0xFF082E6E), Color(0xFF0B63F6)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _GridPainter())),
          const Positioned(
            top: -100,
            right: -80,
            child: _Orb(size: 280, color: AppColors.cyan, opacity: 0.35),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                compact ? 14 : 18,
                22,
                compact ? 42 : 58,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogo(vertical: false, markSize: 32, onDark: true),
                  SizedBox(height: compact ? 18 : 28),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: compact ? 26 : 31,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: Colors.white,
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 12),
                    Text(
                      subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final feature in features.take(2))
                          _GlassPill(icon: feature.icon, label: feature.title),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSide extends StatelessWidget {
  const _FormSide({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.onBack,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFF3F8FF))),
        const Positioned(
          top: -80,
          right: -80,
          child: _Orb(size: 260, color: AppColors.blue, opacity: 0.12),
        ),
        const Positioned(
          bottom: -120,
          left: -100,
          child: _Orb(size: 330, color: AppColors.cyan, opacity: 0.12),
        ),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(42, 34, 42, 34),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: _FormCard(
                  eyebrow: eyebrow,
                  title: title,
                  subtitle: subtitle,
                  footer: footer,
                  onBack: onBack,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.onBack,
    this.compact = false,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final VoidCallback? onBack;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 34,
        compact ? 24 : 32,
        compact ? 22 : 34,
        compact ? 24 : 32,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(compact ? 28 : 32),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: compact ? 0.09 : 0.12),
            blurRadius: compact ? 32 : 52,
            offset: Offset(0, compact ? 16 : 26),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onBack != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: _BackButton(onPressed: onBack!),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _EyebrowPill(label: eyebrow),
                ),
              ),
              if (!compact)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F8FF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: AppColors.muted,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Sécurisé',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 18 : 24),
          Text(
            title,
            style: TextStyle(
              fontSize: compact ? 26 : 31,
              height: 1.12,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              height: 1.55,
              color: AppColors.muted.withValues(alpha: 0.95),
            ),
          ),
          SizedBox(height: compact ? 22 : 28),
          child,
          if (footer != null) ...[SizedBox(height: compact ? 20 : 24), footer!],
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature});

  final AuthFeature feature;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
          ),
          child: Icon(feature.icon, size: 20, color: const Color(0xFF7FE3FF)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                feature.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                feature.description,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.58),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MissionPreview extends StatelessWidget {
  const _MissionPreview();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF03101F).withValues(alpha: 0.22),
            blurRadius: 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: AppColors.logoGradient,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.near_me_rounded,
                  size: 17,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mission à proximité',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
              const _GlassPill(label: '12 km'),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Support réseau · Paris 15e',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 15,
                color: Colors.white.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 7),
              Text(
                'Demain · 09:00 – 12:00',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              _PreviewMoney(label: 'Rémunération HT', value: '230 €'),
              const SizedBox(width: 24),
              _PreviewMoney(label: 'Frais HT', value: '25,50 €'),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewMoney extends StatelessWidget {
  const _PreviewMoney({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: Colors.white.withValues(alpha: 0.48),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF7FE3FF),
          ),
        ),
      ],
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({this.icon, required this.label});

  final IconData? icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: const Color(0xFF7FE3FF)),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _EyebrowPill extends StatelessWidget {
  const _EyebrowPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.softBlue,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.blue,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.35,
                color: AppColors.blueDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF3F8FF),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: const Padding(
          padding: EdgeInsets.all(9),
          child: Icon(
            Icons.arrow_back_rounded,
            size: 18,
            color: AppColors.navy,
          ),
        ),
      ),
    );
  }
}

class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.navy,
      ),
    );
  }
}

class AuthInlineError extends StatelessWidget {
  const AuthInlineError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF4B7BC)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: Color(0xFFC92A32),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: Color(0xFF8E1B22),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.color, required this.opacity});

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

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.045);

    const step = 34.0;
    for (var x = 0.0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
