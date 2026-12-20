part of 'medicine_screen.dart';

class MedicineLink extends ConsumerWidget {
  const MedicineLink({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(bumpAppProvider.select((s) => s.todayDateKey));
    final box = ref.watch(bumpAppProvider.select((s) => s.medicine));
    final rows = box.on(DateTime.now());
    final remaining = rows.where((e) => e.pending);
    final low = box.plans.where((m) => m.enabled && m.lowStock).length;
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GlassCard(
            onTap: () => context.push('/medicine'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                      color: context.inkChip,
                      borderRadius: BorderRadius.circular(15)),
                  child: Icon(Icons.medication_outlined,
                      color: context.inkPillBg)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(box.plans.isEmpty ? '用药提醒' : '今日用药',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 3),
                    Text(
                        box.plans.isEmpty
                            ? '添加药品或营养补充剂'
                            : rows.isEmpty
                                ? '今天没有安排'
                                : remaining.isEmpty
                                    ? '今天的计划已记录'
                                    : '${_time(remaining.first.due)}  ·  ${remaining.length} 次待确认',
                        style: TextStyle(
                            color: context.inkSecondary, fontSize: 13))
                  ])),
              if (box.plans.any((p) => p.enabled))
                ValueListenableBuilder(
                    valueListenable: Reminders.status,
                    builder: (_, msg, child) =>
                        msg.startsWith('已排程') || msg.startsWith('通知已开启')
                            ? const SizedBox.shrink()
                            : Tooltip(
                                message: msg,
                                child: Icon(
                                    msg.startsWith('非精确')
                                        ? Icons.schedule_outlined
                                        : Icons.notifications_off_outlined,
                                    color: msg.startsWith('非精确')
                                        ? AppColors.wheatGold
                                        : AppColors.ember))),
              if (low > 0)
                Text('$low 项库存少',
                    style:
                        const TextStyle(color: AppColors.ember, fontSize: 12)),
              Icon(
                  box.plans.isEmpty
                      ? Icons.add_circle_outline
                      : Icons.chevron_right_rounded,
                  color: context.inkPillBg)
            ])));
  }
}
