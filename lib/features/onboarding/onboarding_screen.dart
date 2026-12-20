import '../../core/widgets/bay.dart';
import '../../core/widgets/motion_widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  String _role = 'mom';
  bool _useDueDate = false;
  DateTime? date;
  bool busy = false;
  final name = TextEditingController();
  final height = TextEditingController();
  final weight = TextEditingController();
  final form = GlobalKey<FormState>();
  DateTime get first =>
      _useDueDate ? DateUtils.addDaysToDate(date!, -280) : date!;
  DateTime get due => DateUtils.addDaysToDate(first, 280);
  @override
  void dispose() {
    name.dispose();
    height.dispose();
    weight.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final result = await showDatePicker(
        context: context,
        firstDate: DateUtils.addDaysToDate(today, _useDueDate ? -20 : -300),
        lastDate: DateUtils.addDaysToDate(today, _useDueDate ? 280 : 0),
        initialDate:
            date ?? (_useDueDate ? DateUtils.addDaysToDate(today, 160) : today));
    if (mounted && result != null) setState(() => date = result);
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) return;
    if (date == null) {
      await pick();
      return;
    }
    final cfg = ref.read(bumpAppProvider).config.copyWith(
        role: _role,
        nickname: _role == 'dad' ? '准爸爸' : '准妈妈',
        babyNickname: name.text.trim().isEmpty ? '小宝贝' : name.text.trim(),
        lmpDate: first,
        dueDate: due,
        preHeightCm: double.tryParse(height.text),
        preWeightKg: double.tryParse(weight.text));
    setState(() => busy = true);
    try {
      await ref.read(bumpAppProvider.notifier).completeOnboarding(cfg);
      if (mounted) context.go('/home');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法保存，请检查本机存储后重试')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy 年 M 月 d 日');
    final cfg =
        date == null ? null : PregnancyConfig(lmpDate: first, dueDate: due);
    Widget number(TextEditingController c, String label) => TextFormField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        validator: (s) {
          if (s == null || s.trim().isEmpty) return null;
          final n = double.tryParse(s);
          return n != null && n.isFinite && n > 0 && n < 1000
              ? null
              : '请填写有效数值';
        });
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 570),
                    child: Form(
                        key: form,
                        child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
                            children: [
                              Bay(
                                  week: cfg?.currentWeek ?? 20,
                                  height: 188,
                                  child: const Padding(
                                      padding:
                                          EdgeInsets.fromLTRB(20, 29, 0, 0),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('小满孕记',
                                                style: TextStyle(
                                                    fontSize: 27,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                            SizedBox(height: 9),
                                            Text('从今天起，\n一起等你长大。',
                                                style: TextStyle(
                                                    fontSize: 15, height: 1.5))
                                          ]))),
                              const SizedBox(height: 22),
                              const SectionHeader(title: '我想以这个身份记录'),
                              const SizedBox(height: 12),
                              SoftSegmentedSwitch<String>(
                                  items: const [('mom', '准妈妈'), ('dad', '准爸爸')],
                                  selected: _role,
                                  onChanged: (v) => setState(() => _role = v)),
                              const SizedBox(height: 20),
                              const SectionHeader(title: '从哪一天开始算？'),
                              const SizedBox(height: 10),
                              FadeSlideIn(
                                  delayMs: 60,
                                  child: GlassCard(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(children: [
                                        SoftSegmentedSwitch<bool>(
                                            items: const [
                                              (false, '末次月经'),
                                              (true, '已知预产期')
                                            ],
                                            selected: _useDueDate,
                                            onChanged: (v) => setState(() {
                                                  if (date != null) {
                                                    date = v ? due : first;
                                                  }
                                                  _useDueDate = v;
                                                })),
                                        ListTile(
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 6),
                                            onTap: pick,
                                            leading: const Icon(
                                                CupertinoIcons.calendar),
                                            trailing: const Icon(
                                                CupertinoIcons.chevron_right,
                                                size: 16),
                                            title: Text(
                                                date == null
                                                    ? _useDueDate
                                                        ? '选择预产期'
                                                        : '选择末次月经第一天'
                                                    : fmt.format(date!),
                                                style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600))),
                                        if (cfg != null)
                                          FadeSlideIn(
                                              child: Text(
                                                  '孕 ${cfg.currentWeek} 周 ${cfg.currentDayRemainder} 天  ·  预产期 ${DateFormat('M月d日').format(due)}',
                                                  style: TextStyle(
                                                      color:
                                                          context.inkPillBg))),
                                      ]))),
                              const SizedBox(height: 18),
                              TextFormField(
                                  controller: name,
                                  maxLength: 16,
                                  decoration: const InputDecoration(
                                      labelText: '宝宝昵称（选填）', counterText: '')),
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(child: number(height, '身高 cm（选填）')),
                                const SizedBox(width: 10),
                                Expanded(child: number(weight, '孕前 kg（选填）'))
                              ]),
                              const SizedBox(height: 22),
                              FilledButton(
                                  onPressed: busy ? null : submit,
                                  child: Text(busy ? '保存中…' : '开启小满孕记')),
                              const SizedBox(height: 11),
                              Text('默认保存在本机。家庭同步和 AI 可稍后开启。',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: context.inkSecondary,
                                      fontSize: 12))
                            ]))))));
  }
}
