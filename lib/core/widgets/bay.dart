import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'motion_widgets.dart';

/// A single, bounded animation plays on arrival and whenever the week changes.
/// No active ticker while reading, or when Reduce Motion is enabled.
class Bay extends StatelessWidget {
  final int week;
  final Widget child;
  final double height;
  const Bay(
      {super.key, required this.week, required this.child, this.height = 208});

  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            RepaintBoundary(child: TideArtwork(week)),
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              colors: [context.inkCanvas.withAlpha(210), context.inkCanvas.withAlpha(0)],
              stops: const [.15,.72]))),
            child,
          ])));
}

class TideArtwork extends StatelessWidget {
  final int week;
  const TideArtwork(this.week, {super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final hour = DateTime.now().hour;
    final tint = dark ? const Color(0xcc061d31)
        : hour < 6 || hour >= 20 ? const Color(0x20395692)
        : hour >= 17 ? const Color(0x24ff965d)
        : hour < 11 ? const Color(0x0fffdf98) : Colors.transparent;
    return ClipRect(child: TweenAnimationBuilder<double>(
        key: ValueKey(week), duration: motion(context, 1400),
        tween: Tween(begin: 1.035, end: 1), curve: Curves.easeOutCubic,
        builder: (_, scale, child) => Transform.scale(scale: scale, alignment: Alignment.centerRight, child: child),
        child: Image.asset('assets/tide/bay.webp',
        fit: BoxFit.cover, alignment: Alignment.centerRight, excludeFromSemantics: true,
        color: tint, colorBlendMode: BlendMode.srcOver)));
  }
}

class BayPainter extends CustomPainter {
  final bool night;
  final int week;
  final double phase;
  final int hour;
  BayPainter(this.night, this.week, this.phase, {int? hour})
      : hour = hour ?? DateTime.now().hour;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final rise = math.sin(phase * math.pi);

