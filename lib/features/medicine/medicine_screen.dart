import 'trend.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';
import 'editor.dart';
import 'medicine.dart';
import 'reminders.dart';

part 'medicine_link.dart';

String _time(DateTime d) => DateFormat('HH:mm').format(d);
String _date(DateTime d) => DateFormat('MM.dd HH:mm').format(d);
String _status(DoseLog e) => switch (e.status) {
      DoseState.taken => '已服',
      DoseState.skipped => '已跳过',
      DoseState.delayed => '延至 ${_date(e.later!)}'
    };

class MedicineScreen extends ConsumerStatefulWidget {
  final DateTime? initialDay;
  const MedicineScreen({super.key, this.initialDay});
  @override
  ConsumerState<MedicineScreen> createState() => _MedicineState();
}

class _MedicineState extends ConsumerState<MedicineScreen> {
  int tab = 0, limit = 30;
  DateTimeRange? range;
  Future<void> snooze(Dose d, int minutes) async {
    if (minutes == 0) {
      int n = 0;
      final delay = await showDialog<int>(
          context: context,
          builder: (c) => AlertDialog(
                  title: const Text('延后几分钟？'),
                  content: TextField(
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: '1–180 分钟'),
                      onChanged: (v) => n = int.tryParse(v) ?? 0),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () {
                          if (n > 0 && n <= 180) Navigator.pop(c, n);
                        },
                        child: const Text('延后'))
                  ]));
      if (delay == null || !mounted) return;
      minutes = delay;
    }
    await mark(d, DoseState.delayed, delay: minutes);
  }

  DateTime? selected;
  late final Timer ticker;
  PillBox get box => ref.read(bumpAppProvider).medicine;
  @override
  void initState() {
    super.initState();
    selected = widget.initialDay;
    Reminders.open.addListener(handleAction);
    handleAction();
    ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    Reminders.open.removeListener(handleAction);
    ticker.cancel();
    super.dispose();
  }

  void handleAction() {
    final response = Reminders.action;
    if (response == null) return;
    Reminders.action = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final now = DateTime.now();
      final slots = box.forNotification(response.id, now);
      setState(() {
        tab = 0;
        selected = slots.isEmpty || dayDiff(slots.first.due, now) == 0
            ? null : dayOf(slots.first.due);
      });
      if (slots.length != 1) {
        if (slots.length > 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('同一提醒对应多项计划，请分别核对，未自动打卡。')));
        }
        return;
      }
      final d = slots.single;
      if (response.actionId == 'taken') {
        await mark(d, DoseState.taken);
      }
      if (response.actionId == 'delay' &&
          await confirm('延后 10 分钟？', d.med.name) &&
          mounted) {
        await mark(d, DoseState.delayed, delay: 10);
      }
      if (response.actionId == 'skip' &&
          await confirm('跳过此次安排？', d.med.name) &&
          mounted) {
        await mark(d, DoseState.skipped);
      }
    });
  }

  Future<void> update(PillBox next, {bool ask = false}) async {
    try {
      await ref
          .read(bumpAppProvider.notifier)
          .changeMedicine(next, request: ask);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('用药记录未保存，请重试')));
      }
    }
  }

  Future<void> edit([Medicine? initial]) async {
    final med = await Navigator.push<Medicine>(context,
        MaterialPageRoute(builder: (_) => MedicineEditor(initial: initial)));
    if (med == null || !mounted) return;
    setState(() {
      selected = null;
      tab = med.activeOn(DateTime.now()) ? 0 : 1;
    });
    await update(box.put(med), ask: initial == null && med.enabled);
  }

  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) =>
              AlertDialog(title: Text(title), content: Text(body), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('确认'))
              ])) ??
      false;

  Future<void> mark(Dose d, DoseState? status, {int delay = 10}) async {
    var timestamp = DateTime.now();
    if (status == DoseState.taken) {
      final warn =
          d.med.expiry != null && dayDiff(DateTime.now(), d.med.expiry!) > 0
              ? '登记的有效期已过，请核实药品。'
              : '';
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, change) => AlertDialog(
                      title: const Text('确认已经服用？'),
                      content: SingleChildScrollView(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                            if (warn.isNotEmpty)
                              Text(warn,
                                  style: TextStyle(
                                      color: context.inkDanger)),
                            Text('${d.med.name} · ${d.med.dose}'),
                            Text('计划 ${_date(d.planned)}'),
                            const SizedBox(height: 12),
                            TextButton.icon(
                                icon: const Icon(Icons.edit_calendar_outlined,
                                    size: 18),
                                onPressed: () async {
                                  final now = DateTime.now();
                                  final date = await showDatePicker(
                                      context: ctx,
                                      initialDate: timestamp,
                                      firstDate: dayOf(d.planned),
                                      lastDate: now);
                                  if (date == null || !ctx.mounted) return;
                                  final time = await showTimePicker(
                                      context: ctx,
                                      initialTime:
                                          TimeOfDay.fromDateTime(timestamp));
                                  if (time == null || !ctx.mounted) return;
                                  final next = DateTime(date.year, date.month,
                                      date.day, time.hour, time.minute);
                                  change(() => timestamp = next);
                                },
                                label: Text('实际 ${_date(timestamp)}')),
                            if (timestamp.isAfter(DateTime.now()))
                              Text('实际时间不能晚于现在',
                                  style: TextStyle(color: context.inkDanger))
                            else
                              const Text('请只登记已经发生的服用。',
                                  style: TextStyle(fontSize: 13))
                          ])),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('取消')),
                        FilledButton(
                            onPressed: timestamp.isAfter(DateTime.now())
                                ? null
                                : () => Navigator.pop(ctx, true),
                            child: const Text('确认'))
                      ])));
      if (ok != true || !mounted) return;
    }
    if (status == DoseState.delayed) {
      final now = DateTime.now();
      final until =
          (d.due.isAfter(now) ? d.due : now).add(Duration(minutes: delay));
      final later = [
        ...box.on(now),
        ...box.on(DateTime(now.year, now.month, now.day + 1))
      ].where((e) => e.med.id == d.med.id && e.planned.isAfter(d.planned));
      if (later.any((e) => !e.planned.isAfter(until))) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('已跨过下一次安排，请选择更短时间或核对计划')));
        return;
      }
    }
    await update(box.record(d, status, timestamp, delay: delay));
  }

  Future<void> restock(Medicine med) async {
    var count = 0;
    final n = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('补充库存'),
                content: TextField(
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 5,
                    decoration: InputDecoration(labelText: '新增库存（${med.unit}）'),
                    onChanged: (v) => count = int.tryParse(v) ?? 0),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () {
                        if (count > 0) Navigator.pop(ctx, count);
                      },
                      child: const Text('补充'))
                ]));
    if (n != null && mounted) {
      await update(box.put(med.change(stock: (med.stock ?? 0) + n)));
    }
  }

  Widget _dose(Dose d) {
    final now = DateTime.now();
    final past = d.due.isBefore(now);
    final state = d.log;
    final delayed = state?.status == DoseState.delayed;
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(_time(d.planned),
                style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: context.inkPillBg)),
            const SizedBox(width: 12),
            Expanded(
                child: Text(d.med.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16))),
            if (d.pending && !delayed)
              Text(past ? '待确认' : '稍后',
                  style: TextStyle(
                      fontSize: 12,
                      color: past ? context.inkAccent : context.inkSecondary)),
            if (!d.pending)
              TextButton(
                  onPressed: () => mark(d, null), child: const Text('撤销'))
          ]),
          const SizedBox(height: 3),
          Text(
              [
                d.med.dose,
                if (d.med.note.isNotEmpty) d.med.note,
                if (d.med.stock != null) '余 ${d.med.stock} ${d.med.unit}'
              ].join('  ·  '),
              style: TextStyle(fontSize: 14, color: context.inkBody)),
          if (state != null)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: AnimatedSwitcher(
                    duration: motion(context, 220),
                    child: Text(
                        '${_status(state)}${delayed ? '' : '  ·  ${_date(state.recorded)}'}',
                        key: ValueKey(state.status),
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: context.inkPillBg)))),
          if (d.pending && dayDiff(d.planned, now) <= 0) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: FilledButton(
                      onPressed: () => mark(d, DoseState.taken),
                      child: const Text('已服'))),
              if (dayDiff(d.due, now) >= 0)
                PopupMenuButton<int>(
                    tooltip: '延后提醒',
                    onSelected: (v) => snooze(d, v),
                    itemBuilder: (_) => [
                          const PopupMenuItem(value: 0, child: Text('自定义时间')),
                          for (final t in [5, 10, 15, 30, 60])
                            PopupMenuItem(value: t, child: Text('延后 $t 分钟'))
                        ],
                    child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        child: Text('延后'))),
              TextButton(
                  onPressed: () => mark(d, DoseState.skipped),
                  child: const Text('跳过'))
            ])
          ]
        ])));
  }

  Widget _plan(Medicine med) {
    final remaining =
        med.expiry == null ? null : dayDiff(med.expiry!, DateTime.now());
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(med.name,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700))),
            Switch.adaptive(
                value: med.enabled,
                onChanged: (v) =>
                    update(box.put(med.change(enabled: v)), ask: v))
          ]),
          Text(
              '${med.dose}  ·  ${med.interval > 1 ? '每 ${med.interval} 天' : med.days.length == 7 ? '每天' : '周${med.days.map((i) => '一二三四五六日'[i - 1]).join('、')}'}'),
          const SizedBox(height: 5),
          Text(med.times.map(clockText).join('    '),
              style: TextStyle(
                  color: context.inkPillBg, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(
              '${DateFormat('yyyy.MM.dd').format(med.start)} 起${med.end == null ? '' : ' 至 ${DateFormat('yyyy.MM.dd').format(med.end!)}'}',
              style: TextStyle(color: context.inkSecondary, fontSize: 12)),
          if (med.stock != null)
            Text(
                '剩余 ${med.stock} ${med.unit}${med.lowStock ? '  ·  库存不足，请核对' : ''}',
                style: TextStyle(
                    color: med.lowStock ? context.inkAccent : context.inkBody)),
          if (med.cycleOff > 0)
            Text('连续 ${med.cycleOn} 天，暂停 ${med.cycleOff} 天'),
          if (med.runsOut(box, DateTime.now()) case final date?)
            Text(
                '按计划预计 ${DateFormat("yyyy.MM.dd").format(date)} 用尽 · 每次扣 ${med.perDose} ${med.unit}'),
          if (remaining != null)
            Text(
                '有效期至 ${DateFormat('yyyy.MM.dd').format(med.expiry!)}${remaining < 0 ? '  ·  已过期' : remaining <= 14 ? '  ·  即将到期' : ''}',
                style: TextStyle(
                    color:
                        remaining <= 14 ? context.inkAccent : context.inkBody)),
          Row(children: [
            TextButton(onPressed: () => edit(med), child: const Text('编辑')),
            TextButton(onPressed: () => restock(med), child: const Text('补库存')),
            const Spacer(),
            IconButton(
                tooltip: '删除计划',
                onPressed: () async {
                  if (await confirm('删除用药计划？', '后续提醒将取消，已服及跳过的历史会保留。') &&
                      mounted) {
                    await update(box.remove(med.id));
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded))
          ])
        ])));
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(bumpAppProvider.select((s) => s.medicine));
    final now = DateTime.now();
    final day = selected ?? now;
    final rows = b.on(day).where((d) => dayDiff(d.due,day) == 0).toList();
    final logs = b.logs.values.toList()
      ..sort((a, b) => b.recorded.compareTo(a.recorded));
    final taken = rows.where((d) => d.log?.status == DoseState.taken).length;
    final left = rows.where((d) => d.pending).length;
    final filtered = logs
        .where((e) =>
            range == null ||
            dayDiff(e.recorded, range!.start) >= 0 &&
                dayDiff(e.recorded, range!.end) <= 0)
        .toList();
    final recent = filtered.where((l) =>
        range != null ||
        dayDiff(now, l.recorded) >= 0 && dayDiff(now, l.recorded) < 7);
    final low = b.plans
        .where((e) =>
            e.enabled &&
            (e.lowStock || e.expiry != null && dayDiff(e.expiry!, now) <= 14))
        .length;
    return Scaffold(
        appBar: AppBar(title: const Text('用药提醒'), actions: [
          IconButton(
              tooltip: '添加计划',
              onPressed: () => edit(),
              icon: const Icon(Icons.add_rounded))
        ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(17, 6, 17, 36),
                        children: [
                          SoftSegmentedSwitch<int>(
                              items: const [(0, '日程'), (1, '药箱'), (2, '历史')],
                              selected: tab,
                              onChanged: (v) => setState(() => tab = v)),
                          const SizedBox(height: 14),
                          if (b.plans.any((e) => e.enabled))
                            ValueListenableBuilder(
                                valueListenable: Reminders.status,
                                builder: (context, msg, _) => msg
                                            .startsWith('已排程') ||
                                        msg.startsWith('通知已开启')
                                    ? const SizedBox.shrink()
                                    : Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: GlassCard(
                                            tint: context.inkPeachTint,
                                            padding: const EdgeInsets.all(13),
                                            child: Row(children: [
                                              Expanded(
                                                  child: Text(msg,
                                                      style: const TextStyle(
                                                          fontSize: 13))),
                                              TextButton(
                                                  onPressed: () =>
                                                      Reminders.sync(b,
                                                          request: true,
                                                          exact: msg.startsWith(
                                                              '非精确')),
                                                  child: const Text('设置'))
                                            ])))),
                          if (tab == 0) ...[
                            if (rows.isNotEmpty)
                              TweenAnimationBuilder<double>(
                                  duration: motion(context, 350),
                                  tween:
                                      Tween(begin: 0, end: taken / rows.length),
                                  builder: (_, v, child) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: LinearProgressIndicator(
                                          value: v,
                                          backgroundColor: context.inkChip,
                                          color: context.inkPillBg,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          minHeight: 6))),
                            GlassCard(
                                tint: context.isDarkMode
                                    ? context.inkChip
                                    : const Color(0xffd9f1e9),
                                child: Column(children: [
                                  Row(children: [
                                    Expanded(
                                        child: Text(
                                            dayDiff(day, now) == 0
                                                ? '今日用药'
                                                : DateFormat('M月d日')
                                                    .format(day),
                                            style: const TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700))),
                                    Text('已服 $taken  ·  待确认 $left',
                                        style: TextStyle(
                                            color: context.inkPillBg,
                                            fontWeight: FontWeight.w600))
                                  ]),
                                  const SizedBox(height: 14),
                                  Row(children: [
                                    for (int i = -3; i <= 3; i++)
                                      Builder(builder: (context) {
                                        final d = DateTime(
                                            now.year, now.month, now.day + i);
                                        final current = dayDiff(d, day) == 0;
                                        return Expanded(
                                            child: SpringTap(
                                                onTap: () => setState(() =>
                                                    selected =
                                                        i == 0 ? null : d),
                                                child: AnimatedContainer(
                                                    duration:
                                                        motion(context, 200),
                                                    decoration: BoxDecoration(
                                                        color: current
                                                            ? context.inkPillBg
                                                            : null,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(18)),
                                                    padding: const EdgeInsets
                                                        .symmetric(vertical: 9),
                                                    child: Column(children: [
                                                      Text(
                                                          i == 0
                                                              ? '今'
                                                              : '一二三四五六日'[
                                                                  d.weekday -
                                                                      1],
                                                          style: TextStyle(
                                                              fontSize: 12,
                                                              color: current
                                                                  ? context
                                                                      .inkPillFg
                                                                  : context
                                                                      .inkSecondary)),
                                                      Text('${d.day}',
                                                          style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: current
                                                                  ? context
                                                                      .inkPillFg
                                                                  : context
                                                                      .inkPrimary))
                                                    ]))));
                                      })
                                  ])
                                ])),
                            const SizedBox(height: 13),
                            if (low > 0)
                              TextButton.icon(
                                  onPressed: () => setState(() => tab = 1),
                                  icon: const Icon(Icons.inventory_2_outlined),
                                  label: Text('有 $low 项库存或有效期需核对，去药箱')),
                            if (rows.isEmpty)
                              GlassCard(
                                  child: Column(children: [
                                Icon(Icons.medication_liquid_outlined,
                                    size: 46, color: context.inkPillBg),
                                const SizedBox(height: 12),
                                Text(b.plans.isEmpty ? '从第一项提醒开始' : '当天没有用药安排',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 17)),
                                const SizedBox(height: 7),
                                const Text('支持每天多次、按星期或每隔几天提醒。',
                                    textAlign: TextAlign.center),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                    onPressed: () => edit(),
                                    icon: const Icon(Icons.add),
                                    label: const Text('添加用药计划'))
                              ])),
                            for (final d in rows)
                              FadeSlideIn(
                                  key: ValueKey(d.key), child: _dose(d)),
                            Row(children: [
                              Expanded(
                                  child: TextButton.icon(
                                      icon: const Icon(Icons.date_range),
                                      label: const Text('用药月历'),
                                      onPressed: () async {
                                        final d = await showDatePicker(
                                            context: context,
                                            initialDate: day,
                                            firstDate: DateTime(2000),
                                            lastDate: DateTime(2100));
                                        if (d != null && mounted) {
                                          setState(() => selected = d);
                                        }
                                      })),
                              TextButton(
                                  onPressed: () =>
                                      setState(() => selected = null),
                                  child: const Text('今天')),
                              const TextButton(
                                  onPressed: Reminders.test,
                                  child: Text('测试通知'))
                            ]),
                          ],
                          if (tab == 1) ...[
                            for (final med in b.plans.where((m) => !m.archived))
                              _plan(med),
                            if (b.plans.any((m) => m.archived))
                              ExpansionTile(
                                  title: const Text('已结束的疗程'),
                                  children: [
                                    for (final m
                                        in b.plans.where((m) => m.archived))
                                      _plan(m)
                                  ]),
                            FilledButton(
                                onPressed: () => edit(),
                                child: const Text('添加用药计划'))
                          ],
                          if (tab == 2) ...[
                            Wrap(children: [
                              TextButton.icon(
                                  icon: const Icon(Icons.calendar_month),
                                  label: Text(range == null
                                      ? '选择日期范围'
                                      : '${DateFormat('MM.dd').format(range!.start)} 至 ${DateFormat('MM.dd').format(range!.end)}'),
                                  onPressed: () async {
                                    final r = await showDateRangePicker(
                                        context: context,
                                        firstDate: DateTime(2000),
                                        lastDate: now,
                                        initialDateRange: range);
                                    if (r != null && mounted) {
                                      setState(() {
                                        range = r;
                                        limit = 30;
                                      });
                                    }
                                  }),
                              if (range != null)
                                TextButton(
                                    onPressed: () =>
                                        setState(() => range = null),
                                    child: const Text('全部'))
                            ]),
                            if (logs.isNotEmpty)
                              GlassCard(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(range == null ? '近 7 天' : '所选日期',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16)),
                                    const SizedBox(height: 12),
                                    Row(children: [
                                      for (final (v, label) in [
                                        (DoseState.taken, '已服'),
                                        (DoseState.skipped, '跳过'),
                                        (DoseState.delayed, '延后待确认')
                                      ])
                                        Expanded(
                                            child: Column(children: [
                                          Text(
                                              '${recent.where((e) => e.status == v).length}',
                                              style: TextStyle(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w800,
                                                  color: context.inkPillBg)),
                                          Text(label,
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: context.inkSecondary))
                                        ]))
                                    ])
                                  ])),
                            if (filtered.isNotEmpty)
                              Padding(
                                  padding: const EdgeInsets.all(12),
                                  child:
                                      DoseTrend(logs: filtered, range: range)),
                            if (filtered.isEmpty)
                              const GlassCard(
                                  child: Text('还没有用药记录，完成打卡后可在这里查看。')),
                            if (filtered.length > limit)
                              TextButton(
                                  onPressed: () => setState(() => limit += 30),
                                  child:
                                      Text('显示更多（$limit/${filtered.length}）')),
                            for (final l in filtered.take(limit))
                              ListTile(
                                  contentPadding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  leading: Icon(
                                      l.status == DoseState.taken
                                          ? Icons.check_circle_outline
                                          : Icons.schedule,
                                      color: context.inkPillBg),
                                  title: Text('${l.name}  ·  ${l.dose}'),
                                  subtitle: Text(
                                      '计划 ${_date(l.planned)}\n${_status(l)}  ·  记录于 ${_date(l.recorded)}')),
                          ],
                          const SizedBox(height: 15),
                          ValueListenableBuilder(
                              valueListenable: Reminders.status,
                              builder: (context, status, _) =>
                                  status.startsWith('已排程') ||
                                          status.startsWith('通知已开启')
                                      ? Text(status,
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: context.inkSecondary))
                                      : const SizedBox.shrink()),
                          Wrap(children: [
                            TextButton(
                                onPressed: () =>
                                    Reminders.sync(b, request: true),
                                child: const Text('开启或重排通知')),
                            if (Platform.isAndroid)
                              TextButton(
                                  onPressed: () =>
                                      Reminders.sync(b, exact: true),
                                  child: const Text('精确提醒权限'))
                          ]),
                          Text(
                              '系统按时间滚动安排最近 60 条通知，请定期打开续排。用药数据仅保存在本机和加密备份。延后只调整这一次通知，不调整后续计划。未打卡不代表漏服，请按医嘱核对。',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: context.inkSecondary,
                                  height: 1.6)),
                        ])))));
  }
}
