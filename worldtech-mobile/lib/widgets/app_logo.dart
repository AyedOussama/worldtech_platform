import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Renders the official WorldTech logo lockup.
///
/// The two PNG variants keep the exact frontend artwork (globe + wordmark)
/// while allowing Flutter to decode only the pixels needed by the current
/// screen density.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.markSize = 64,
    this.vertical = true,
    this.showTagline = false,
    this.onDark = false,
  });

  static const String _darkAsset =
      'assets/images/branding/worldtech_logo_dark.png';
  static const String _lightAsset =
      'assets/images/branding/worldtech_logo_light.png';

  /// Width / height of the trimmed lockup (840 x 240).
  static const double _aspectRatio = 3.5;

  /// Height multiplier applied to the logo on the splash screen.
  static const double _verticalScale = 1.12;

  final double markSize;
  final bool vertical;
  final bool showTagline;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final height = vertical ? markSize * _verticalScale : markSize;
    final width = height * _aspectRatio;
    final pixelRatio = MediaQuery.of(context).devicePixelRatio;
    final cacheWidth = (width * pixelRatio).round().clamp(96, 840).toInt();

    final logo = Image.asset(
      onDark ? _lightAsset : _darkAsset,
      width: width,
      height: height,
      fit: BoxFit.contain,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'WorldTech',
    );

    if (!vertical) return logo;

    final availableWidth = MediaQuery.sizeOf(context).width - 48;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: availableWidth > 0 ? availableWidth : width,
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: logo),
        ),
        if (showTagline) ...[
          SizedBox(height: markSize * 0.14),
          Text(
            'Interventions informatiques',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: markSize * 0.11,
              fontWeight: FontWeight.w600,
              color: onDark ? Colors.white : AppColors.navy,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ],
    );
  }
}
