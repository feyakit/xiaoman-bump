import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

/// 十月孕记 · 孕期纪念册预览与一键导出（纯 Dawn Chapter 纸感手账风格）
class MemoryBookScreen extends ConsumerWidget {
  const MemoryBookScreen({super.key});

  static String buildMarkdown(BumpAppState state) {
    final c = state.config;
    final doneCheckups = state.checkups.where((e) => e.isCompleted).toList();
    final totalKicks =
        state.kickSessions.fold<int>(0, (sum, s) => sum + s.effectiveCount);
    final latestWeights =
        state.healthMetrics.where((m) => m.metricType == 'weight').toList();
    final df = DateFormat('yyyy.MM.dd');

    final buf = StringBuffer()
      ..writeln('# 小满孕记 · 致 ${c.babyNickname} 的十月纪念册')
      ..writeln()
      ..writeln('- **当前孕周**：孕 ${c.currentWeek} 周 + ${c.currentDayRemainder} 天')
      ..writeln('- **预产期**：${df.format(c.dueDate)}（距见面 ${c.daysRemaining} 天）')
      ..writeln('- **累计有效胎动**：$totalKicks 次（共 ${state.kickSessions.length} 轮）')
      ..writeln(
          '- **已完成产检**：${doneCheckups.length} / ${state.checkups.length} 次')
      ..writeln(
          '- **待产包进度**：${state.checklist.where((e) => e.isChecked).length} / ${state.checklist.length} 件')
      ..writeln('- **孕期日记**：${state.diaryEntries.length} 篇');

    if (latestWeights.isNotEmpty) {
      buf.writeln(
          '- **最近体重**：${latestWeights.first.valuePrimary.toStringAsFixed(1)} kg');
    }

    if (doneCheckups.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## 已完成产检足迹');
      for (final item in doneCheckups) {
        final dateStr =
            item.scheduledDate != null ? df.format(item.scheduledDate!) : '';
        buf.writeln(
            '- 孕 ${item.weekNumber} 周 · ${item.title}${dateStr.isNotEmpty ? '（$dateStr）' : ''}');
        if (item.note != null && item.note!.trim().isNotEmpty) {
          buf.writeln('  > ${item.note!.trim()}');
        }
      }
    }

    if (state.diaryEntries.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## 孕期温暖日记');
      for (final entry in state.diaryEntries.reversed) {
        buf
          ..writeln(
              '### ${df.format(entry.createdAt)} · 孕 ${entry.weekNumber} 周')
          ..writeln(entry.content.trim())
          ..writeln();
      }
    }

    buf
      ..writeln()
      ..writeln('---')
      ..writeln('_由「小满孕记」生成，内容仅供家庭纪念参考。_');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bumpAppProvider);
    final config = state.config;
    final doneCheckups = state.checkups.where((e) => e.isCompleted).toList();
    final totalKicks =
        state.kickSessions.fold<int>(0, (sum, s) => sum + s.effectiveCount);
    final df = DateFormat('yyyy.MM.dd');

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('十月孕记纪念册')),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FadeSlideIn(
                  child: Column(
                    children: [
                      DawnCoverArt(
                        week: config.currentWeek.clamp(4, 40),
                        subtitle: config.babyNickname,
                        width: 124,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '致 ${config.babyNickname} 的孕期纪念',
                        textAlign: TextAlign.center,
                        style: AppType.serif(
                          24,
                          color: context.inkPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '预产期 ${df.format(config.dueDate)} · 距见面 ${config.daysRemaining} 天',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 纪念数据四格奶油卡
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  radius: 26,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _BookStatCell(
                              label: '当前孕周',
                              value: '${config.currentWeek}周',
                            ),
                          ),
                          Expanded(
                            child: _BookStatCell(
                              label: '有效胎动',
                              value: '$totalKicks次',
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _BookStatCell(
                              label: '完成产检',
                              value:
                                  '${doneCheckups.length}/${state.checkups.length}',
                            ),
                          ),
                          Expanded(
                            child: _BookStatCell(
                              label: '孕期日记',
                              value: '${state.diaryEntries.length}篇',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 日记摘录（Dawn Chapter Pull Quote 风格）
                if (state.diaryEntries.isNotEmpty) ...[
                  const SectionHeader(title: '温暖摘录'),
                  const SizedBox(height: 10),
                  ...state.diaryEntries.take(3).map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  context.inkPeachSoft,
                                  context.inkPeachTint,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border(
                                left: BorderSide(
                                  color: context.inkAccent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '「${entry.content.trim()}」',
                                  style: AppType.serif(
                                    15.5,
                                    color: context.inkPrimary,
                                    height: 1.5,
                                    style: FontStyle.italic,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '孕 ${entry.weekNumber} 周 · ${df.format(entry.createdAt)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 8),
                ],

                SizedBox(
                  width: double.infinity,
                  child: InkPillButton(
                    label: '复制全部文字（Markdown）',
                    icon: CupertinoIcons.doc_on_doc,
                    height: 50,
                    onTap: () async {
                      final text = buildMarkdown(state);
                      await Clipboard.setData(ClipboardData(text: text));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('已复制十月孕记纪念册，可粘贴到备忘录或微信保存'),
                          ),
                        );
                      }
                    },
                  ),
                ),

                const SizedBox(height: 14),
                Text(
                  '小满孕记仅作家庭日常记录与纪念用途，不替代医院临床诊断。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.inkMuted,
                    height: 1.5,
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

class _BookStatCell extends StatelessWidget {
  final String label;
  final String value;

  const _BookStatCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: context.inkSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppType.serif(26, color: context.inkPrimary, tabular: true),
        ),
      ],
    );
  }
}
