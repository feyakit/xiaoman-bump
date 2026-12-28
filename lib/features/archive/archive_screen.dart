import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({super.key});
  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveState();
}

class _ArchiveState extends ConsumerState<ArchiveScreen> {
  String query = '';
  int filter = 0;

  @override
  Widget build(BuildContext context) {
    final visits = ref.watch(bumpAppProvider.select((s) => s.checkups));
    final rows = visits.where((v) {
      if (filter == 1 && v.reportImagePaths.isEmpty) return false;
      if (filter == 2 && !v.isCompleted) return false;
      return [v.title, v.note ?? '', v.description].join(' ').toLowerCase().contains(query);
    }).toList()..sort((a,b) => (b.scheduledDate?.millisecondsSinceEpoch ?? 0)
      .compareTo(a.scheduledDate?.millisecondsSinceEpoch ?? 0));
    String month(DateTime? d) => d == null ? '日期待定' : DateFormat('yyyy年M月').format(d);
    return SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Expanded(child: Text('档案', style: AppType.serif(28, color: context.inkPrimary))),
          TextButton(onPressed: () => context.push('/checkups'), child: const Text('产检计划')),
        ]),
        const SizedBox(height: 16),
        TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: '搜索产检项目或备注'),
          onChanged: (v) => setState(() => query = v.trim().toLowerCase())),
        const SizedBox(height: 12),
        SoftSegmentedSwitch<int>(items: const [(0,'全部'),(1,'有报告'),(2,'已完成')],
          selected: filter, onChanged: (v) => setState(() => filter = v)),
        if (rows.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 28),
          child: Text('没有匹配的档案。打开产检项目可添加照片或 PDF。')),
        for (var i=0; i<rows.length; i++) ...[
          if (i == 0 || month(rows[i].scheduledDate) != month(rows[i-1].scheduledDate))
            Padding(padding: const EdgeInsets.only(top: 24,bottom: 8),
              child: Text(month(rows[i].scheduledDate), style: AppType.serif(17))),
          ListTile(contentPadding: EdgeInsets.zero,
            leading: Icon(rows[i].reportImagePaths.isEmpty ? Icons.event_outlined : Icons.description_outlined),
            title: Text(rows[i].title),
            subtitle: Text('孕 ${rows[i].weekNumber} 周 · ${rows[i].isCompleted ? "已完成" : "待确认"} · ${rows[i].reportImagePaths.length} 张报告'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/checkups/${rows[i].id}')),
          const Divider(height: 1),
        ],
      ]))));
  }
}
