import '../../core/services/media_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';

const labKey = 'tide.labs.v1';
typedef SeriesKey = (String, String, String);

class Lab {
  final String id, name, unit, method, value, reference;
  final DateTime date;
  const Lab(this.id, this.name, this.unit, this.method, this.value, this.reference, this.date);

  SeriesKey get series => (name,unit,method);
  Map<String,dynamic> toJson() => {
    'id': id, 'name': name, 'unit': unit, 'method': method,
    'value': value, 'reference': reference, 'date': date.toIso8601String(),
  };

  static List<Lab> read(Map<String,dynamic> personal) {
    final data = personal[labKey];
    if (data is! List) return [];
    final result = <Lab>[];
    for (final row in data.whereType<Map>()) {
      if (['id','name','unit','method','value','reference','date'].any((k) => row[k] is! String)) continue;
      final date = DateTime.tryParse(row['date']);
      if (date == null) continue;
      result.add(Lab(row['id'], row['name'], row['unit'], row['method'], row['value'], row['reference'], date));
    }
    return result..sort((a,b) => b.date.compareTo(a.date));
  }

  static double? numeric(String value) {
    if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value)) return null;
    final n = double.tryParse(value);
    return n != null && n.isFinite ? n : null;
  }
}

const labNames = ['HCG','孕酮','雌二醇','头臀长','双顶径'];

List<Lab> labDrafts(String answer, DateTime at) {
  final drafts = <String,Lab>{};
  final ambiguous = <String>{};
  for (final line in answer.split('\n')) {
    final parts = line.split('|').map((v) => v.trim()).toList();
    if (parts.length != 4 || parts.first != '指标') continue;
    final name = parts[1], value = parts[2], unit = parts[3];
    if (!labNames.contains(name) ||
        !RegExp(r'^[<>=≤≥]?\d{1,12}(?:\.\d{1,10})?$').hasMatch(value) ||
        !RegExp(r'^[A-Za-zµμ%/0-9.·^²³]{1,24}$').hasMatch(unit)) {
      continue;
    }
    if (drafts.containsKey(name)) ambiguous.add(name);
    drafts[name] = Lab(const Uuid().v4(),name,unit,'',value,'',at);
  }
  return drafts.values.where((d) => !ambiguous.contains(d.name)).toList();
}

Future<void> reviewLab(BuildContext context, WidgetRef ref, Lab draft, String path) async {
  final entry = await showModalBottomSheet<Lab>(context: context,
    isScrollControlled: true, useSafeArea: true, builder: (_) => _Editor(draft, path: path));
  if (entry == null || !context.mounted) return;
  final data = Lab.read(ref.read(bumpAppProvider).personal);
  if (data.any((l) => l.series == entry.series && l.date == entry.date && l.value == entry.value)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('这条结果已经保存过了')));
    return;
  }
  await ref.read(bumpAppProvider.notifier).personal({labKey: [
    entry.toJson(), for (final l in data) l.toJson(),
  ]});
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存至档案中的检查指标')));
  }
}

class LabsScreen extends ConsumerWidget {
  const LabsScreen({super.key});

  Future<void> _change(BuildContext context, WidgetRef ref, [Lab? old]) async {
    final entry = await showModalBottomSheet<Lab>(context: context,
      isScrollControlled: true, useSafeArea: true, builder: (_) => _Editor(old));
    if (entry == null || !context.mounted) return;
    final data = Lab.read(ref.read(bumpAppProvider).personal);
    await ref.read(bumpAppProvider.notifier).personal({labKey: [
      entry.toJson(), for (final l in data) if (l.id != entry.id) l.toJson(),
    ]});
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Lab row) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('删除这条指标记录？'),
      content: Text('${row.name}  ${row.value} ${row.unit}，原始报告会保留。'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('删除')),
      ]));
    if (ok != true || !context.mounted) return;
    final data = Lab.read(ref.read(bumpAppProvider).personal);
    await ref.read(bumpAppProvider.notifier).personal({labKey: [
      for (final l in data) if (l.id != row.id) l.toJson(),
    ]});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labs = Lab.read(ref.watch(bumpAppProvider.select((s) => s.personal)));
    final groups = <SeriesKey,List<Lab>>{};
    for (final row in labs) {
      (groups[row.series] ??= []).add(row);
    }
    return Scaffold(appBar: AppBar(title: const Text('检查指标')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        FilledButton.icon(onPressed: () => _change(context,ref),
          icon: const Icon(Icons.add), label: const Text('录入检查结果')),
        const SizedBox(height: 16),
        const Text('仅保存在本机和加密备份中。项目、单位和检测方法相同才会合并展示。请以原报告为准。'),
        if (labs.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 28),
          child: Text('可以记录 HCG、孕酮或超声测量值。请按报告填写，保留原单位。')),
        for (final group in groups.values) ...[
          const SizedBox(height: 26),
          Text('${group.first.name} · ${group.first.unit}', style: AppType.serif(21)),
          Text(group.first.method.isEmpty ? '检测方法未注明，暂不绘制趋势' : group.first.method),
          if (group.length > 1 && group.first.method.isNotEmpty &&
              group.every((l) => Lab.numeric(l.value) != null) &&
              group.map((l) => l.date).toSet().length == group.length)
            _Trend(group.reversed.toList()),
          for (final row in group)
            ListTile(contentPadding: EdgeInsets.zero, title: Text('${row.value} ${row.unit}'),
              subtitle: Text([DateFormat('yyyy.MM.dd HH:mm').format(row.date),
                if (row.reference.isNotEmpty) '参考范围 ${row.reference}'].join(' · ')),
              onTap: () => _change(context,ref,row),
              trailing: IconButton(tooltip: '删除记录', icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context,ref,row))),
          const Divider(),
        ],
      ]));
  }
}

