import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/pregnancy_data.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bay.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/motion_widgets.dart';
import '../medicine/medicine.dart';
import 'stage_guide.dart';

/// 高呼吸感阶段导航式首页（大留白、强层级、绝不压图、每行单行极简文案）
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int? _previewWeek;
  bool? _showDadTip;
  double _dragDx = 0;

  void _shiftWeek(int delta, int currentDisplay, int actual) {
    final target = (currentDisplay + delta).clamp(0, 42);
    setState(() => _previewWeek = target == actual ? null : target);
  }

  String _greeting(int hour) {
    if (hour < 11) return '早安';
    if (hour < 18) return '午安';
    return '晚上好';
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bumpAppProvider);
    final cfg = s.config;
    final now = DateTime.now();
    final actual = cfg.currentWeek;
    final week = _previewWeek ?? actual;
    final isCurrent = week == actual;
    final stage = StageGuide.stageForWeek(week);
    final nextMilestone = StageGuide.nextMilestone(week);
    final mark = PregnancyData.milestoneForWeek(week);
    final forDad = _showDadTip ?? (cfg.role == 'dad');
    final nextCheckup = s.upcoming;
    final dueText = DateFormat('M月d日').format(cfg.dueDate);
    final displayDaysLeft =
        isCurrent ? cfg.daysRemaining : ((40 - week) * 7).clamp(0, 280);
    final pct =
        ((isCurrent ? cfg.progress : (week / 40.0).clamp(0.0, 1.0)) * 100)
            .round();

    final todayKicks = s.kickSessions
        .where((e) => DateUtils.isSameDay(e.startTime, now))
        .fold<int>(0, (n, k) => n + k.effectiveCount);

    final todayDoses = s.medicine.on(now);
    final takenDoses =
        todayDoses.where((d) => d.log?.status == DoseState.taken).length;
    final pendingDoses = todayDoses.where((d) => d.pending).length;

    int? daysUntilCheckup;
    if (nextCheckup?.scheduledDate != null) {
      final today = DateTime(now.year, now.month, now.day);
      final target = DateTime(
        nextCheckup!.scheduledDate!.year,
        nextCheckup.scheduledDate!.month,
        nextCheckup.scheduledDate!.day,
      );
      daysUntilCheckup = target.difference(today).inDays;
    }

    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 360;
    final gutter = narrow ? 16.0 : 22.0;
    final ink = context.inkPrimary;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(gutter, 18, gutter, 112),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 顶部极简报头 + 液态玻璃设置按钮
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_greeting(now.hour)}，${cfg.nickname}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: narrow ? 22 : 25,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            displayDaysLeft == 0
                                ? '已足月 · 随时准备迎接宝宝'
                                : '还有 $displayDaysLeft 天见面 · 预产期 $dueText',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: context.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiquidGlassButton(
                      label: '设置',
                      height: 40,
                      material: LiquidGlassMaterial.tinted,
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      onTap: () => context.push('/settings'),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // ① 阶段总览主卡（插画区叠加透明折射玻璃胶囊，绝不压图；下方纯白底保持高可读）
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) => _dragDx = 0,
                  onHorizontalDragUpdate: (d) => _dragDx += d.delta.dx,
                  onHorizontalDragEnd: (d) {
                    if (_dragDx.abs() > 32 ||
                        d.velocity.pixelsPerSecond.dx.abs() > 350) {
                      _shiftWeek(_dragDx < 0 ? 1 : -1, week, actual);
                    }
                  },
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.inkCard,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: context.inkHairline.withAlpha(150),
                        width: 0.7,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (context.isDarkMode
                                  ? Colors.black
                                  : AppColors.warmShadow)
                              .withAlpha(context.isDarkMode ? 45 : 14),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Bay(
                          week: week,
                          height: narrow ? 172 : 192,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                narrow ? 18 : 22, 20, 16, 0),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: AnimatedSwitcher(
                                duration: motion(context, 240),
                                child: Column(
                                  key: ValueKey(week),
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Clear refractive glass pill over the Bay whale art
                                    LiquidGlassSurface(
                                      radius: 999,
                                      blur: 14,
                                      material: LiquidGlassMaterial.clear,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 5),
                                      shadows: const [],
                                      child: Text(
                                        isCurrent
                                            ? '${stage.name} · ${stage.subtitle}'
                                            : '预览 · ${stage.name}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      width: narrow ? 145 : 185,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text.rich(
                                          TextSpan(
                                            style: TextStyle(
                                              color: ink,
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: '$week',
                                                style: const TextStyle(
                                                  fontSize: 48,
                                                  height: 1.1,
                                                  letterSpacing: -1.5,
                                                ),
                                              ),
                                              const TextSpan(text: ' 周 '),
                                              if (isCurrent) ...[
                                                TextSpan(
                                                  text:
                                                      '${cfg.currentDayRemainder}',
                                                  style: const TextStyle(
                                                      fontSize: 30),
                                                ),
                                                const TextSpan(text: ' 天'),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 下方纯白底：宝宝大小（单行不折行）+ 三段进度条 + 液态玻璃周切换
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (week >= 4 && week <= 40) ...[
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '像${mark.sizeName}  ·  ${mark.lengthText}  ·  ${mark.weightText}',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              _TrimesterBar(week: week),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  LiquidGlassButton(
                                    icon: CupertinoIcons.chevron_left,
                                    height: 40,
                                    material: LiquidGlassMaterial.tinted,
                                    semanticLabel: '上一周',
                                    onTap: week > 0
                                        ? () => _shiftWeek(-1, week, actual)
                                        : null,
                                  ),
                                  Expanded(
                                    child: Text(
                                      isCurrent
                                          ? '已完成 $pct%'
                                          : '预览第 $week 周（$pct%）',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: context.inkSecondary,
                                      ),
                                    ),
                                  ),
                                  if (!isCurrent) ...[
                                    LiquidGlassButton(
                                      label: '回本周',
                                      height: 40,
                                      material: LiquidGlassMaterial.tinted,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12),
                                      onTap: () =>
                                          setState(() => _previewWeek = null),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  LiquidGlassButton(
                                    icon: CupertinoIcons.chevron_right,
                                    height: 40,
                                    material: LiquidGlassMaterial.tinted,
                                    semanticLabel: '下一周',
                                    onTap: week < 42
                                        ? () => _shiftWeek(1, week, actual)
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ② 当前节点定位（告别密密麻麻 7 个圆点，只给清晰 1 张阶段指引卡）
                const SectionHeader(title: '孕期关键节点'),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delayMs: 50,
                  child: GlassCard(
                    onTap: () => context.go('/checkups'),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                nextMilestone != null
                                    ? '下一站：${nextMilestone.title}'
                                    : '已走完所有关键节点',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                            ),
                            if (nextMilestone != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: context.inkPeachSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '孕 ${nextMilestone.week} 周',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ember,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          StageGuide.summaryLine(week),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.6,
                            color: context.inkBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ③ 接下来要做什么（合为 1 张干净白卡，用细分隔线代替 3 层卡片堆叠，每行单行短句）
                const SectionHeader(title: '接下来要做什么'),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delayMs: 90,
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 6),
                    child: Column(
                      children: [
                        if (nextCheckup != null) ...[
                          _ActionRow(
                            title: nextCheckup.title,
                            subtitle: daysUntilCheckup != null &&
                                    daysUntilCheckup >= 0
                                ? (daysUntilCheckup == 0
                                    ? '今天产检 · 查看准备事项'
                                    : '$daysUntilCheckup 天后 · 孕 ${nextCheckup.weekNumber} 周产检')
                                : '孕 ${nextCheckup.weekNumber} 周重点产检',
                            trailing: '去查看',
                            accent: AppColors.ember,
                            onTap: () =>
                                context.push('/checkups/${nextCheckup.id}'),
                          ),
                          const Divider(height: 1),
                        ],
                        _ActionRow(
                          title: '用药提醒',
                          subtitle: todayDoses.isEmpty
                              ? '管理叶酸、钙片或铁剂计划'
                              : (pendingDoses == 0
                                  ? '今日 $takenDoses 次已全部服完'
                                  : '今日还有 $pendingDoses 次待服'),
                          trailing: todayDoses.isEmpty ? '去添加' : '去打卡',
                          accent: pendingDoses > 0
                              ? AppColors.alertRed
                              : AppColors.sageGreen,
                          onTap: () => context.push('/medicine'),
                        ),
                        const Divider(height: 1),
                        _ActionRow(
                          title: '数胎动',
                          subtitle: week >= 36
                              ? '今日 $todayKicks 次 · 临产期关注宫缩'
                              : '今日有效胎动 $todayKicks 次',
                          trailing: '开始',
                          accent: ink,
                          onTap: () => context.push('/tools/kicks'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ④ 本周宝宝与贴心建议（宽敞阅读排版 + 液态玻璃滑动透镜切换）
                FadeSlideIn(
                  delayMs: 130,
                  child: GlassCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: LiquidGlassTabs<bool>(
                                height: 36,
                                selected: forDad,
                                items: const [
                                  (false, '宝宝发育'),
                                  (true, '贴心建议'),
                                ],
                                onChanged: (v) =>
                                    setState(() => _showDadTip = v),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '第 $week 周',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: context.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          week < 4 || week > 40
                              ? stage.focusTip
                              : (forDad ? mark.dadTip : mark.babyNote),
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.75,
                            color: context.inkBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // 底部液态玻璃双胶囊（统一 48px 行高，间距 12px）
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        icon: Icons.local_dining_rounded,
                        label: '能不能吃',
                        height: 48,
                        expand: true,
                        material: LiquidGlassMaterial.tinted,
                        onTap: () => context.push('/food-guide'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LiquidGlassButton(
                        icon: CupertinoIcons.sparkles,
                        label: '问问 AI',
                        height: 48,
                        expand: true,
                        material: LiquidGlassMaterial.tinted,
                        tintColor: AppColors.inkPill,
                        foregroundColor: Colors.white,
                        onTap: () => context.push('/ai-assistant'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrimesterBar extends StatelessWidget {
  final int week;
  const _TrimesterBar({required this.week});

  @override
  Widget build(BuildContext context) {
    final segments = [
      ('孕早期', 0, 13),
      ('孕中期', 14, 27),
      ('孕晚期', 28, 40),
    ];

    return Row(
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(builder: (context) {
              final (label, start, end) = segments[i];
              final isCurrent = week >= start && (i == 2 ? true : week <= end);
              final fill = week < start
                  ? 0.0
                  : week >= end
                      ? 1.0
                      : ((week - start) / (end - start)).clamp(0.1, 1.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: fill,
                      minHeight: 7,
                      backgroundColor: context.inkChip,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isCurrent ? AppColors.ember : context.inkPillBg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent
                          ? AppColors.ember
                          : context.inkSecondary,
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String trailing;
  final Color accent;
  final VoidCallback onTap;

  const _ActionRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              trailing,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              CupertinoIcons.chevron_right,
              size: 14,
              color: context.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
