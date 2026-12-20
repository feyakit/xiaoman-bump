import '../companion/dashboard.dart';
import '../medicine/medicine_screen.dart';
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

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int? preview;
  bool? dad;
  double drag = 0;
  static const shortcuts = [
    (
      Icons.touch_app_rounded,
      '数胎动',
      '/tools/kicks',
      Color(0xffcb5e49),
      Color(0xffffe6dc)
    ),
    (
      Icons.monitor_heart_outlined,
      '记宫缩',
      '/tools/contractions',
      Color(0xff117c73),
      Color(0xffd6f3ed)
    ),
    (
      Icons.monitor_weight_outlined,
      '记体征',
      '/tools/metrics',
      Color(0xff496baf),
      Color(0xffe2ebff)
    ),
    (
      Icons.local_dining_rounded,
      '能不能吃',
      '/food-guide',
      Color(0xff996415),
      Color(0xffffefcc)
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bumpAppProvider);
    final actions = ref.read(bumpAppProvider.notifier);
    final cfg = s.config;
    final now = DateTime.now();
    final actual = cfg.currentWeek;
    final week = preview ?? actual;
    final current = actual == week;
    final mark = PregnancyData.milestoneForWeek(week);
    final forDad = dad ?? cfg.role == 'dad';
    final next = s.upcoming;
    final due = DateFormat('M月d日').format(cfg.dueDate);
    final total = s.todayHabits.length;
    final done = s.todayHabits.values.where((e) => e).length;
    final kicks = s.kickSessions
        .where((e) => DateUtils.isSameDay(e.startTime, now))
        .fold(0, (n, k) => n + k.effectiveCount);
    void shift(int delta) {
      final target = (week + delta).clamp(0, 42);
      setState(() => preview = target == actual ? null : target);
    }

    final cards = HomeCards(s.personal);
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final ink = context.inkPrimary;
    return SafeArea(
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        narrow ? 14 : 20, 16, narrow ? 14 : 20, 32),
                    children: [
                      PageHeading(
                          '${now.hour < 11 ? '早安' : now.hour < 18 ? '午安' : '晚上好'}，${cfg.nickname}',
                          '${DateFormat('M月d日').format(now)}  星期${'一二三四五六日'[now.weekday - 1]}',
                          action:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                                tooltip: '首页布局',
                                onPressed: () =>
                                    cards.customize(context, actions),
                                icon: const Icon(Icons.tune_rounded)),
                            if (narrow)
                              TextButton(
                                  onPressed: () => context.push('/settings'),
                                  child: const Text('设置'))
                            else
                              TextButton.icon(
                                  onPressed: () => context.push('/settings'),
                                  icon: const Icon(CupertinoIcons.gear_alt,
                                      size: 19),
                                  label: const Text('设置'))
                          ])),
                      GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: (_) => drag = 0,
                          onHorizontalDragUpdate: (d) => drag += d.delta.dx,
                          onHorizontalDragEnd: (d) {
                            if (drag.abs() > 32 ||
                                d.velocity.pixelsPerSecond.dx.abs() > 350) {
                              shift(drag < 0 ? 1 : -1);
                            }
                          },
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  color: context.inkCard,
                                  borderRadius: BorderRadius.circular(28)),
                              child: Column(children: [
                                Bay(
                                    key: ValueKey(done == total),
                                    week: week,
                                    height: narrow ? 180 : 207,
                                    child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                            narrow ? 16 : 22,
                                            21,
                                            12,
                                            0),
                                        child: Align(
                                            alignment: Alignment.topLeft,
                                            child: AnimatedSwitcher(
                                                duration: motion(context, 260),
                                                transitionBuilder: (c, a) =>
                                                    FadeTransition(
                                                        opacity: a,
                                                        child: SlideTransition(
                                                            position: Tween(
                                                                    begin:
                                                                        const Offset(
                                                                            0,
                                                                            .08),
                                                                    end: Offset
                                                                        .zero)
                                                                .animate(a),
                                                            child: c)),
                                                child: Column(
                                                    key: ValueKey(week),
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                          current
                                                              ? '${week < 14 ? '孕早期' : week < 28 ? '孕中期' : '孕晚期'}  ·  第 ${cfg.gestationalDays} 天'
                                                              : '孕周预览',
                                                          style: TextStyle(
                                                              fontSize: 13,
                                                              color: ink,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600)),
                                                      const SizedBox(height: 5),
                                                      SizedBox(
                                                          width: narrow
                                                              ? 125
                                                              : 158,
                                                          child: FittedBox(
                                                              fit: BoxFit
                                                                  .scaleDown,
                                                              alignment: Alignment
                                                                  .centerLeft,
                                                              child: Text.rich(TextSpan(
                                                                  style: TextStyle(
                                                                      color:
                                                                          ink,
                                                                      fontSize:
                                                                          17,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700),
                                                                  children: [
                                                                    TextSpan(
                                                                        text:
                                                                            '$week',
                                                                        style: const TextStyle(
                                                                            fontSize:
                                                                                48,
                                                                            height:
                                                                                1.18,
                                                                            letterSpacing:
                                                                                -1.5)),
                                                                    const TextSpan(
                                                                        text:
                                                                            ' 周 '),
                                                                    if (current) ...[
                                                                      TextSpan(
                                                                          text:
                                                                              '${cfg.currentDayRemainder}',
                                                                          style:
                                                                              const TextStyle(fontSize: 30)),
                                                                      const TextSpan(
                                                                          text:
                                                                              ' 天')
                                                                    ]
                                                                  ])))),
                                                      const SizedBox(height: 5),
                                                      Text(
                                                          current
                                                              ? '距预产期还有 ${cfg.daysRemaining} 天'
                                                              : '预产期  $due',
                                                          style: TextStyle(
                                                              fontSize: 13,
                                                              color: ink,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500)),
                                                    ]))))),
                                Row(children: [
                                  IconButton(
                                      tooltip: '上一周',
                                      onPressed:
                                          week > 0 ? () => shift(-1) : null,
                                      icon: const Icon(
                                          CupertinoIcons.chevron_left,
                                          size: 17)),
                                  Expanded(
                                      child: Column(children: [
                                    TweenAnimationBuilder<double>(
                                        tween: Tween(
                                            begin: 0,
                                            end: current
                                                ? cfg.progress
                                                : (week / 40).clamp(0, 1)),
                                        duration: motion(context, 480),
                                        curve: Curves.easeOutCubic,
                                        builder: (_, v, c) =>
                                            LinearProgressIndicator(
                                                value: v,
                                                minHeight: 6,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                color: context.inkPillBg,
                                                backgroundColor:
                                                    context.inkChip)),
                                    const SizedBox(height: 5),
                                    Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('0 周',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: context.inkSecondary)),
                                          Text('40 周',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: context.inkSecondary))
                                        ])
                                  ])),
                                  IconButton(
                                      tooltip: '下一周',
                                      onPressed:
                                          week < 42 ? () => shift(1) : null,
                                      icon: const Icon(
                                          CupertinoIcons.chevron_right,
                                          size: 17)),
                                  Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: current
                                          ? Text('$due 预产',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: ink))
                                          : TextButton(
                                              onPressed: () => setState(
                                                  () => preview = null),
                                              child: const Text('回到本周'))),
                                ]),
                              ]))),
                      SizedBox(height: narrow ? 10 : 20),
                      FadeSlideIn(
                          delayMs: 60,
                          child: Row(children: [
                            for (final (icon, title, path, color, bg)
                                in shortcuts)
                              Expanded(
                                  child: SpringTap(
                                      onTap: () => context.push(path),
                                      child: Column(children: [
                                        Container(
                                            width: 52,
                                            height: 52,
                                            decoration: BoxDecoration(
                                                color: context.isDarkMode
                                                    ? color.withAlpha(66)
                                                    : bg,
                                                borderRadius:
                                                    BorderRadius.circular(18)),
                                            child: Icon(icon,
                                                color: context.isDarkMode
                                                    ? bg
                                                    : color,
                                                size: 26)),
                                        const SizedBox(height: 8),
                                        Text(title,
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: ink)),
                                      ])))
                          ])),
                      SizedBox(height: narrow ? 10 : 22),
                      ...cards.build({
                        '安排': [const Dashboard()],
                        '用药': [
                          const MedicineLink(),
                        ],
                        '产检': [
                          if (next != null) ...[
                            FadeSlideIn(
                                delayMs: 105,
                                child: GlassCard(
                                    onTap: () =>
                                        context.push('/checkups/${next.id}'),
                                    padding: const EdgeInsets.all(15),
                                    child: Row(children: [
                                      Container(
                                          width: 54,
                                          height: 60,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                              color: context.inkPeachTint,
                                              borderRadius:
                                                  BorderRadius.circular(15)),
                                          child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                    next.scheduledDate == null
                                                        ? '孕周'
                                                        : '${next.scheduledDate!.month} 月',
                                                    style: TextStyle(
                                                        color:
                                                            context.inkPrimary,
                                                        fontSize: 12)),
                                                Text(
                                                    '${next.scheduledDate?.day ?? next.weekNumber}',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 22,
                                                        color: context
                                                                .isDarkMode
                                                            ? AppColors.tickRead
                                                            : AppColors.ember)),
                                              ])),
                                      const SizedBox(width: 14),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(
                                                '下次产检   ·   孕 ${next.weekNumber} 周',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        context.inkSecondary)),
                                            const SizedBox(height: 4),
                                            Text(next.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                    color: ink))
                                          ])),
                                      Icon(CupertinoIcons.chevron_right,
                                          size: 17, color: context.inkSecondary)
                                    ]))),
                            const SizedBox(height: 14)
                          ],
                        ],
                        '发育': [
                          FadeSlideIn(
                              delayMs: 145,
                              child: GlassCard(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Row(children: [
                                      for (final (v, label) in [
                                        (false, '宝宝发育'),
                                        (true, '爸爸贴士')
                                      ])
                                        SpringTap(
                                            onTap: () =>
                                                setState(() => dad = v),
                                            child: Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 16,
                                                    top: 4,
                                                    bottom: 9),
                                                child: Text(label,
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: forDad == v
                                                            ? context.inkPillBg
                                                            : context.inkMuted,
                                                        fontSize: 15)))),
                                      const Spacer(),
                                      Text('$week 周',
                                          style: TextStyle(
                                              color: context.inkSecondary,
                                              fontSize: 12))
                                    ]),
                                    AnimatedSize(
                                        duration: motion(context, 220),
                                        alignment: Alignment.topCenter,
                                        child: AnimatedSwitcher(
                                            duration: motion(context, 220),
                                            child: Column(
                                                key: ValueKey((week, forDad)),
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (!forDad &&
                                                      week >= 4 &&
                                                      week <= 40)
                                                    Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(
                                                                bottom: 6),
                                                        child: Text(
                                                            '像${mark.sizeName}一样大  ·  ${mark.lengthText}  ·  ${mark.weightText}',
                                                            style: TextStyle(
                                                                fontSize: 13,
                                                                color: context
                                                                    .inkSecondary))),
                                                  Text(
                                                      week < 4 || week > 40
                                                          ? '发育资料覆盖孕 4 至 40 周。产检安排请与医生确认。'
                                                          : forDad
                                                              ? mark.dadTip
                                                              : mark.babyNote,
                                                      style: TextStyle(
                                                          height: 1.65,
                                                          color:
                                                              context.inkBody,
                                                          fontSize: 14)),
                                                ])))
                                  ]))),
                        ],
                        '清单': [
                          if (done > 0 || cards.hidden.contains('安排')) ...[
                            const SizedBox(height: 21),
                            Row(children: [
                              Expanded(
                                  child: SectionHeader(
                                      title: cards.hidden.contains('安排')
                                          ? '今日清单'
                                          : '已完成')),
                              Text('胎动 $kicks 次    $done/$total 项',
                                  style: TextStyle(color: context.inkSecondary))
                            ]),
                            const SizedBox(height: 10),
                            GlassCard(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 13, vertical: 5),
                                child: Column(children: [
                                  for (final e in s.todayHabits.entries.where(
                                      (e) =>
                                          e.value ||
                                          cards.hidden.contains('安排')))
                                    CheckboxListTile(
                                        contentPadding: EdgeInsets.zero,
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        checkboxShape: const CircleBorder(),
                                        value: e.value,
                                        onChanged: (_) =>
                                            actions.toggleHabit(e.key),
                                        title: Text(e.key,
                                            style: TextStyle(
                                                fontSize: 14,
                                                decoration: e.value
                                                    ? TextDecoration.lineThrough
                                                    : null)))
                                ])),
                          ],
                        ],
                        '心情': [
                          const SizedBox(height: 20),
                          const SectionHeader(title: '今天感觉如何？'),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, children: [
                            for (final mood in [
                              '状态不错',
                              '有点犯困',
                              '胎动活跃',
                              '腰酸背痛',
                              '胃口很好'
                            ])
                              FilterChip(
                                  label: Text(mood),
                                  selected: s.todayMoods.contains(mood),
                                  onSelected: (_) => actions.toggleMood(mood))
                          ]),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                              icon: const Icon(CupertinoIcons.pencil),
                              label: const Text('写孕期日记'),
                              onPressed: () =>
                                  context.push('/checklist-detail?tab=1'))
                        ],
                      }),
                    ]))));
  }
}
