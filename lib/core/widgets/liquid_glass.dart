import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'motion_widgets.dart';

/// Material mode inspired by Liquid Glass UI:
/// - [clear]: high-translucency refractive glass for overlays over color, art, or scrolling content.
/// - [tinted]: luminous jewel-tinted glass with bright top meniscus reflection.
enum LiquidGlassMaterial { clear, tinted }

/// Soft luminous aurora mesh canvas that gives clear Liquid Glass real color
/// and depth to bend and refract behind cards, buttons, and the floating dock.
class LiquidAuroraBackdrop extends StatelessWidget {
  final Widget child;
  const LiquidAuroraBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF071A24),
                  Color(0xFF0C2632),
                  Color(0xFF091B26),
                ]
              : const [
                  Color(0xFFD9F1EC),
                  Color(0xFFEEF6F5),
                  Color(0xFFFCEEE4),
                ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft luminous orbs for genuine backdrop refraction
          IgnorePointer(
            child: CustomPaint(
              painter: _AuroraOrbsPainter(isDark: isDark),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _AuroraOrbsPainter extends CustomPainter {
  final bool isDark;
  const _AuroraOrbsPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    void drawOrb(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withAlpha(0)],
          stops: const [0.0, 1.0],
        ).createShader(rect);
      canvas.drawCircle(center, radius, paint);
    }

    final w = size.width;
    final h = size.height;

    if (isDark) {
      drawOrb(Offset(w * 0.12, h * 0.12), w * 0.65, const Color(0x551CA69A));
      drawOrb(Offset(w * 0.90, h * 0.30), w * 0.60, const Color(0x44D97D54));
      drawOrb(Offset(w * 0.20, h * 0.68), w * 0.65, const Color(0x442B7FA3));
      drawOrb(Offset(w * 0.85, h * 0.88), w * 0.62, const Color(0x48199A8E));
    } else {
      // Vivid yet calm pastel-seafoam, warm peach & sky-aqua orbs
      drawOrb(Offset(w * 0.10, h * 0.10), w * 0.72, const Color(0xAA7CD9C9));
      drawOrb(Offset(w * 0.92, h * 0.24), w * 0.68, const Color(0xAAFFC49E));
      drawOrb(Offset(w * 0.16, h * 0.56), w * 0.68, const Color(0x998AD3EC));
      drawOrb(Offset(w * 0.88, h * 0.76), w * 0.70, const Color(0xAAFFBE9B));
      drawOrb(Offset(w * 0.45, h * 0.96), w * 0.72, const Color(0x997ED8C8));
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraOrbsPainter old) => old.isDark != isDark;
}

/// Authentic frosted Liquid Glass surface with:
/// 1. Real BackdropFilter blur
/// 2. Translucent body fill (clear or jewel-tinted)
/// 3. Curved top meniscus reflection highlight
/// 4. Prismatic specular rim stroke (bright top-left catchlight + subtle chromatic edge)
/// 5. Soft tinted ambient caustic shadow
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final LiquidGlassMaterial material;
  final Color? tintColor;
  final EdgeInsetsGeometry? padding;
  final List<BoxShadow>? shadows;
  final bool enableBlur;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.radius = 999,
    this.blur = 22,
    this.material = LiquidGlassMaterial.clear,
    this.tintColor,
    this.padding,
    this.shadows,
    this.enableBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final bool isClear = material == LiquidGlassMaterial.clear;

    // Lower alpha than opaque cards so the aurora & content visibly refract through!
    final Color baseFill;
    if (tintColor != null) {
      baseFill = tintColor!.withAlpha(
        isClear ? (isDark ? 145 : 170) : (isDark ? 195 : 210),
      );
    } else if (isClear) {
      baseFill = isDark
          ? const Color(0xFF143542).withAlpha(118)
          : Colors.white.withAlpha(122);
    } else {
      baseFill = isDark
          ? const Color(0xFF163846).withAlpha(165)
          : Colors.white.withAlpha(168);
    }

    // Top curved glass meniscus sheen + subtle lower depth gradient
    final List<Color> glossColors = tintColor != null
        ? [
            Colors.white.withAlpha(115),
            Colors.white.withAlpha(32),
            Colors.white.withAlpha(0),
            Colors.black.withAlpha(24),
          ]
        : (isDark
            ? [
                Colors.white.withAlpha(isClear ? 68 : 48),
                Colors.white.withAlpha(18),
                Colors.white.withAlpha(0),
                const Color(0xFF7CE7D7).withAlpha(16),
              ]
            : [
                Colors.white.withAlpha(isClear ? 195 : 175),
                Colors.white.withAlpha(55),
                Colors.white.withAlpha(0),
                const Color(0xFF72D5C8).withAlpha(22),
              ]);

    final effectiveShadows = shadows ??
        [
          BoxShadow(
            color: (tintColor ?? (isDark ? Colors.black : AppColors.warmShadow))
                .withAlpha(isDark ? 78 : (tintColor != null ? 58 : 24)),
            blurRadius: isClear ? 26 : 18,
            offset: const Offset(0, 8),
          ),
        ];

    Widget surface = CustomPaint(
      foregroundPainter: _SpecularRimPainter(
        radius: radius,
        isDark: isDark,
        isClear: isClear,
        isTinted: tintColor != null,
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
              stops: const [0.0, 0.28, 0.65, 1.0],
              colors: glossColors,
            ),
          ),
          child: padding != null ? Padding(padding: padding!, child: child) : child,
        ),
      ),
    );

    if (enableBlur && blur > 0) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: surface,
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: effectiveShadows,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: surface,
      ),
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  final double radius;
  final bool isDark;
  final bool isClear;
  final bool isTinted;

  const _SpecularRimPainter({
    required this.radius,
    required this.isDark,
    required this.isClear,
    required this.isTinted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final maxR = size.shortestSide / 2;
    final r = radius > maxR ? maxR : radius;

    // 1. Outer prismatic specular rim (top-left bright catchlight + subtle cyan/peach dispersion)
    final outerRect = RRect.fromRectAndRadius(rect.deflate(0.7), Radius.circular(r));
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.28, 0.58, 0.82, 1.0],
        colors: isDark
            ? [
                Colors.white.withAlpha(isClear ? 165 : 135),
                const Color(0xFF9DF0E4).withAlpha(65),
                Colors.white.withAlpha(24),
                const Color(0xFFFFC8A8).withAlpha(48),
                Colors.white.withAlpha(105),
              ]
            : [
                Colors.white.withAlpha(255),
                Colors.white.withAlpha(190),
                const Color(0xFF47B8AA).withAlpha(isTinted ? 75 : 52),
                const Color(0xFFFFB48A).withAlpha(isTinted ? 55 : 58),
                Colors.white.withAlpha(230),
              ],
      ).createShader(rect);
    canvas.drawRRect(outerRect, outerPaint);

    // 2. Crisp inner top specular glint (curved glass meniscus edge)
    if (size.height >= 28 && size.width >= 36) {
      final inset = r > 18 ? 14.0 : 8.0;
      if (size.width > inset * 2 + 8) {
        final glintPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.white.withAlpha(0),
              Colors.white.withAlpha(isDark ? 95 : (isTinted ? 165 : 220)),
              Colors.white.withAlpha(0),
            ],
          ).createShader(rect);
        canvas.drawLine(
          Offset(inset, 2.0),
          Offset(size.width - inset, 2.0),
          glintPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter old) =>
      old.radius != radius ||
      old.isDark != isDark ||
      old.isClear != isClear ||
      old.isTinted != isTinted;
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
    this.material = LiquidGlassMaterial.clear,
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
        blur: material == LiquidGlassMaterial.clear ? 20 : 14,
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

/// Segmented control with a travelling Liquid Glass droplet lens.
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
            ? Colors.white.withAlpha(18)
            : const Color(0xFF0E5E59).withAlpha(18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withAlpha(28)
              : Colors.white.withAlpha(185),
          width: 1.0,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: motion(context, 300),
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
                  blur: 14,
                  material: LiquidGlassMaterial.tinted,
                  tintColor: context.inkPillBg,
                  shadows: [
                    BoxShadow(
                      color: context.inkPillBg.withAlpha(isDark ? 70 : 62),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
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
