import 'extract.dart';
import '../schedule/agenda.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/services/ai_service.dart';
import '../../core/widgets/bump_card.dart';
import '../medicine/medicine.dart';
import 'visit.dart';

Future<String?> input(BuildContext context, String title,
    {String initial = '', bool voice = false}) async {
  final speech = SpeechToText();
  String text = initial;
  final value = TextEditingController(text: initial);
  bool listening = false, closed = false;
  String? error;
  final result = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
          builder: (c, change) => AlertDialog(
                  title: Text(title),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        controller: value,
                        maxLength: 800,
                        maxLines: 5,
                        minLines: 1,
                        autofocus: !voice,
                        onChanged: (v) => text = v),
                    if (voice) ...[
                      const Text('语音将由系统识别，可能使用网络。请核对文字后保存。',
                          style: TextStyle(fontSize: 12)),
                      TextButton.icon(
                          icon: Icon(listening ? Icons.stop : Icons.mic),
                          label: Text(listening ? '停止' : '开始口述'),
                          onPressed: () async {
                            if (listening) {
                              await speech.stop();
                              if (c.mounted) change(() => listening = false);
                              return;
                            }
                            try {
                              if (!await speech.initialize(onStatus: (v) {
                                if (c.mounted && !closed) {
                                  change(() => listening = v == 'listening');
                                }
                              })) {
                                throw StateError('no');
                              }
                              if (!c.mounted) return;
                              await speech.listen(onResult: (r) {
                                if (!closed && c.mounted) {
                                  value.text = text = r.recognizedWords;
                                }
                              });
                            } catch (_) {
                              if (c.mounted) {
                                change(() => error = '无法启动语音，请检查权限或手动输入');
                              }
                            }
                          }),
                      if (error != null) Text(error!)
                    ]
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () {
                          if (text.trim().isNotEmpty) {
                            Navigator.pop(c, text.trim());
                          }
                        },
                        child: const Text('确认保存'))
                  ])));
  closed = true;
  if (speech.isListening) await speech.stop();
  return result;
}

String review(BumpAppState s, DateTime now) {
  bool week(DateTime d) => dayDiff(now, d) >= 0 && dayDiff(now, d) < 7;
  final meds = s.medicine.logs.values
      .where((e) => week(e.recorded) && e.status == DoseState.taken);
  return [
    '孕 ${s.config.currentWeek} 周 · 最近 7 天',
    '体征记录 ${s.healthMetrics.where((e) => week(e.recordedAt)).length} 条',
    '胎动记录 ${s.kickSessions.where((e) => week(e.startTime)).length} 组',
    '日记 ${s.diaryEntries.where((e) => week(e.createdAt)).length} 篇',
    '产检累计完成 ${s.checkups.where((e) => e.isCompleted).length} 项',
    '待产清单尚余 ${s.checklist.where((e) => !e.isChecked).length} 项',
    '用药已服记录 ${meds.length} 次'
  ].join('\n');
}

class Hub extends ConsumerStatefulWidget {
  final int initial;
  const Hub({super.key, this.initial = 0});
  @override
  ConsumerState<Hub> createState() => _Hub();
}

