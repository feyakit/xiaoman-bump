import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/pregnancy_data.dart';
import '../../core/models/models.dart';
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
    final nextMilestone = StageGuide.nextMilestone(week, checkups: s.checkups);
    final linkedMilestoneCheckup = nextMilestone != null
        ? StageGuide.matchCheckup(nextMilestone, s.checkups)
        : null;
    final completedMilestones =
        StageGuide.completedCount(week, checkups: s.checkups);
    final showMilestoneFocusCard = nextMilestone != null &&
        StageGuide.isApproaching(nextMilestone, week, checkups: s.checkups);
    final mark = PregnancyData.milestoneForWeek(week);
    final forDad = _showDadTip ?? (cfg.role == 'dad');
    final nextCheckup = s.actionCheckup;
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
                  child: LiquidGlassSurface(
                    radius: 28,
                    blur: 20,
                    material: LiquidGlassMaterial.tinted,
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
                              // 轻巧关键节点进度入口（平时收在此处，点击展开完整 7 站进度抽屉）
                              InkWell(
                                onTap: () => _showMilestonesSheet(
                                    context, week, s.checkups),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: context.isDarkMode
                                        ? Colors.white.withAlpha(14)
                                        : AppColors.surfaceTint.withAlpha(180),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.flag_fill,
                                        size: 14,
                                        color: nextMilestone != null
                                            ? AppColors.ember
                                            : AppColors.sageGreen,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          nextMilestone != null
                                              ? '关键节点 $completedMilestones/${StageGuide.milestones.length} · 下一站：${nextMilestone.title}（孕 ${linkedMilestoneCheckup?.weekNumber ?? nextMilestone.week} 周）'
                                              : '全部 ${StageGuide.milestones.length} 站关键节点已完成',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: ink,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        CupertinoIcons.chevron_right,
                                        size: 13,
                                        color: context.inkMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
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

                // ② 临近关键节点动态提醒卡（仅距离关键节点 ≤ 2 周或待打卡时浮现，提前打卡自动切下一站，走完自动收起）
                if (showMilestoneFocusCard) ...[
                  const SizedBox(height: 24),
                  SectionHeader(
                    title: '近期关键节点',
                    actionLabel: '全部进度',
                    onAction: () =>
                        _showMilestonesSheet(context, week, s.checkups),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    delayMs: 50,
                    child: GlassCard(
                      onTap: () => linkedMilestoneCheckup != null
                          ? context.push('/checkups/${linkedMilestoneCheckup.id}')
                          : context.go('/checkups'),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '下一站：${nextMilestone.title}',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: context.inkPeachSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '孕 ${linkedMilestoneCheckup?.weekNumber ?? nextMilestone.week} 周',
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
                            StageGuide.summaryLine(week, checkups: s.checkups),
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
                ],

                const SizedBox(height: 28),

                // ③ 接下来要做什么（合为 1 张干净玻璃卡，自动识别逾期未打卡产检）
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
                            subtitle: daysUntilCheckup != null
                                ? (daysUntilCheckup < 0
                                    ? '已逾期 ${-daysUntilCheckup} 天 · 记得打卡或补录'
                                    : (daysUntilCheckup == 0
                                        ? '今天产检 · 查看准备事项'
                                        : '$daysUntilCheckup 天后 · 孕 ${nextCheckup.weekNumber} 周产检'))
                                : '孕 ${nextCheckup.weekNumber} 周重点产检',
                            trailing: daysUntilCheckup != null &&
                                    daysUntilCheckup < 0
                                ? '去补录'
                                : '去查看',
                            accent: daysUntilCheckup != null &&
                                    daysUntilCheckup < 0
                                ? AppColors.alertRed
                                : AppColors.ember,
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

  void _showMilestonesSheet(
    BuildContext context,
    int week,
    List<CheckupItem> checkups,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ctx.inkHairline,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '孕期 7 大关键节点',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: ctx.inkPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '已联动产检打卡',
                    style: TextStyle(
                      fontSize: 12,
                      color: ctx.inkSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.56,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: StageGuide.milestones.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final m = StageGuide.milestones[idx];
                    final linked = StageGuide.matchCheckup(m, checkups);
                    final st = StageGuide.statusFor(m, week, checkups: checkups);
                    final isDone = st == MilestoneStatus.done;
                    final isCurrent = st == MilestoneStatus.current;
                    final dateStr = linked?.scheduledDate != null
                        ? ' · ${DateFormat('M月d日').format(linked!.scheduledDate!)}'
                        : '';
                    return InkWell(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        if (linked != null) {
                          context.push('/checkups/${linked.id}');
                        } else {
                          context.go('/checkups');
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(
                          children: [
                            Icon(
                              isDone
                                  ? CupertinoIcons.checkmark_circle_fill
                                  : (isCurrent
                                      ? CupertinoIcons.flag_circle_fill
                                      : CupertinoIcons.circle),
                              size: 22,
                              color: isDone
                                  ? AppColors.sageGreen
                                  : (isCurrent
                                      ? AppColors.ember
                                      : ctx.inkMuted),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        m.title,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: ctx.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '孕 ${linked?.weekNumber ?? m.week} 周$dateStr',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: ctx.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    m.brief,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: ctx.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isDone
                                  ? (linked?.isCompleted == true ? '已打卡' : '已通过')
                                  : (isCurrent ? '近期重点' : '待到达'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDone
                                    ? AppColors.sageGreen
                                    : (isCurrent
                                        ? AppColors.ember
                                        : ctx.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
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