    final sky = night
        ? [
            const Color(0xff102340),
            const Color(0xff305575),
            const Color(0xff986787)
          ]
        : hour < 9
            ? const [Color(0xffc9edea), Color(0xfffbecd2), Color(0xffffbf99)]
            : hour >= 17
                ? const [
                    Color(0xffc4d6f0),
                    Color(0xffffd8be),
                    Color(0xffffac78)
                  ]
                : [
                    const Color(0xffbfe8e8),
                    const Color(0xffffefd1),
                    const Color(0xffffc39e)
                  ];
    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: sky)
              .createShader(Offset.zero & size));
    final p = Paint()..strokeCap = StrokeCap.round;
    void fill(Path path, Color color) => c.drawPath(
        path,
        p
          ..style = PaintingStyle.fill
          ..color = color);
    void line(Path path, Color color, double stroke) => c.drawPath(
        path,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color);
    void dot(double x, double y, double r, Color color) => c.drawCircle(
        Offset(x, y),
        r,
        p
          ..style = PaintingStyle.fill
          ..color = color);
    const milk = Color(0xfffff7df);
    final unit = math.min(w / 354, h / 205);
    final sunX = w * .80;
    final sunY = h * .32 - rise * 5;
    for (var i = 3; i > 0; i--) {
      dot(sunX, sunY, (39 + i * 9) * unit, milk.withAlpha(36));
    }
    dot(sunX, sunY, 40 * unit, night ? milk : const Color(0xffffaa75));
    if (night) {
      dot(sunX - 12 * unit, sunY - 9 * unit, 34 * unit,
          const Color(0xff304968));
    }
    for (int i = 0; i < 15; i++) {
      final x = w * (.48 + ((i * 37) % 53) / 100);
      final y = h * (.06 + (i * 17 % 36) / 100);
      if (night || i % 3 == 0) {
        dot(x, y, (1 + i % 2 * .5) * unit, Colors.white.withAlpha(190));
      }
    }
    for (final pair in [
      (w * .55, h * .18),
      (w * .62, h * .12),
      (w * .93, h * .36)
    ]) {
      final (x, y) = pair;
      line(
          Path()
            ..moveTo(x - 6, y - 2)
            ..quadraticBezierTo(x - 2, y - 2, x, y + 1)
            ..quadraticBezierTo(x + 2, y - 3, x + 6, y - 4),
          night ? milk : const Color(0xff407778),
          1.55);
    }
    // Distant headlands and shifting tidal ribbons.
    fill(
        Path()
          ..moveTo(0, h * .78)
          ..quadraticBezierTo(w * .20, h * .64, w * .49, h * .75)
          ..cubicTo(w * .65, h * .77, w * .87, h * .48, w, h * .51)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        night ? const Color(0xff355777) : const Color(0xff8ec9bb));
    void wave(double y, double amp, double shift, Color color) {
      final path = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 3; x += 3) {
        path.lineTo(
            x, h * y + amp * math.sin(x / w * 6.28 + shift + rise * .55));
      }
      fill(
          path
            ..lineTo(w, h)
            ..close(),
          color);
    }

    wave(
        .75, 9, 2.7, night ? const Color(0xff1c4761) : const Color(0xff51afaa));
    wave(.84, 11, 1.2,
        night ? const Color(0xff0a354c) : const Color(0xff22888c));
    for (int i = 0; i < 31; i++) {
      final x = (w * (i * 47 % 103) / 103) + rise * 6;
      final y = h * (.80 + (i * 23 % 18) / 100);
      line(
          Path()
            ..moveTo(x, y)
            ..relativeLineTo(4 + i % 4 * 2, 0),
          milk.withAlpha(114),
          1.3);
    }
    c.save();
    c.translate(w * .745 + rise * 4, h * .59 - rise * 9);
    c.scale(unit * (.88 + week.clamp(0, 40) * .004));
    c.rotate(-.11 + rise * .06);
    // Tail follows the body with a short delay.
    c.save();
    c.translate(52, 3);
    c.rotate(.17 * math.sin(phase * math.pi * 2));
    fill(
        Path()
          ..moveTo(-11, 8)
          ..cubicTo(2, -2, -6, -28, -6, -32)
          ..quadraticBezierTo(11, -30, 13, -14)
          ..quadraticBezierTo(22, -27, 39, -22)
          ..quadraticBezierTo(30, -2, 15, -1)
          ..lineTo(-4, 16)
          ..close(),
        const Color(0xff205b72));
    c.restore();
    final body = Path()
      ..moveTo(-68, 1)
      ..cubicTo(-68, -27, -40, -45, -11, -35)
      ..cubicTo(15, -27, 19, -2, 58, -5)
      ..quadraticBezierTo(48, 34, -6, 37)
      ..cubicTo(-41, 40, -67, 28, -68, 1)
      ..close();
    c.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff438da0), Color(0xff194760)])
              .createShader(const Rect.fromLTWH(-60, -36, 118, 65)));
    c.save();
    c.clipPath(body);
    fill(
        Path()
          ..moveTo(-71, 5)
          ..quadraticBezierTo(-55, 19, -25, 15)
          ..quadraticBezierTo(25, 8, 60, 3)
          ..lineTo(55, 42)
          ..lineTo(-70, 43)
          ..close(),
        milk);
    for (int i = 0; i < 7; i++) {
      final x = -53.0 + 9 * i;
      line(
          Path()
            ..moveTo(x, 17)
            ..quadraticBezierTo(x + 1, 30, x + 9, 39),
          const Color(0xffefc798),
          1.5);
    }
    c.restore();
    line(
        Path()
          ..moveTo(-57, -14)
          ..quadraticBezierTo(-50, -26, -35, -29),
        Colors.white.withAlpha(100),
        3);
    dot(-42, -2, 3.8, const Color(0xff0d2a3a));
    dot(-43, -3, 1.3, Colors.white);
    c.drawOval(
        const Rect.fromLTWH(-39, 3, 13, 6), p..color = const Color(0xffffa590));
    line(
        Path()
          ..moveTo(-67, 7)
          ..quadraticBezierTo(-59, 13, -51, 8),
        const Color(0xff143445),
        1.8);
    fill(
        Path()
          ..moveTo(-9, 9)
          ..quadraticBezierTo(11, 9, 21, 27)
          ..quadraticBezierTo(-3, 32, -13, 16),
        const Color(0xff27667e));
    for (int i = 0; i < 3; i++) {
      final x = -21.0 + (i - 1) * 14;
      final y = -56.0 - (i == 1 ? 9 : 0) - rise * (i + 1) * 4;
      line(
          Path()
            ..moveTo(-21, -41)
            ..quadraticBezierTo(x, y - 5, x + (i - 1) * 4, y + 3),
          night ? const Color(0xffb0efec) : const Color(0xff439fa9),
          3);
      dot(x + (i - 1) * 9, y + 6, 2.1, Colors.white);
    }
    c.restore();
    wave(.925, 7, 4.9,
        night ? const Color(0xff0c293e) : const Color(0xff156c76));
    for (int i = 0; i < 7; i++) {
      final x = w * (.06 + i * .145);
      line(
          Path()
            ..moveTo(x, h - 8)
            ..relativeLineTo(8, 0),
          Colors.white.withAlpha(118),
          1.3);
    }
  }

  @override
  bool shouldRepaint(BayPainter old) =>
      hour != old.hour ||
      night != old.night ||
      week != old.week ||
      phase != old.phase;
}

class PageHeading extends StatelessWidget {
  final String title, caption;
  final Widget? action;
  const PageHeading(this.title, this.caption, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  color: context.inkPrimary,
                  letterSpacing: -.7)),
          const SizedBox(height: 3),
          Text(caption,
              style: TextStyle(fontSize: 13, color: context.inkSecondary)),
        ])),
        if (action != null) action!
      ]));
}
