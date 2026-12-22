import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';
import 'motion_widgets.dart';

class AmbientMeshBackground extends StatelessWidget {
  final Widget child;
  final bool showHaze;
  const AmbientMeshBackground(
      {super.key, required this.child, this.showHaze = true});
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [
            0,
            .45,
            1
          ],
              colors: [
            showHaze
                ? (context.isDarkMode
                    ? const Color(0xff103440)
                    : const Color(0xffe2f4f0))
                : context.inkCanvas,
            context.inkCanvas,
            context.inkCanvas
          ])),
      child: SizedBox.expand(child: child));
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? tint;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.tint,
    this.radius = 21,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tint ?? context.inkCard,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? AppColors.darkBorder.withAlpha(190)
              : AppColors.borderWarm.withAlpha(160),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : AppColors.warmShadow)
                .withAlpha(isDark ? 35 : 10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return box;
    return SpringTap(onTap: onTap, child: box);
  }
}

class BumpCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;

  const BumpCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.radius = 21,
  });

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: padding,
        onTap: onTap,
        tint: color,
        radius: radius,
        child: child,
      );
}

class InkPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool trailingChevron;
  final VoidCallback? onTap;
  final double height;

  const InkPillButton({
    super.key,
    required this.label,
    this.icon,
    this.trailingChevron = false,
    this.onTap,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    final bg = context.inkPillBg;
    final fg = context.inkPillFg;
    return SpringTap(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color:
                  AppColors.warmShadow.withAlpha(context.isDarkMode ? 0 : 28),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                  letterSpacing: 0.1,
                ),
              ),
            ),
            if (trailingChevron) ...[
              const SizedBox(width: 5),
              Icon(CupertinoIcons.chevron_right, size: 13, color: fg),
            ],
          ],
        ),
      ),
    );
  }
}

class CreamCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;

  const CreamCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final btn = SpringTap(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.inkCard,
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.borderWarm,
            width: 0.7,
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : AppColors.warmShadow)
                  .withAlpha(isDark ? 90 : 20),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, size: size * 0.42, color: context.inkPrimary),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}

class DawnCoverArt extends StatelessWidget {
  final int week;
  final String subtitle;
  final double width;

  const DawnCoverArt({
    super.key,
    required this.week,
    required this.subtitle,
    this.width = 148,
  });

  @override
  Widget build(BuildContext context) {
    final height = width * 1.32;
    final edgeRadius = width * 0.055;
    final isDark = context.isDarkMode;

    // 孕早期晨桃 → 孕中期雾蓝 → 孕晚期暖金
    final List<Color> stops = week <= 13
        ? const [Color(0xFFF6C2A0), Color(0xFFF2D9C7), Color(0xFFCDE0EB)]
        : week <= 27
            ? const [Color(0xFFF4B99B), Color(0xFFE7DCD3), Color(0xFFBFDBE6)]
            : const [Color(0xFFEBB08A), Color(0xFFF2DCC6), Color(0xFFCADEC8)];

    final titleInk = isDark ? const Color(0xFF3E2D20) : const Color(0xFF5A4030);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.horizontal(
          left: const Radius.circular(2),
          right: Radius.circular(edgeRadius),
        ),
        gradient: LinearGradient(
          colors: stops,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: [
          BoxShadow(
            color: stops.first.withAlpha(isDark ? 95 : 145),
            blurRadius: width * 0.22,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: AppColors.warmShadow.withAlpha(isDark ? 80 : 32),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // 柔和书脊暗边
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: math.max(5, width * 0.055),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(2)),
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withAlpha(26),
                    Colors.black.withAlpha(0),
                  ],
                ),
              ),
            ),
          ),
          // 极简半日与水波纹插画
          Positioned.fill(
            child: CustomPaint(
              painter: _CoverMotifPainter(accent: stops.first),
            ),
          ),
          // 居中封面文字
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: height * 0.14),
                  Text(
                    '第 $week 周',
                    style: AppType.serif(
                      width * 0.155,
                      color: titleInk,
                      weight: FontWeight.w500,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: width * 0.56,
                    height: 0.7,
                    color: titleInk.withAlpha(65),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: math.max(9.5, width * 0.072),
                      color: titleInk.withAlpha(185),
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 底部小满印记
          Positioned(
            bottom: height * 0.08,
            left: 0,
            right: 0,
            child: Text(
              'XIAOMAN BUMP',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: math.max(7.5, width * 0.055),
                letterSpacing: 1.5,
                fontWeight: FontWeight.w500,
                color: titleInk.withAlpha(135),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverMotifPainter extends CustomPainter {
  final Color accent;
  _CoverMotifPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.46;
    final sunRadius = size.width * 0.21;
    final sunRect = Rect.fromCircle(
      center: Offset(size.width / 2, horizonY),
      radius: sunRadius,
    );
    canvas.drawArc(
      sunRect,
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFEE8953).withAlpha(135),
    );

    final linePaint = Paint()
      ..color = Colors.white.withAlpha(120)
      ..strokeWidth = 0.8;
    for (var i = 0; i < 4; i++) {
      final y = horizonY + 14 + i * 10;
      canvas.drawLine(
        Offset(size.width * 0.2, y),
        Offset(size.width * 0.8, y),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoverMotifPainter old) => old.accent != accent;
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.serif(
              20,
              color: context.inkPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: onAction != null ? AppColors.ember : context.inkMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  final String text;
  final Color textColor;
  final Color bgColor;

  const StatusPill({
    super.key,
    required this.text,
    required this.textColor,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SoftSegmentedSwitch<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onChanged;

  const SoftSegmentedSwitch({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassTabs<T>(
      items: items,
      selected: selected,
      onChanged: onChanged,
      height: 40,
    );
  }
}