class _Hub extends ConsumerState<Hub> {
  String reply = '', filter = '全部', search = '';
  bool sending = false;
  int limit = 24;
  void toast(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> ask(BumpAppState s, String summary) async {
    final text = summary.split('\n')..removeLast();
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('生成周报？'),
                content: Text(
                    '以下统计将发送到 ${Uri.tryParse(s.config.aiBaseUrl)?.host}。\n\n${text.join("\n")}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('同意发送'))
                ]));
    if (ok != true || !mounted) return;
    setState(() => sending = true);
    try {
      reply = await AiService().askPregnancyAssistant(
          config: s.config,
          history: [],
          question: '仅根据以下统计撰写简短的记录回顾，不能推断健康结论。${text.join("\n")}');
    } catch (_) {
      reply = '生成失败，请检查网络和配置';
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bumpAppProvider),
        app = ref.read(bumpAppProvider.notifier),
        now = DateTime.now();
    final summary = review(s, now);
    final logs = List<Map>.from(s.personal['baby'] ?? []);
    final visible =
        logs.where((e) => filter == '全部' || e['kind'] == filter).toList();
    final recycle = List<Map>.from(s.personal['trash'] ?? []);
    const kinds = ['喂养', '睡眠', '换尿布', '身高体重', '产后恢复', '心情'];
    Widget list(List<Widget> items) =>
        ListView(padding: const EdgeInsets.all(16), children: items);
    Widget panel(String title, List<Widget> items) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GlassCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...items
            ])));
    Future<void> message(String title, String initial) async {
      final msg = await input(context, title, initial: initial);
      if (msg != null && mounted) {
        await app.addDiaryEntry(content: msg);
        toast('已写入共享日记，家庭同步后可见');
      }
    }

    return DefaultTabController(
        length: 4,
        initialIndex: widget.initial,
        child: Scaffold(
            appBar: AppBar(
                title: const Text('陪伴手册'),
                bottom: const TabBar(tabs: [
                  Tab(text: '回顾'),
                  Tab(text: '家庭'),
                  Tab(text: '育儿'),
                  Tab(text: '就诊')
                ])),
            body: TabBarView(children: [
              list([
                panel('这一周', [
                  Text(summary, style: const TextStyle(height: 1.85)),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                      onPressed: sending ? null : () => ask(s, summary),
                      child: Text(sending ? '正在生成…' : 'AI 整理周报')),
                  if (reply != '') SelectableText(reply),
                  Builder(
                      builder: (c) => TextButton.icon(
                          icon: const Icon(Icons.ios_share),
                          label: const Text('分享上方统计（含用药次数）'),
                          onPressed: () {
                            final box = c.findRenderObject() as RenderBox;
                            SharePlus.instance.share(ShareParams(
                                text: summary,
                                sharePositionOrigin:
                                    box.localToGlobal(Offset.zero) & box.size));
                          }))
                ]),
                panel('随手记', [
                  OutlinedButton.icon(
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('语音或文字提取体征'),
                      onPressed: () async {
                        final text = await input(context, '体征与单位', voice: true);
                        if (text != null && context.mounted) {
                          await extract(context, ref, text);
                        }
                      }),
                  FilledButton.icon(
                      icon: const Icon(Icons.mic_none),
                      label: const Text('口述或输入今日任务'),
                      onPressed: () async {
                        final t = await input(context, '确认今日任务', voice: true);
                        if (t != null && mounted) {
                          await app.addHabit(t);
                          toast('已添加到今日清单');
                        }
                      })
                ]),
                panel('回收站 · 最近 30 条', [
                  if (recycle.isEmpty) const Text('没有已删除的记录'),
                  for (final (i, e) in recycle.indexed)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e['label']),
                        subtitle: Text(e['date']),
                        trailing: TextButton(
                            onPressed: () => app.recover(i),
                            child: const Text('恢复'))),
                  if (recycle.isNotEmpty)
                    TextButton(
                        onPressed: () async {
                          if (await input(context, '输入“清空”永久删除') == '清空' &&
                              mounted) {
                            await app.personal({'trash': []});
                          }
                        },
                        child: const Text('清空回收站'))
                ])
              ]),
              list([
                panel('一起准备', [
                  if (s.upcoming case final a?)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(a.title),
                        subtitle: Text(a.scheduledDate == null
                            ? '日期待定'
                            : DateFormat('M月d日').format(a.scheduledDate!)),
                        onTap: () => context.push('/checkups/${a.id}')),
                  for (final task
                      in s.checklist.where((e) => e.category == 'dad'))
                    CheckboxListTile(
                        title: Text(task.title),
                        value: task.isChecked,
                        onChanged: (_) => app.toggleChecklistItem(task.id)),
                  OutlinedButton(
                      onPressed: () async {
                        final title = await input(context, '给准爸爸的任务');
                        if (title != null && mounted) {
                          await app.addChecklistItem(
                              category: 'dad', title: title);
                        }
                      },
                      child: const Text('添加协作任务'))
                ]),
                panel('共享日记', [
                  for (final entry in s.diaryEntries.where((e) => e.content.startsWith('用药打卡 · ')).take(1))
                    ListTile(contentPadding: EdgeInsets.zero,
                      title: const Text('最近分享的打卡记录'),
                      subtitle: Text(entry.content, maxLines: 4, overflow: TextOverflow.ellipsis)),
                  const Text('下列内容经你确认后写入日记，家庭同步时会共享。'),
                  Wrap(spacing: 8, children: [
                    for (final (label, value) in [
                      ('送去关心', '今天辛苦啦，有什么想让我帮忙的？'),
                      ('留言', ''),
                      ('分享心情', s.todayMoods.join('、')),
                      (
                        '分享打卡',
                        doseSummary(now, s.medicine)
                      )
                    ])
                      ActionChip(
                          label: Text(label),
                          onPressed: () => message('确认共享内容', value))
                  ]),
                  TextButton(
                      onPressed: () => context.push('/checklist-detail?tab=1'),
                      child: const Text('查看家庭图文日记'))
                ]),
                panel('家庭同步', [
                  TextButton(
                      onPressed: () => context.push('/settings'),
                      child: const Text('设置同步与加密')),
                  if (app.canMerge)
                    SwitchListTile(
                        title: const Text('返回前台时合并并上传'),
                        subtitle: const Text('仅同步共享项目，冲突时停止'),
                        value: s.personal['autoFamily'] == true,
                        onChanged: (v) => app.personal({'autoFamily': v})),
                  if (s.personal['syncResult'] != null)
                    Text(s.personal['syncResult'])
                ])
              ]),
              list([
                panel('产后与新生儿', [
                  const Text('仅本机及加密备份。选择类型后填写详情。'),
                  Wrap(spacing: 8, children: [
                    for (final k in kinds)
                      ActionChip(
                          label: Text('＋ $k'),
                          onPressed: () async {
                            final t = await input(context, '$k · 填写时间、数量或备注',
                                voice: true);
                            if (t == null || !mounted) return;
                            await app.personal({
                              'baby': [
                                {
                                  'kind': k,
                                  'text': t,
                                  'time': DateTime.now().toIso8601String()
                                },
                                ...logs
                              ]
                            });
                            if (mounted) setState(() => filter = '全部');
                          })
                  ])
                ]),
                Wrap(spacing: 6, children: [
                  for (final k in ['全部', ...kinds])
                    ChoiceChip(
                        label: Text(k),
                        selected: filter == k,
                        onSelected: (_) => setState(() => filter = k))
                ]),
                if (visible.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(20), child: Text('还没有记录')),
                for (final e in visible.take(limit))
                  ListTile(
                      title: Text('${e["kind"]} · ${e["text"]}'),
                      subtitle: Text(DateFormat('yyyy.MM.dd HH:mm')
                          .format(DateTime.parse(e['time']))),
                      trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => app.personal({
                                'baby': logs.where((v) => v != e).toList(),
                                'trash': app.trash('育儿', e)
                              }))),
                if (visible.length > limit)
                  TextButton(
                      onPressed: () => setState(() => limit += 24),
                      child: const Text('加载更多'))
              ]),
              list([
                panel('就诊资料', [
                  Text(
                      '预约费用合计 ¥${s.checkups.fold<double>(0, (v, e) => v + (double.tryParse(s.personal["visit:${e.id}"]?["费用"] ?? "") ?? 0)).toStringAsFixed(2)}'),
                  FilledButton.icon(
                      onPressed: () => exportVisit(context, s),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('选择资料并导出 PDF'))
                ]),
                TextField(
                    decoration: const InputDecoration(
                        hintText: '搜索产检、备注或分析内容',
                        prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => setState(() => search = v)),
                for (final item in s.checkups.where((e) =>
                    '${e.title} ${e.note ?? ""} ${e.aiAnalysis ?? ""}'
                        .contains(search)))
                  ListTile(
                      title: Text(item.title),
                      subtitle: Text(
                          '孕 ${item.weekNumber} 周 · ${item.reportImagePaths.length} 张报告'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/checkups/${item.id}'))
              ])
            ])));
  }
}
