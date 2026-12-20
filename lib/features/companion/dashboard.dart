import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/app_state.dart';
import '../../core/widgets/bump_card.dart';
import '../medicine/medicine.dart';
import 'hub.dart';

class HomeCards {
  static const names = ['用药', '安排', '产检', '发育', '清单', '心情'];
  final List<String> order, hidden;
  HomeCards(Map p)
      : order = List<String>.from(p['order'] ?? names),
        hidden = List<String>.from(p['hidden'] ?? []);
  List<Widget> build(Map<String, List<Widget>> cards) => [
        for (final name in order)
          if (!hidden.contains(name)) ...?cards[name]
      ];
  Future<void> customize(BuildContext context, BumpAppNotifier app) async {
    final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
            child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * .78,
                child: StatefulBuilder(
                    builder: (ctx, change) => Column(children: [
                          ListTile(
                              title: const Text('首页布局'),
                              subtitle: const Text('长按拖动排序，勾选要显示的卡片'),
                              trailing: TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('保存'))),
                          Expanded(
                              child: ReorderableListView(
                                  onReorder: (i, j) => change(() {
                                        order.insert(j > i ? j - 1 : j,
                                            order.removeAt(i));
                                      }),
                                  children: [
                                for (final name in order)
                                  CheckboxListTile(
                                      key: ValueKey(name),
                                      secondary:
                                          const Icon(Icons.drag_indicator),
                                      title: Text(name),
                                      value: !hidden.contains(name),
                                      onChanged: (v) => change(() {
                                            if (v == true) {
                                              hidden.remove(name);
                                            } else {
                                              hidden.add(name);
                                            }
                                          }))
                              ])),
                          TextButton(
                              onPressed: () => change(() {
                                    order
                                      ..clear()
                                      ..addAll(names);
                                    hidden.clear();
                                  }),
                              child: const Text('恢复默认布局'))
                        ])))));
    if (ok == true) await app.personal({'order': order, 'hidden': hidden});
  }
}

class Dashboard extends ConsumerWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bumpAppProvider), now = DateTime.now();
    final rows = s.medicine.on(now);
    final visits =
        s.checkups.where((e) => DateUtils.isSameDay(e.scheduledDate, now));
    final done = rows.where((e) => !e.pending).length +
        s.todayHabits.values.where((e) => e).length +
        visits.where((e) => e.isCompleted).length;
    final count = rows.length + s.todayHabits.length + visits.length;
    final last = DateTime.tryParse(s.personal['backupDate'] ?? '');
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GlassCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('今日安排',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
            Text('$done / $count 已处理'),
            IconButton(
                tooltip: '添加今日任务',
                onPressed: () async {
                  final text = await input(context, '添加今日任务');
                  if (text != null && context.mounted) {
                    await ref.read(bumpAppProvider.notifier).addHabit(text);
                  }
                },
                icon: const Icon(Icons.add))
          ]),
          TweenAnimationBuilder<double>(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 350),
              tween: Tween(begin: 0, end: count == 0 ? 0 : done / count),
              builder: (_, v, child) => LinearProgressIndicator(
                  value: v,
                  backgroundColor:
                      Theme.of(context).colorScheme.primary.withAlpha(25),
                  color: Theme.of(context).colorScheme.primary,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(8))),
          for (final a in visits)
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(a.title),
                leading: Icon(a.isCompleted ? Icons.check_circle : Icons.event),
                onTap: () => context.push('/checkups/${a.id}')),
          for (final e in s.todayHabits.entries.where((e) => !e.value))
            CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: false,
                title: Text(e.key),
                onChanged: (_) =>
                    ref.read(bumpAppProvider.notifier).toggleHabit(e.key)),
          if (s.personal['backupHint'] == true &&
              (last == null || dayDiff(now, last) >= 7))
            TextButton(
                onPressed: () => context.push('/settings'),
                child: const Text('建议导出一份新的加密备份')),
          Wrap(spacing: 6, children: [
            for (final (i, name) in ['本周回顾', '家庭', '育儿', '就诊'].indexed)
              ActionChip(
                  side: BorderSide.none,
                  backgroundColor:
                      Theme.of(context).colorScheme.primary.withAlpha(22),
                  shape: const StadiumBorder(),
                  label: Text(name),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => Hub(initial: i))))
          ])
        ])));
  }
}
