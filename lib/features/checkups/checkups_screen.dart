import '../../core/widgets/bay.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

class CheckupsScreen extends ConsumerStatefulWidget {
  const CheckupsScreen({super.key});

  @override
  ConsumerState<CheckupsScreen> createState() => _CheckupsState();
}

class _CheckupsState extends ConsumerState<CheckupsScreen> {
  int filter = 0;
  Future<void> _showAddCheckup(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final weekCtrl = TextEditingController(
      text: ref.read(bumpAppProvider).config.currentWeek.toString(),
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('新增产检日程',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(
              controller: weekCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '孕周（0–42）'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: '产检项目名称（如：复查 B 超）'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: '注意事项 / 说明'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  final week = int.tryParse(weekCtrl.text.trim());
                  if (week == null || week < 0 || week > 42) return;
                  final lmp = ref.read(bumpAppProvider).config.effectiveLmpDate;
                  final item = CheckupItem(
                    id: const Uuid().v4(),
                    weekNumber: week,
                    title: titleCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    scheduledDate:
                        DateTime(lmp.year, lmp.month, lmp.day + week * 7),
                  );
                  await ref.read(bumpAppProvider.notifier).addCheckup(item);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('添加到时间轴'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bumpAppProvider);
    final next = s.upcoming;
    final done = s.checkups.where((e) => e.isCompleted).length;
    final rows = s.checkups
        .where((e) => filter == 0 || e.isCompleted == (filter == 2))
        .toList();
    return SafeArea(
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 112),
                    children: [
                      PageHeading('产检日程', '已完成 $done / ${s.checkups.length} 项',
                          action: IconButton.filled(
                              onPressed: () => _showAddCheckup(context, ref),
                              tooltip: '新增产检',
                              icon: const Icon(Icons.add_rounded))),
                      if (next != null) ...[
                        SpringTap(
                            onTap: () => context.push('/checkups/${next.id}'),
                            child: Bay(
                                week: next.weekNumber,
                                height: 174,
                                child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                        widthFactor: .52,
                                        child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                17, 0, 0, 38),
                                            child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                      '下一次  ·  孕 ${next.weekNumber} 周',
                                                      style: const TextStyle(
                                                          fontSize: 13)),
                                                  const SizedBox(height: 5),
                                                  Text(
                                                      next.scheduledDate == null
                                                          ? '待定'
                                                          : DateFormat('M月d日')
                                                              .format(next
                                                                  .scheduledDate!),
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 24)),
                                                  const SizedBox(height: 4),
                                                  Text(next.title,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 13))
                                                ])))))),
                        const SizedBox(height: 16)
                      ],
                      SoftSegmentedSwitch<int>(
                          items: const [(0, '全部'), (1, '待完成'), (2, '已完成')],
                          selected: filter,
                          onChanged: (v) => setState(() => filter = v)),
                      const SizedBox(height: 18),
                      if (rows.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(26),
                            child: Center(child: Text('这里还没有日程'))),
                      for (final (i, item) in rows.indexed)
                        FadeSlideIn(
                            key: ValueKey((filter, item.id)),
                            delayMs: 40 * i.clamp(0, 4),
                            child: IntrinsicHeight(
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                  SizedBox(
                                      width: 46,
                                      child: Column(children: [
                                        const SizedBox(height: 9),
                                        Icon(
                                            item.isCompleted
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .radio_button_checked_rounded,
                                            size: 18,
                                            color: item.isCompleted
                                                ? AppColors.sageGreen
                                                : item == next
                                                    ? AppColors.ember
                                                    : context.inkMuted),
                                        const SizedBox(height: 3),
                                        Text('${item.weekNumber}周',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: context.inkSecondary)),
                                        if (i < rows.length - 1)
                                          Expanded(
                                              child: VerticalDivider(
                                                  color: context.inkHairline,
                                                  thickness: 2,
                                                  indent: 5))
                                      ])),
                                  Expanded(
                                      child: Padding(
                                          padding: const EdgeInsets.only(
                                              left: 6, bottom: 12),
                                          child: GlassCard(
                                              padding: const EdgeInsets.all(16),
                                              onTap: () => context
                                                  .push('/checkups/${item.id}'),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(children: [
                                                      Expanded(
                                                          child: Text(
                                                              item.title,
                                                              style: const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  fontSize:
                                                                      15))),
                                                      const Icon(
                                                          CupertinoIcons
                                                              .chevron_right,
                                                          size: 15)
                                                    ]),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                        '${item.scheduledDate == null ? '日期待定' : DateFormat('MM.dd').format(item.scheduledDate!)}   ·   ${item.isCompleted ? '已完成' : '待完成'}${item.reportImagePaths.isEmpty ? '' : '   ·   ${item.reportImagePaths.length} 张报告'}',
                                                        style: TextStyle(
                                                            fontSize: 12,
                                                            color: context
                                                                .inkSecondary)),
                                                    if (item
                                                        .description.isNotEmpty)
                                                      Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .only(top: 7),
                                                          child: Text(
                                                              item.description,
                                                              maxLines: 2,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                  fontSize: 13,
                                                                  color: context
                                                                      .inkBody)))
                                                  ]))))
                                ])))
                    ]))));
  }
}