class _Trend extends StatelessWidget {
  final List<Lab> rows;
  const _Trend(this.rows);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(children: [
      Row(children: [
        for (final row in [rows.first, rows.last])
          Expanded(child: Text(
            '${DateFormat('MM.dd HH:mm').format(row.date)}\n${row.value} ${row.unit}',
            textAlign: row == rows.first ? TextAlign.start : TextAlign.end,
            style: TextStyle(fontSize: 13, height: 1.5, color: context.inkSecondary))),
      ]),
      const SizedBox(height: 12),
      SizedBox(height: 110, child: LineChart(LineChartData(
      lineTouchData: const LineTouchData(enabled: false),
      titlesData: const FlTitlesData(show: false), borderData: FlBorderData(show: false),
      gridData: const FlGridData(show: false),
      lineBarsData: [LineChartBarData(color: context.inkPillBg, barWidth: 2,
        spots: [for (final l in rows) FlSpot(l.date.difference(rows.first.date).inMilliseconds.toDouble(),
            Lab.numeric(l.value)!)])],
    ))),
    ]));
}

class _Editor extends StatefulWidget {
  final Lab? old;
  final String? path;
  const _Editor(this.old, {this.path});
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  bool dateChosen = false;
  final form = GlobalKey<FormState>();
  late DateTime date = widget.old?.date ?? DateTime.now();
  late final fields = [
    for (final value in [widget.old?.name,widget.old?.value,widget.old?.unit,
      widget.old?.method,widget.old?.reference]) TextEditingController(text: value),
  ];
  static const labels = ['检查项目','结果（保留原始符号）','单位','检测方法（选填）','参考范围（选填）'];
  @override
  void dispose() {
    for (final c in fields) { c.dispose(); }
    super.dispose();
  }

  Future<void> _date() async {
    final d = await showDatePicker(context: context, initialDate: date,
      firstDate: DateTime(1900), lastDate: DateTime.now());
    if (!mounted || d == null) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(date));
    if (mounted && t != null) setState(() { dateChosen = true; date = DateTime(d.year,d.month,d.day,t.hour,t.minute); });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20,16,20,24 + MediaQuery.viewInsetsOf(context).bottom),
    child: Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
      Text('按原报告核对', style: AppType.serif(20)),
      if (widget.path != null) ...[
        MediaService.thumbnail(widget.path!, width: 300, height: 200, fit: BoxFit.contain),
        const Text('请核对原图、检测日期和单位。识别结果可能有误，确认后仅存入个人指标。'),
      ],
      TextButton(onPressed: _date, child: Text(widget.path != null && !dateChosen ? '请选择实际检查日期和时间' : DateFormat('yyyy年M月d日 HH:mm').format(date))),
      Wrap(spacing: 6,children: [for (final name in labNames)
        ActionChip(label: Text(name), onPressed: () => fields.first.text = name)]),
      for (int i=0;i<fields.length;i++)
        Padding(padding: const EdgeInsets.only(top: 10), child: TextFormField(
          controller: fields[i], decoration: InputDecoration(labelText: labels[i]),
          validator: (s) => i<3 && (s ?? '').trim().isEmpty ? '请按原报告填写' : null)),
      const SizedBox(height: 12),
      FilledButton(onPressed: widget.path != null && !dateChosen ? null : () {
        if (!form.currentState!.validate()) return;
        final values = fields.map((f) => f.text.trim()).toList();
        Navigator.pop(context,Lab(widget.old?.id ?? const Uuid().v4(),values[0],values[2],
            values[3],values[1],values[4],date));
      }, child: const Text('核对并保存')),
    ])));
}
