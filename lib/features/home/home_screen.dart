import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/pregnancy_data.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../schedule/agenda.dart';
import '../companion/hub.dart';
import '../schedule/schedule_screen.dart';
import 'stage_guide.dart';
import 'tide_cover.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bumpAppProvider.select((state) => (
      config: state.config, checkups: state.checkups, medicine: state.medicine,
      upcoming: state.upcoming, overdueCheckup: state.overdueCheckup,
      tasks: state.checklist.where((e) => e.category == 'dad' && !e.isChecked).length,
      today: state.todayDateKey,
    )));
    final cfg = s.config;
    final week = cfg.currentWeek;
    final entries = AgendaEntry.forDay(DateTime.now(), s.medicine, s.checkups);
    final next = s.upcoming;
    final missed = s.overdueCheckup;
    final title = AppType.serif(20, color: context.inkPrimary, weight: FontWeight.w600);
    return SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(20,8,10,0), child: Row(children: [
            Icon(Icons.waves_rounded, color: context.inkPillBg),
            const SizedBox(width: 8),
            Expanded(child: Text('小满孕记', style: title)),
            TextButton(onPressed: () => context.push('/settings'), child: const Text('设置')),
          ])),
          TideCover(cfg),
          Padding(padding: const EdgeInsets.fromLTRB(20,4,20,24), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text('今日安排', style: title)),
                TextButton(onPressed: () => context.go('/schedule'), child: const Text('全部 ›')),
              ]),
              if (cfg.role == 'dad')
                ListTile(contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.people_outline),
                  title: Text(s.tasks == 0 ? '家庭协作' : '家庭协作 · ${s.tasks} 项待办'),
                  subtitle: const Text('查看共享日记与陪伴任务'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const Hub(initial: 1)))),
              if (entries.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('今天没有用药或产检安排')),
              for (final entry in entries.take(3)) AgendaRow(entry, privateLabel: true),
              if (entries.length > 3) TextButton(onPressed: () => context.go('/schedule'),
                child: Text('另有 ${entries.length - 3} 项安排')),
              const SizedBox(height: 16),
              if (missed != null) ListTile(contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history, color: AppColors.wheatGold),
                title: Text(missed.title), subtitle: const Text('已过计划日期，待核对'),
                onTap: () => context.push('/checkups/${missed.id}')),
              Material(color: context.inkChip, borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  title: Text(next == null ? '查看产检计划' : '下次产检 · ${next.scheduledDate == null ? "日期待定" : DateFormat("M月d日").format(next.scheduledDate!)}'),
                  subtitle: next == null ? null : Text(next.title),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(next == null ? '/checkups' : '/checkups/${next.id}'))),
              const SizedBox(height: 12),
              ListTile(contentPadding: EdgeInsets.zero, title: Text('本周宝宝', style: title),
                subtitle: week >= 4 && week <= 40 ? Text('大小像${PregnancyData.milestoneForWeek(week).sizeName}') : null,
                trailing: const Icon(Icons.chevron_right), onTap: () => _growth(week, cfg.role == 'dad')),
              ListTile(contentPadding: EdgeInsets.zero, title: const Text('孕期关键节点'),
                trailing: Text('已确认 ${StageGuide.completedCount(week, checkups: s.checkups)} / 7 ›'),
                onTap: () => _showMilestonesSheet(context, week, s.checkups)),
              const Divider(),
              Wrap(alignment: WrapAlignment.spaceBetween, children: [
                for (final item in const [('用药提醒','/medicine'),('数胎动','/tools/kicks'),
                  ('能不能吃','/food-guide'),('问问 AI','/ai-assistant')])
                  TextButton(onPressed: () => context.push(item.$2),child: Text(item.$1)),
              ]),
            ])),
        ])))));
  }

  void _growth(int actual, bool dad) {
    var week = actual;
    showModalBottomSheet<void>(context: context, isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (context, update) {
        final m = PregnancyData.milestoneForWeek(week);
        return SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min,children: [
            Row(children: [
              IconButton(tooltip: '上一周', onPressed: week > 0 ? () => update(() => week--) : null,
                icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text('${week == actual ? "本周" : "预览"} · 孕 $week 周',textAlign: TextAlign.center)),
              IconButton(tooltip: '下一周', onPressed: week < 42 ? () => update(() => week++) : null,
                icon: const Icon(Icons.chevron_right)),
            ]),
            if (week >= 4 && week <= 40) ...[
              Text('${m.sizeName} · ${m.lengthText} · ${m.weightText}'),
              const SizedBox(height: 14),
              Text(dad ? m.dadTip : m.babyNote, style: const TextStyle(height: 1.7)),
              TextButton(onPressed: () => update(() => dad = !dad), child: Text(dad ? '宝宝发育' : '陪伴建议')),
            ] else Text(StageGuide.stageForWeek(week).name),
            if (week != actual) TextButton(onPressed: () => update(() => week = actual),child: const Text('回本周')),
          ])));
      }));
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
                          context.push('/checkups');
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
                                  Wrap(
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
                                  : (st == MilestoneStatus.unconfirmed ? '待核对' : isCurrent ? '近期重点' : '待到达'),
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
