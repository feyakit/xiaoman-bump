import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../medicine/medicine.dart';
import 'agenda.dart';
import '../companion/hub.dart';

class AgendaRow extends StatelessWidget {
  final AgendaEntry entry;
  final bool privateLabel;
  const AgendaRow(this.entry, {super.key, this.privateLabel = false});
  @override
  Widget build(BuildContext context) {
    final pending = entry.status == '待确认';
    return InkWell(onTap: () => context.push(entry.route),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.inkHairline))),
        child: Row(children: [
          SizedBox(width: 65, child: Text(entry.visit ? '产检' : DateFormat('HH:mm').format(entry.time),
            style: TextStyle(fontSize: 16, color: context.inkPrimary))),
          Icon(entry.visit ? Icons.event_outlined : Icons.medication_outlined,
            size: 19, color: context.inkPillBg),
          const SizedBox(width: 8),
          Expanded(child: Text(privateLabel && !entry.visit ? '用药计划' : entry.title, maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(entry.status, style: TextStyle(fontSize: 13, color: pending && !context.isDarkMode
              ? const Color(0xff925218) : context.inkSecondary)),
        ])));
  }
}

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});
  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleState();
}

class _ScheduleState extends ConsumerState<ScheduleScreen> {
  DateTime? selected;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bumpAppProvider.select((s) => (medicine: s.medicine, checkups: s.checkups, today: s.todayDateKey)));
    final now = DateTime.now();
    final day = selected ?? dayOf(now);
    DateTime offset(int n) => DateTime(day.year, day.month, day.day + n);
    final entries = AgendaEntry.forDay(day, state.medicine, state.checkups);
    void choose(DateTime d) => setState(() => selected = DateUtils.isSameDay(d, now) ? null : d);
    return SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Expanded(child: Text('日程', style: AppType.serif(28, color: context.inkPrimary))),
          TextButton(onPressed: () => choose(now), child: const Text('今天')),
          IconButton(tooltip: '选择日期', icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final picked = await showDatePicker(context: context, initialDate: day,
                firstDate: DateTime(day.year - 20), lastDate: DateTime(day.year + 20));
              if (mounted && picked != null) choose(picked);
            }),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text(DateFormat('yyyy年M月').format(day), style: AppType.serif(19))),
          IconButton(tooltip: '上周', onPressed: () => choose(offset(-7)), icon: const Icon(Icons.chevron_left)),
          IconButton(tooltip: '下周', onPressed: () => choose(offset(7)), icon: const Icon(Icons.chevron_right)),
        ]),
        Row(children: [for (int i = 1; i <= 7; i++)
          Expanded(child: Semantics(selected: i == day.weekday, button: true,
            child: InkWell(onTap: () => choose(offset(i-day.weekday)),
              child: Column(children: [
                Text('一二三四五六日'[i-1]),
                const SizedBox(height: 8),
                CircleAvatar(radius: 17, backgroundColor: i == day.weekday ? context.inkPillBg : Colors.transparent,
                  foregroundColor: i == day.weekday ? context.inkPillFg : context.inkPrimary,
                  child: Text('${offset(i-day.weekday).day}', style: const TextStyle(fontSize: 14))),
              ]))))]),
        const SizedBox(height: 28),
        Text(DateFormat('M月d日').format(day), style: AppType.serif(18)),
        if (entries.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Text('当天没有用药或产检安排')),
        for (final entry in entries) AgendaRow(entry),
        const SizedBox(height: 26),
        FilledButton.icon(onPressed: () => context.push('/medicine?day=${day.toIso8601String()}'),
          icon: const Icon(Icons.medication_outlined), label: const Text('用药日程与药箱')),
        OutlinedButton(onPressed: () => context.push('/checkups'), child: const Text('管理产检计划')),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const Hub(initial: 1))),
          icon: const Icon(Icons.people_outline), label: const Text('家庭协作')),
        TextButton(onPressed: () => context.push('/checklist-detail?tab=1'), child: const Text('查看日记')),
      ]))));
  }
}
