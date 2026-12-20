import '../medicine/reminders.dart';
import 'dart:ui' as ui;
import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';

Future<void> appointment(
    BuildContext context, WidgetRef ref, CheckupItem item) async {
  final app = ref.read(bumpAppProvider.notifier);
  final key = 'visit:${item.id}';
  final data =
      Map<String, String>.from(ref.read(bumpAppProvider).personal[key] ?? {});
  var dt = item.scheduledDate ?? DateTime.now();
  bool add = false;
  final form = GlobalKey<FormState>();
  final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
          builder: (c, change) => AlertDialog(
                  title: Text(item.title),
                  content: SingleChildScrollView(
                      child: Form(
                          key: form,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            TextButton.icon(
                                icon: const Icon(Icons.schedule),
                                label: Text(
                                    DateFormat('yyyy.MM.dd HH:mm').format(dt)),
                                onPressed: () async {
                                  final date = await showDatePicker(
                                      context: c,
                                      initialDate: dt,
                                      firstDate: DateTime(1900),
                                      lastDate: DateTime(2200));
                                  if (date == null || !c.mounted) return;
                                  final time = await showTimePicker(
                                      context: c,
                                      initialTime: TimeOfDay.fromDateTime(dt));
                                  if (time != null && c.mounted) {
                                    change(() => dt = DateTime(
                                        date.year,
                                        date.month,
                                        date.day,
                                        time.hour,
                                        time.minute));
                                  }
                                }),
                            for (final name in [
                              '医院',
                              '科室',
                              '医生',
                              '准备事项',
                              '想问医生',
                              '费用'
                            ])
                              TextFormField(
                                  initialValue: data[name],
                                  decoration: InputDecoration(labelText: name),
                                  onChanged: (v) => data[name] = v,
                                  validator: (v) => name == '费用' &&
                                          (v ?? '').isNotEmpty &&
                                          !RegExp(r'^\d{1,8}(\.\d{1,2})?$')
                                              .hasMatch(v!)
                                      ? '请输入非负金额'
                                      : null),
                            CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('预约提醒'),
                                subtitle:
                                    const Text('提前 24 小时和 1 小时，滚动安排最近 4 条'),
                                value: data['提醒'] == '是',
                                onChanged: (v) => change(
                                    () => data['提醒'] = v == true ? '是' : '否')),
                            CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('保存后打开系统日历'),
                                subtitle:
                                    const Text('在日历中设置前一天及当天提醒。日程可能同步到系统账户。'),
                                value: add,
                                onChanged: (v) => change(() => add = v!)),
                            const Text('预约时间参与家庭同步，其他字段保留在本机和加密备份。',
                                style: TextStyle(fontSize: 12))
                          ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () {
                          if (form.currentState!.validate()) {
                            Navigator.pop(c, true);
                          }
                        },
                        child: const Text('保存'))
                  ])));
  if (ok != true || !context.mounted) return;
  final latest =
      ref.read(bumpAppProvider).checkups.firstWhere((v) => v.id == item.id);
  await app.updateCheckup(latest.copyWith(scheduledDate: dt));
  await app.personal({key: data});
  await app.scheduleVisits(request: data['提醒'] == '是');
  if (context.mounted && data['提醒'] == '是') {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(Reminders.visitStatus.value)));
  }
  if (add) {
    try {
      await Add2Calendar.addEvent2Cal(Event(
          title: item.title,
          startDate: dt,
          endDate: dt.add(const Duration(hours: 1)),
          location: data['医院'],
          iosParams: const IOSParams(reminder: Duration(days: -1))));
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('预约已保存，无法打开系统日历')));
      }
    }
  }
}

Future<void> exportVisit(BuildContext context, BumpAppState s) async {
  final groups = <String, List<String>>{
    '孕期信息': [
      '孕 ${s.config.currentWeek} 周 · 预产期 ${DateFormat('yyyy.MM.dd').format(s.config.dueDate)}',
      '过敏信息：${s.config.allergies}'
    ],
    '产检及问题': [
      for (final a in s.checkups)
        '孕 ${a.weekNumber} 周  ${a.title}  ${a.isCompleted ? "已完成" : "待完成"}  ${a.note ?? ""}  ${s.personal["visit:${a.id}"]?["想问医生"] ?? ""}'
    ],
    '体征记录': [
      for (final m in s.healthMetrics)
        '${DateFormat('yyyy.MM.dd HH:mm').format(m.recordedAt)}  ${const {
              "weight": "体重",
              "blood_sugar": "血糖",
              "blood_pressure": "血压"
            }[m.metricType] ?? m.metricType}  ${m.valuePrimary}${m.valueSecondary == null ? "" : "/${m.valueSecondary}"} ${m.tag ?? ""}'
    ],
    '用药记录': [
      for (final e in s.medicine.logs.values)
        '${DateFormat('yyyy.MM.dd HH:mm').format(e.recorded)}  ${e.name}  ${e.dose}  ${const {
          "taken": "已服",
          "delayed": "延后",
          "skipped": "跳过"
        }[e.status.name]}'
    ]
  };
  final selected = <String>{};
  final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
          builder: (c, change) => AlertDialog(
                  title: const Text('选择导出内容'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('PDF 未加密，请妥善保管。'),
                    for (final name in groups.keys)
                      CheckboxListTile(
                          title: Text(name),
                          value: selected.contains(name),
                          onChanged: (v) => change(() {
                                if (v == true) {
                                  selected.add(name);
                                } else {
                                  selected.remove(name);
                                }
                              }))
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: selected.isEmpty
                            ? null
                            : () => Navigator.pop(c, true),
                        child: const Text('生成 PDF'))
                  ])));
  if (ok != true) return;
  try {
    final doc = pw.Document();
    var recorder = ui.PictureRecorder();
    var canvas = Canvas(recorder);
    double y = 70;
    Future<void> page() async {
      final pic = recorder.endRecording();
      final im = await pic.toImage(1240, 1754);
      final bytes = (await im.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      im.dispose();
      pic.dispose();
      final data = pw.MemoryImage(bytes);
      doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(data, fit: pw.BoxFit.contain)));
      recorder = ui.PictureRecorder();
      canvas = Canvas(recorder);
      y = 70;
    }

    for (final text in [
      '小满孕记    /    就诊摘要     ${DateFormat('yyyy.MM.dd').format(DateTime.now())}',
      for (final k in selected) ...[k, ...groups[k]!]
    ]) {
      final header = groups.containsKey(text) || text.startsWith('小满孕记');
      final painter = TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(
                  fontSize: header ? 39 : 29,
                  height: 1.5,
                  color: header
                      ? const Color(0xff086e68)
                      : const Color(0xff163c41),
                  fontWeight: header ? FontWeight.bold : FontWeight.normal)),
          textDirection: ui.TextDirection.ltr)
        ..layout(maxWidth: 1080);
      double offset = 0;
      for (final line in painter.computeLineMetrics()) {
        if (y + line.height > 1680) await page();
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(80, y, 1080, line.height));
        painter.paint(canvas, Offset(80, y - offset));
        canvas.restore();
        offset += line.height;
        y += line.height;
      }
      y += 16;
      painter.dispose();
    }
    await page();
    await FilePicker.platform.saveFile(
        fileName: 'xiaoman-${DateTime.now().millisecondsSinceEpoch}.pdf',
        bytes: await doc.save());
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('无法导出，请检查可用空间')));
    }
  }
}
