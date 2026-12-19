import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Shared crisp Parsalpanda brand logo widget backed by high-resolution assets
/// bundled in `packages/marketplace_core/assets/branding/`.
class ParsalpandaBrandLogo extends StatelessWidget {
  final double size;
  final bool useFullLogo;
  final double borderRadius;
  final bool showBorder;
  final bool showShadow;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;

  /// Complete brand emblem (Panda + Red Parcel + Speed Lines + Typography).
  /// Best for Login screens, Role Selector, Admin Auth, and Splash/Hero headers.
  const ParsalpandaBrandLogo.full({
    super.key,
    this.size = 112,
    this.borderRadius = 22,
    this.showBorder = true,
    this.showShadow = true,
    this.padding = EdgeInsets.zero,
    this.backgroundColor = AppColors.creamSurface,
  }) : useFullLogo = true;

  /// Compact square Panda + Red Parcel + Speed Lines mark.
  /// Best for app bars, sidebar badges, favicons, and compact headers (28–64px).
  const ParsalpandaBrandLogo.mark({
    super.key,
    this.size = 42,
    this.borderRadius = 12,
    this.showBorder = true,
    this.showShadow = false,
    this.padding = EdgeInsets.zero,
    this.backgroundColor = AppColors.creamSurface,
  }) : useFullLogo = false;

  String get _assetPath => useFullLogo
      ? 'assets/branding/parsalpanda_logo_full.png'
      : 'assets/branding/parsalpanda_icon_mark.png';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(color: AppColors.borderLight, width: 1.2)
            : null,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1).clamp(0, borderRadius)),
        child: Image.asset(
          _assetPath,
          package: 'marketplace_core',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.primary,
            alignment: Alignment.center,
            child: Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: size * 0.52,
            ),
          ),
        ),
      ),
    );
  }
}
