import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import 'stage_guide.dart';
import '../../core/widgets/motion_widgets.dart';

class TideCover extends StatelessWidget {
  final PregnancyConfig config;
  const TideCover(this.config, {super.key});

  @override
  Widget build(BuildContext context) {
    final week = config.currentWeek;
    final dark = context.isDarkMode;
    final hour = DateTime.now().hour;
    final tint = dark ? const Color(0xcc061d31)
        : hour < 6 || hour >= 20 ? const Color(0x20395692)
        : hour >= 17 ? const Color(0x24ff965d)
        : hour < 11 ? const Color(0x0fffdf98) : Colors.transparent;
    return Stack(children: [
      Positioned.fill(child: ClipRect(child: TweenAnimationBuilder<double>(
        key: ValueKey(week), duration: motion(context, 1400),
        tween: Tween(begin: 1.035, end: 1), curve: Curves.easeOutCubic,
        builder: (_, scale, child) => Transform.scale(scale: scale, alignment: Alignment.centerRight, child: child),
        child: Image.asset('assets/tide/bay.webp',
        fit: BoxFit.cover, alignment: Alignment.centerRight, excludeFromSemantics: true,
        color: tint, colorBlendMode: BlendMode.srcOver)))),
      Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          stops: const [0,.14,.82,1], colors: [
            context.inkCanvas,context.inkCanvas.withAlpha(0),
            context.inkCanvas.withAlpha(0),context.inkCanvas])))),
      Padding(padding: const EdgeInsets.fromLTRB(22, 18, 0, 0),
        child: FractionallySizedBox(widthFactor: .61, child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(StageGuide.stageForWeek(week).name, style: TextStyle(color: context.inkPrimary)),
            FittedBox(fit: BoxFit.scaleDown, child: Text.rich(TextSpan(
              style: TextStyle(fontSize: 22,color: context.inkPrimary),
              children: [
                TextSpan(text: '$week', style: const TextStyle(fontSize: 66,fontFamily: 'serif')),
                const TextSpan(text: ' 周 '),
                TextSpan(text: '${config.currentDayRemainder}',style: const TextStyle(fontSize: 56,fontFamily: 'serif')),
                const TextSpan(text: ' 天'),
              ]))),
            const SizedBox(height: 6),
            Text(config.daysRemaining > 0 ? '距预产期还有 ${config.daysRemaining} 天'
                : '预产期 ${DateFormat("M月d日").format(config.dueDate)}',
              style: TextStyle(color: context.inkPrimary, fontWeight: FontWeight.w500)),
            const SizedBox(height: 94),
          ]))),
    ]);
  }
}
