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
import '../../core/widgets/motion_widgets.dart';
import '../medicine/medicine.dart';
import 'stage_guide.dart';

/// 阶段导航式首页：
/// 1) 我现在处于什么阶段（孕早/中/晚 + 精确孕周 + 三段进度条）
/// 2) 到了什么关键节点（40 周 7 大里程碑轴 + 一句话定位）
/// 3) 接下来要做什么（按孕周聚焦最多 3 项核心行动：产检 / 用药 / 胎动或宫缩）
/// 4) 本周宝宝发育 & 爸爸贴士 + 饮食速查/AI 轻量胶囊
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
    final mark = PregnancyData.milestoneForWeek(week);
    final forDad = _showDadTip ?? (cfg.role == 'dad');
    final nextCheckup = s.upcoming;
    final dueText = DateFormat('yyyy.MM.dd').format(cfg.dueDate);
    final displayDaysLeft =
        isCurrent ? cfg.daysRemaining : ((40 - week) * 7).clamp(0, 280);
    final pct = ((isCurrent ? cfg.progress : (week / 40.0).clamp(0.0, 1.0)) * 100)
        .round();

    final todayKicks = s.kickSessions
        .where((e) => DateUtils.isSameDay(e.startTime, now))
        .fold<int>(0, (n, k) => n + k.effectiveCount);

    // 用药今日汇总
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
    final gutter = narrow ? 14.0 : 20.0;
    final ink = context.inkPrimary;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // 顶部极简报头（仅保留单一设置入口，去掉多余工具按钮）
              PageHeading(
                '${_greeting(now.hour)}，${cfg.nickname}',
                '${DateFormat('M月d日').format(now)} · ${displayDaysLeft == 0 ? '已足月，随时迎新' : '距见面还有 $displayDaysLeft 天'}',
                action: narrow
                    ? TextButton(
                        onPressed: () => context.push('/settings'),
                        child: const Text('设置'),
                      )
                    : TextButton.icon(
                        onPressed: () => context.push('/settings'),
                        icon: const Icon(CupertinoIcons.gear_alt, size: 18),
                        label: const Text('设置'),
                      ),
              ),

              // ① 我现在处于什么阶段（Stage Hero Card）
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
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    children: [
                      Bay(
                        week: week,
                        height: narrow ? 176 : 196,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                              narrow ? 16 : 20, 18, 12, 0),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: AnimatedSwitcher(
                              duration: motion(context, 240),
                              child: Column(
                                key: ValueKey(week),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // 阶段定位胶囊
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: context.inkPillBg.withAlpha(24),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isCurrent
                                          ? '${stage.name} · ${stage.subtitle}'
                                          : '预览 · ${stage.name}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: narrow ? 140 : 176,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text.rich(
                                        TextSpan(
                                          style: TextStyle(
                                            color: ink,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: '$week',
                                              style: const TextStyle(
                                                fontSize: 44,
                                                height: 1.12,
                                                letterSpacing: -1.5,
                                              ),
                                            ),
                                            const TextSpan(text: ' 周 '),
                                            if (isCurrent) ...[
                                              TextSpan(
                                                text:
                                                    '${cfg.currentDayRemainder}',
                                                style: const TextStyle(
                                                    fontSize: 28),
                                              ),
                                              const TextSpan(text: ' 天'),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    week >= 4 && week <= 40
                                        ? '像${mark.sizeName}一样大 · ${mark.lengthText} · ${mark.weightText}'
                                        : '预产期 $dueText',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: ink.withAlpha(210),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // 三段式孕期阶段进度条（孕早 / 孕中 / 孕晚）
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Column(
                          children: [
                            _TrimesterBar(week: week),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                IconButton(
                                  tooltip: '上一周',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: week > 0
                                      ? () => _shiftWeek(-1, week, actual)
                                      : null,
                                  icon: const Icon(CupertinoIcons.chevron_left,
                                      size: 16),
                                ),
                                Expanded(
                                  child: Text(
                                    '孕期已完成 $pct% · 预产期 $dueText',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.inkSecondary,
                                    ),
                                  ),
                                ),
                                if (!isCurrent)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8),
                                    ),
                                    onPressed: () =>
                                        setState(() => _previewWeek = null),
                                    child: const Text('回本周',
                                        style: TextStyle(fontSize: 12)),
                                  ),
                                IconButton(
                                  tooltip: '下一周',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: week < 42
                                      ? () => _shiftWeek(1, week, actual)
                                      : null,
                                  icon: const Icon(CupertinoIcons.chevron_right,
                                      size: 16),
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

              const SizedBox(height: 18),

              // ② 到了什么关键节点（40 周里程碑轴）
              const SectionHeader(title: '孕期关键节点'),
              const SizedBox(height: 8),
              FadeSlideIn(
                delayMs: 50,
                child: GlassCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 66,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: StageGuide.milestones.length,
                          separatorBuilder: (_, __) => Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: Center(
                              child: Container(
                                width: 16,
                                height: 1.5,
                                color: context.inkHairline,
                              ),
                            ),
                          ),
                          itemBuilder: (_, idx) {
                            final m = StageGuide.milestones[idx];
                            final st = StageGuide.statusFor(m, week);
                            final isDone = st == MilestoneStatus.done;
                            final isNow = st == MilestoneStatus.current;
                            return GestureDetector(
                              onTap: () => context.go('/checkups'),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isNow
                                          ? AppColors.ember
                                          : isDone
                                              ? AppColors.sageGreen
                                              : context.inkChip,
                                    ),
                                    child: isDone
                                        ? const Icon(CupertinoIcons.check_mark,
                                            size: 13, color: Colors.white)
                                        : Text(
                                            '${m.week}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: isNow
                                                  ? Colors.white
                                                  : context.inkSecondary,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    m.title,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isNow
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isNow
                                          ? AppColors.ember
                                          : isDone
                                              ? ink
                                              : context.inkSecondary,
                                    ),
                                  ),
                                  Text(
                                    '${m.week}周',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: context.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: context.inkPeachTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          StageGuide.summaryLine(week),
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: ink,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // ③ 接下来要做什么（聚焦最多 3 件核心行动，不堆工具）
              const SectionHeader(title: '接下来要做什么'),
              const SizedBox(height: 8),
              FadeSlideIn(
                delayMs: 90,
                child: Column(
                  children: [
                    // 行动 1：下一次产检
                    if (nextCheckup != null) ...[
                      _ActionStepTile(
                        badge: daysUntilCheckup != null && daysUntilCheckup >= 0
                            ? (daysUntilCheckup == 0
                                ? '今天'
                                : '$daysUntilCheckup天后')
                            : '孕${nextCheckup.weekNumber}周',
                        badgeBg: context.inkPeachSoft,
                        badgeFg: AppColors.ember,
                        title: nextCheckup.title,
                        subtitle: nextCheckup.description.isNotEmpty
                            ? nextCheckup.description
                            : '点击查看产检准备指南与 B 超估重',
                        onTap: () => context.push('/checkups/${nextCheckup.id}'),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // 行动 2：用药提醒（无计划也能一键进入设置，同时保证测试可命中）
                    _ActionStepTile(
                      badge: todayDoses.isEmpty
                          ? '用药'
                          : (pendingDoses == 0 ? '已服完' : '待服$pendingDoses次'),
                      badgeBg: pendingDoses > 0
                          ? AppColors.alertSoft
                          : AppColors.sageSoft,
                      badgeFg: pendingDoses > 0
                          ? AppColors.alertRed
                          : AppColors.sageGreen,
                      title: '用药提醒',
                      subtitle: todayDoses.isEmpty
                          ? '添加叶酸、钙片或铁剂计划，到点温和提醒'
                          : '今日已完成 $takenDoses / ${todayDoses.length} 次服药打卡',
                      onTap: () => context.push('/medicine'),
                    ),
                    const SizedBox(height: 10),

                    // 行动 3：数胎动（≥36 周同步提示宫缩计时）
                    _ActionStepTile(
                      badge: week >= 28 ? '重点' : '日常',
                      badgeBg: context.inkChip,
                      badgeFg: ink,
                      title: '数胎动',
                      subtitle: week >= 36
                          ? '今日有效胎动 $todayKicks 次 · 临产期如规律阵痛请去「记录」用宫缩计时'
                          : '今日有效胎动 $todayKicks 次 · 建议孕 28 周起每天固定时段计数',
                      onTap: () => context.push('/tools/kicks'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // ④ 本周宝宝与妈妈变化（精简双切）
              FadeSlideIn(
                delayMs: 130,
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          for (final (v, label) in [
                            (false, '宝宝发育'),
                            (true, '贴心建议'),
                          ])
                            SpringTap(
                              onTap: () => setState(() => _showDadTip = v),
                              child: Padding(
                                padding: const EdgeInsets.only(
                                    right: 16, top: 2, bottom: 8),
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: forDad == v
                                        ? ink
                                        : context.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                          const Spacer(),
                          Text(
                            '第 $week 周',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        week < 4 || week > 40
                            ? stage.focusTip
                            : (forDad ? mark.dadTip : mark.babyNote),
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

              const SizedBox(height: 14),

              // 底部轻量双胶囊（饭前查能不能吃 + 随时问 AI）
              Row(
                children: [
                  Expanded(
                    child: _QuickCapsule(
                      icon: Icons.local_dining_rounded,
                      label: '能不能吃',
                      onTap: () => context.push('/food-guide'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickCapsule(
                      icon: CupertinoIcons.sparkles,
                      label: '问问 AI 助手',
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
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Builder(builder: (context) {
              final (label, start, end) = segments[i];
              final isCurrent = week >= start && (i == 2 ? true : week <= end);
              final fill = week < start
                  ? 0.0
                  : week >= end
                      ? 1.0
                      : ((week - start) / (end - start)).clamp(0.08, 1.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: fill,
                      minHeight: 6,
                      backgroundColor: context.inkChip,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isCurrent ? AppColors.ember : context.inkPillBg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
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

class _ActionStepTile extends StatelessWidget {
  final String badge;
  final Color badgeBg;
  final Color badgeFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionStepTile({
    required this.badge,
    required this.badgeBg,
    required this.badgeFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 52),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: badgeFg,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: context.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            CupertinoIcons.chevron_right,
            size: 16,
            color: context.inkMuted,
          ),
        ],
      ),
    );
  }
}

class _QuickCapsule extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickCapsule({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: context.inkCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: context.inkHairline, width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: context.inkPrimary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.inkPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
