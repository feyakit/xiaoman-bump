import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'motion_widgets.dart';

/// Material mode inspired by Liquid Glass UI:
/// - [clear]: refractive frosted glass for overlays over color, art, or scrolling content.
/// - [tinted]: luminous tinted glass for controls on plain/flat surfaces.
enum LiquidGlassMaterial { clear, tinted }

/// A genuine frosted glass surface with backdrop refraction blur, subtle top
/// inner gloss, and a directional specular rim highlight.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final LiquidGlassMaterial material;
  final Color? tintColor;
  final EdgeInsetsGeometry? padding;
  final List<BoxShadow>? shadows;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.radius = 999,
    this.blur = 18,
    this.material = LiquidGlassMaterial.clear,
    this.tintColor,
    this.padding,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final bool isClear = material == LiquidGlassMaterial.clear;

    final Color baseFill;
    if (tintColor != null) {
      baseFill = tintColor!.withAlpha(
        isClear ? (isDark ? 160 : 185) : (isDark ? 215 : 230),
      );
    } else if (isClear) {
      baseFill = isDark
          ? const Color(0xFF132E3A).withAlpha(165)
          : Colors.white.withAlpha(178);
    } else {
      baseFill = isDark
          ? const Color(0xFF173642).withAlpha(220)
          : Colors.white.withAlpha(230);
    }

    final List<Color> glossColors = tintColor != null
        ? [
            Colors.white.withAlpha(78),
            Colors.white.withAlpha(18),
            Colors.black.withAlpha(18),
          ]
        : (isDark
            ? [
                Colors.white.withAlpha(isClear ? 34 : 24),
                Colors.white.withAlpha(6),
                Colors.white.withAlpha(0),
              ]
            : [
                Colors.white.withAlpha(isClear ? 135 : 115),
                Colors.white.withAlpha(20),
                Colors.white.withAlpha(0),
              ]);

    final effectiveShadows = shadows ??
        [
          BoxShadow(
            color: (isDark ? Colors.black : AppColors.warmShadow)
                .withAlpha(isDark ? 70 : (isClear ? 24 : 16)),
            blurRadius: isClear ? 22 : 14,
            offset: const Offset(0, 6),
          ),
        ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: effectiveShadows,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: CustomPaint(
            foregroundPainter: _SpecularRimPainter(
              radius: radius,
              isDark: isDark,
              isClear: isClear,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: baseFill,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.48, 1.0],
                    colors: glossColors,
                  ),
                ),
                child: padding != null
                    ? Padding(padding: padding!, child: child)
                    : child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  final double radius;
  final bool isDark;
  final bool isClear;

  const _SpecularRimPainter({
    required this.radius,
    required this.isDark,
    required this.isClear,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final maxR = size.shortestSide / 2;
    final r = radius > maxR ? maxR : radius;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(r));

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.35, 0.72, 1.0],
        colors: isDark
            ? [
                Colors.white.withAlpha(isClear ? 115 : 85),
                Colors.white.withAlpha(24),
                const Color(0xFF6CD6C8).withAlpha(28),
                Colors.white.withAlpha(55),
              ]
            : [
                Colors.white.withAlpha(235),
                Colors.white.withAlpha(110),
                const Color(0xFF0E7C73).withAlpha(26),
                Colors.white.withAlpha(185),
              ],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter old) =>
      old.radius != radius || old.isDark != isDark || old.isClear != isClear;
}

/// Pill or circular Liquid Glass button with standardized row height (40 or 48).
class LiquidGlassButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final LiquidGlassMaterial material;
  final Color? tintColor;
  final Color? foregroundColor;
  final EdgeInsetsGeometry? padding;
  final bool expand;
  final String? semanticLabel;

  const LiquidGlassButton({
    super.key,
    this.label,
    this.icon,
    this.onTap,
    this.height = 44,
    this.material = LiquidGlassMaterial.tinted,
    this.tintColor,
    this.foregroundColor,
    this.padding,
    this.expand = false,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bool iconOnly = label == null || label!.isEmpty;
    final bool disabled = onTap == null;
    final Color fg = foregroundColor ??
        (tintColor != null ? Colors.white : context.inkPrimary);
    final Color effectiveFg = disabled ? fg.withAlpha(100) : fg;

    final content = SizedBox(
      height: height,
      width: iconOnly ? height : (expand ? double.infinity : null),
      child: LiquidGlassSurface(
        radius: 999,
        blur: material == LiquidGlassMaterial.clear ? 16 : 12,
        material: material,
        tintColor: tintColor,
        padding: padding ??
            (iconOnly
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 16)),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null)
              Icon(icon, size: iconOnly ? 17 : 16.5, color: effectiveFg),
            if (icon != null && !iconOnly) const SizedBox(width: 7),
            if (!iconOnly)
              Flexible(
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: height >= 46 ? 14 : 13.5,
                    fontWeight: FontWeight.w600,
                    color: effectiveFg,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final wrapped = disabled
        ? Opacity(opacity: 0.55, child: content)
        : SpringTap(onTap: onTap, child: content);

    if (semanticLabel == null) return wrapped;
    return Semantics(button: true, label: semanticLabel, child: wrapped);
  }
}

/// Segmented control with a travelling Liquid Glass lens.
class LiquidGlassTabs<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  const LiquidGlassTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.height = 40,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final index =
        items.indexWhere((e) => e.$1 == selected).clamp(0, items.length - 1);

    return Container(
      height: height + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkChip.withAlpha(210)
            : AppColors.surfaceTint.withAlpha(220),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withAlpha(18)
              : AppColors.borderWarm.withAlpha(170),
          width: 0.8,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: motion(context, 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment(
                items.length < 2 ? 0 : 2 * index / (items.length - 1) - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / items.length,
                heightFactor: 1,
                child: LiquidGlassSurface(
                  radius: 999,
                  blur: 10,
                  material: LiquidGlassMaterial.tinted,
                  tintColor: context.inkPillBg,
                  shadows: [
                    BoxShadow(
                      color: AppColors.warmShadow
                          .withAlpha(isDark ? 60 : 34),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final item in items)
                Expanded(
                  child: Semantics(
                    selected: item.$1 == selected,
                    button: true,
                    child: SpringTap(
                      onTap: () => onChanged(item.$1),
                      child: Center(
                        child: Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: item.$1 == selected
                                ? context.inkPillFg
                                : context.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
