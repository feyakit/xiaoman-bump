import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class HealthMetricsScreen extends ConsumerStatefulWidget {
  final String? add;
  const HealthMetricsScreen({super.key, this.add});

  @override
  ConsumerState<HealthMetricsScreen> createState() =>
      _HealthMetricsScreenState();
}

class _HealthMetricsScreenState extends ConsumerState<HealthMetricsScreen> {
  String _selectedType = 'weight';

  @override
  void initState() {
    super.initState();
    if (['weight', 'blood_sugar', 'blood_pressure'].contains(widget.add)) {
      _selectedType = widget.add!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAddDialog();
      });
    }
  }

  Future<void> _showAddDialog() async {
    final form = GlobalKey<FormState>();
    bool saving = false;
    String? failure;
    String? validate(String? text) {
      final number = double.tryParse(text?.trim() ?? '');
      return number == null || !number.isFinite || number <= 0 ? '请输入大于 0 的有效数值' : null;
    }
    final primaryCtrl = TextEditingController();
    final secondaryCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String sugarTag = '空腹';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Form(
          key: form, child: SingleChildScrollView(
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
              Text(
                _selectedType == 'weight'
                    ? '记录体重 (kg)'
                    : _selectedType == 'blood_sugar'
                        ? '记录血糖 (mmol/L)'
                        : '记录血压 (mmHg)',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              if (_selectedType == 'blood_sugar') ...[
                Wrap(
                  spacing: 8,
                  children: ['空腹', '早餐后2h', '午餐后2h', '晚餐后2h']
                      .map((t) => ChoiceChip(
                            label:
                                Text(t, style: const TextStyle(fontSize: 12)),
                            selected: sugarTag == t,
                            onSelected: (_) =>
                                setModalState(() => sugarTag = t),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                validator: validate,
                controller: primaryCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _selectedType == 'weight'
                      ? '当前体重 (kg)'
                      : _selectedType == 'blood_sugar'
                          ? '血糖值 (mmol/L)'
                          : '收缩压 / 高压 (mmHg)',
                ),
              ),
              if (_selectedType == 'blood_pressure') ...[
                const SizedBox(height: 10),
                TextFormField(
                  validator: validate,
                  controller: secondaryCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: '舒张压 / 低压 (mmHg)'),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: '备注（选填）'),
              ),
              if (failure != null) Text(failure!, style: TextStyle(color: ctx.inkDanger)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: saving ? null : () async {
                    if (saving || !form.currentState!.validate()) return;
                    setModalState(() { saving = true; failure = null; });
                    final v1 = double.parse(primaryCtrl.text.trim());
                    final v2 = _selectedType == 'blood_pressure'
                        ? double.parse(secondaryCtrl.text.trim()) : null;
                    final metric = HealthMetric(
                      id: const Uuid().v4(),
                      metricType: _selectedType,
                      valuePrimary: v1,
                      valueSecondary: v2,
                      tag: _selectedType == 'blood_sugar' ? sugarTag : null,
                      recordedAt: DateTime.now(),
                      note: noteCtrl.text.trim().isEmpty
                          ? null
                          : noteCtrl.text.trim(),
                    );
                    try {
                      await ref.read(bumpAppProvider.notifier).addHealthMetric(metric);
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (_) {
                      if (ctx.mounted) {
                        setModalState(() {
                          failure = '保存失败，请检查设备剩余空间后重试';
                          saving = false;
                        });
                      }
                    }
                  },
                  child: Text(saving ? '正在保存…' : '保存记录'),
                ),
              ),
            ],
          ),
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(bumpAppProvider);
    final config = appState.config;
    final filtered = appState.healthMetrics
        .where((m) => m.metricType == _selectedType)
        .toList();
    final (minGain, maxGain) = config.recommendedTotalWeightGain;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('体征曲线')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: context.inkPillBg,
        foregroundColor: context.inkPillFg,
        elevation: 4,
        icon: const Icon(CupertinoIcons.add, size: 18),
        label: const Text('记一笔',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
      ),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SoftSegmentedSwitch<String>(
                  items: const [
                    ('weight', '体重'),
                    ('blood_sugar', '血糖'),
                    ('blood_pressure', '血压'),
                  ],
                  selected: _selectedType,
                  onChanged: (v) => setState(() => _selectedType = v),
                ),
                const SizedBox(height: 14),
                if (_selectedType == 'weight') ...[
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(spacing: 12, runSpacing: 6,
                          children: [
                            const Text('体重变化趋势',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)),
                            if (config.preWeightKg != null)
                              StatusPill(
                                text:
                                    '孕前 ${config.preWeightKg!.toStringAsFixed(1)} kg',
                                textColor: context.inkSuccess,
                                bgColor: context.inkChip,
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        if (config.preBmi != null)
                          Text(
                            '按孕前 BMI 参考，整个孕期建议总增重 ${minGain.toStringAsFixed(1)} ~ ${maxGain.toStringAsFixed(1)} kg',
                            style: TextStyle(
                                fontSize: 11.5, color: context.inkSecondary),
                          ),
                        const SizedBox(height: 16),
                        if (filtered.length < 2)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 26),
                            child: Center(
                              child: Text(
                                '记录 2 次及以上体重后将自动绘制趋势曲线',
                                style: TextStyle(
                                    color: context.inkSecondary,
                                    fontSize: 12),
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            height: 175,
                            child: _WeightLineChart(
                                metrics: filtered.reversed.toList()),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_selectedType == 'blood_sugar') ...[
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.info_circle,
                            size: 17, color: context.inkInfo),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '妊娠期血糖参考：空腹 < 5.1 mmol/L，餐后 2 小时 < 6.7 mmol/L。',
                            style: TextStyle(
                                fontSize: 12, color: context.inkSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const SectionHeader(title: '历史记录'),
                const SizedBox(height: 8),
                if (filtered.isEmpty)
                  GlassCard(
                    child: Text('暂无记录，点击右下角「记一笔」开始吧。',
                        style: TextStyle(
                            fontSize: 12.5, color: context.inkSecondary)),
                  )
                else
                  GlassCard(
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                    child: Column(
                      children: [
                        for (int i = 0; i < filtered.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Builder(builder: (_) {
                            final m = filtered[i];
                            final isHighSugar = m.metricType == 'blood_sugar' &&
                                ((m.tag == '空腹' && m.valuePrimary >= 5.1) ||
                                    (m.tag != '空腹' && m.valuePrimary >= 6.7));
                            final valueText = m.metricType == 'weight'
                                ? '${m.valuePrimary.toStringAsFixed(1)} kg'
                                : m.metricType == 'blood_sugar'
                                    ? '${m.valuePrimary.toStringAsFixed(1)} mmol/L'
                                    : '${m.valuePrimary.toInt()} / ${m.valueSecondary?.toInt() ?? "--"} mmHg';
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              valueText,
                                              style: TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                                color: isHighSugar
                                                    ? context.inkDanger
                                                    : null,
                                              ),
                                            ),
                                            if (m.tag != null) ...[
                                              const SizedBox(width: 8),
                                              StatusPill(
                                                text: m.tag!,
                                                textColor: isHighSugar
                                                    ? context.inkDanger
                                                    : context.inkInfo,
                                                bgColor: isHighSugar
                                                    ? context.inkPeachSoft
                                                    : context.inkChip,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${DateFormat('yyyy.MM.dd HH:mm').format(m.recordedAt)}${m.note != null ? ' · ${m.note}' : ''}',
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color: context.inkSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(CupertinoIcons.trash,
                                        size: 17),
                                    color: context.inkMuted,
                                    onPressed: () => ref
                                        .read(bumpAppProvider.notifier)
                                        .deleteHealthMetric(m.id),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeightLineChart extends StatelessWidget {
  final List<HealthMetric> metrics;
  const _WeightLineChart({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (int i = 0; i < metrics.length; i++)
        FlSpot(i.toDouble(), metrics[i].valuePrimary),
    ];
    final values = metrics.map((e) => e.valuePrimary);
    final minY = (values.reduce((a, b) => a < b ? a : b) - 1.5).floorToDouble();
    final maxY = (values.reduce((a, b) => a > b ? a : b) + 1.5).ceilToDouble();

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.inkHairline.withAlpha(150),
            strokeWidth: 0.8,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= metrics.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('MM.dd').format(metrics[idx].recordedAt),
                    style: TextStyle(
                        fontSize: 10, color: context.inkSecondary),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: false,
            color: context.inkPillBg,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: context.inkPillBg.withAlpha(22),
            ),
          ),
        ],
      ),
    );
  }
}
