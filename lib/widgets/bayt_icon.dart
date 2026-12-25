import 'package:material_ui/material_ui.dart';
import '../theme/bayt_theme.dart';

/// Reusable, contrast-aware icon wrapper with safe fallback behaviour.
/// Guarantees icons remain visible in both light & dark themes on phones and tablets.
class BaytIcon extends StatelessWidget {
  final IconData? icon;
  final double size;
  final Color? color;
  final String? semanticLabel;
  final IconData fallback;

  const BaytIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color,
    this.semanticLabel,
    this.fallback = Icons.widgets_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedColor = color ?? (isDark ? BaytColors.warmIvory : BaytColors.deepEmerald);
    return Icon(
      icon ?? fallback,
      size: size,
      color: resolvedColor,
      semanticLabel: semanticLabel,
    );
  }
}

/// Safe asset image wrapper that renders a themed fallback icon if an asset is missing or fails to decode.
class BaytImageAsset extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData fallbackIcon;
  final Color? fallbackColor;

  const BaytImageAsset(
    this.assetPath, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.auto_stories_rounded,
    this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: BaytIcon(
          fallbackIcon,
          size: (width != null && width! < 32) ? width! * 0.65 : 22,
          color: fallbackColor ?? (isDark ? BaytColors.lightGold : BaytColors.deepEmerald),
        ),
      ),
    );
  }
}
