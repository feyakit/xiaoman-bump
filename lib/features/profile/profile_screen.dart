import '../companion/hub.dart';
import '../../core/widgets/bay.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/services/app_update_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';
import '../../core/widgets/update_dialog.dart';

/// Tab 5: 我的（标准母婴 App 个人中心：宝宝档案 + 待产包/日记/紧急卡 + 同步与设置）
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String _versionLabel = '';
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    AppUpdateService.getCurrentVersion().then((v) {
      if (mounted) setState(() => _versionLabel = 'v$v');
    });
  }

  Future<void> _handleCheckUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final info = await AppUpdateService.checkForUpdate();
      if (!mounted) return;
      if (info.hasUpdate) {
        await showAppUpdateDialog(context, info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('当前已是最新版本 v${info.currentVersion}')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('检查更新失败，请检查网络后重试')),
      );
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _showCalibrateSheet(PregnancyConfig config) async {
    var useDueDate = false;
    var cycle = config.cycleLengthDays;
    var lmp = DateUtils.dateOnly(config.lmpDate);
    var due = DateUtils.dateOnly(config.dueDate);
    final fmt = DateFormat('yyyy 年 M 月 d 日');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final preview = PregnancyConfig(
            lmpDate: lmp,
            dueDate: due,
            cycleLengthDays: cycle,
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('校准孕期与周期',
                      style: AppType.serif(20, color: ctx.inkPrimary)),
                  const SizedBox(height: 12),
                  SoftSegmentedSwitch<bool>(
                    items: const [(false, '末次月经'), (true, '已知预产期')],
                    selected: useDueDate,
                    onChanged: (v) => setModalState(() => useDueDate = v),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(CupertinoIcons.calendar),
                    trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                    title: Text(
                      useDueDate
                          ? '预产期：${fmt.format(due)}'
                          : '末次月经：${fmt.format(lmp)}',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    onTap: () async {
                      final today = DateUtils.dateOnly(DateTime.now());
                      final firstDate =
                          DateUtils.addDaysToDate(today, useDueDate ? -20 : -300);
                      final lastDate =
                          DateUtils.addDaysToDate(today, useDueDate ? 300 : 0);
                      var initial = useDueDate ? due : lmp;
                      if (initial.isBefore(firstDate)) initial = firstDate;
                      if (initial.isAfter(lastDate)) initial = lastDate;
                      final picked = await showDatePicker(
                        context: ctx,
                        helpText: useDueDate ? '选择预产期' : '选择末次月经第一天',
                        firstDate: firstDate,
                        lastDate: lastDate,
                        initialDate: initial,
                      );
                      if (picked == null) return;
                      setModalState(() {
                        if (useDueDate) {
                          due = picked;
                          lmp = PregnancyConfig.calcLmpDate(due,
                              cycleLengthDays: cycle);
                        } else {
                          lmp = picked;
                          due = PregnancyConfig.calcDueDate(lmp,
                              cycleLengthDays: cycle);
                        }
                      });
                    },
                  ),
                  if (!useDueDate)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.repeat, size: 18),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              '月经周期（默认 28 天）',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: ctx.inkSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                cycle > PregnancyConfig.minCycleLengthDays
                                    ? () => setModalState(() {
                                          cycle--;
                                          due = PregnancyConfig.calcDueDate(lmp,
                                              cycleLengthDays: cycle);
                                        })
                                    : null,
                            icon: const Icon(CupertinoIcons.minus_circle,
                                size: 20),
                          ),
                          SizedBox(
                            width: 48,
                            child: Text(
                              '$cycle 天',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                cycle < PregnancyConfig.maxCycleLengthDays
                                    ? () => setModalState(() {
                                          cycle++;
                                          due = PregnancyConfig.calcDueDate(lmp,
                                              cycleLengthDays: cycle);
                                        })
                                    : null,
                            icon: const Icon(CupertinoIcons.plus_circle,
                                size: 20),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    '当前折算：孕 ${preview.currentWeek} 周 + ${preview.currentDayRemainder} 天 · 预产期 ${DateFormat('yyyy.MM.dd').format(due)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ctx.inkPillBg),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '未完成且未手动改期的默认产检日程将同步更新。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: ctx.inkMuted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('保存校准'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (saved == true && mounted) {
      await ref.read(bumpAppProvider.notifier).updatePregnancyDates(
            lmpDate: lmp,
            dueDate: due,
            cycleLengthDays: cycle,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(bumpAppProvider);
    final config = appState.config;
    final bagChecked = appState.checklist.where((e) => e.isChecked).length;
    final bagTotal = appState.checklist.length;
    final diaryCount = appState.diaryEntries.length;

    final width = MediaQuery.sizeOf(context).width;
    final gutter = width < 360
        ? 12.0
        : width > 716
            ? (width - 680) / 2
            : 18.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeading('我的', '家庭档案与偏好',
                    action: IconButton.filledTonal(
                        icon: const Icon(CupertinoIcons.calendar),
                        tooltip: '校准孕期与周期',
                        onPressed: () => _showCalibrateSheet(config))),
                FadeSlideIn(
                  child: GlassCard(
                    padding: const EdgeInsets.all(18),
                    radius: 26,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.inkPillBg,
                              ),
                              child: Text(
                                config.role == 'dad' ? '爸' : '妈',
                                style: AppType.serif(
                                  22,
                                  color: context.inkPillFg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${config.nickname} · ${config.babyNickname}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.serif(
                                      20,
                                      color: context.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '孕 ${config.currentWeek} 周+${config.currentDayRemainder} 天 · 距见面 ${config.daysRemaining} 天',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '预产期 ${DateFormat('yyyy.MM.dd').format(config.dueDate)}${config.cycleLengthDays == 28 ? '' : ' · 周期 ${config.cycleLengthDays} 天'}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SoftSegmentedSwitch<String>(
                          items: const [
                            ('mom', '准妈妈视角'),
                            ('dad', '准爸爸视角'),
                          ],
                          selected: config.role == 'dad' ? 'dad' : 'mom',
                          onChanged: (role) =>
                              ref.read(bumpAppProvider.notifier).updateConfig(
                                    config.copyWith(
                                      role: role,
                                      nickname: const ['准爸爸', '准妈妈'].contains(config.nickname)
                                          ? (role == 'dad' ? '准爸爸' : '准妈妈') : config.nickname,
                                    ),
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),
                const SectionHeader(title: '日记与待产准备'),
                const SizedBox(height: 10),

                // 双列奶油统计卡（灰字小标题 + 衬线大数字）
                FadeSlideIn(
                  delayMs: 80,
                  child: Row(
                    children: [
                      Expanded(
                        child: GlassCard(
                          onTap: () => context.push('/checklist-detail'),
                          padding: const EdgeInsets.all(16),
                          radius: 24,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '待产包清单',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$bagChecked/$bagTotal',
                                style: AppType.serif(
                                  28,
                                  color: context.inkPrimary,
                                  tabular: true,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '点击勾选准备进度',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GlassCard(
                          onTap: () => context.push('/checklist-detail?tab=1'),
                          padding: const EdgeInsets.all(16),
                          radius: 24,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '孕期日记',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$diaryCount 篇',
                                style: AppType.serif(
                                  28,
                                  color: context.inkPrimary,
                                  tabular: true,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '记录此刻心情与瞬间',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 陪伴手册与就诊资料（收纳原首页冗余的陪伴/回顾/就诊看板）
                GlassCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const Hub()),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  radius: 22,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.inkChip,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(CupertinoIcons.doc_text_fill,
                            size: 16, color: context.inkPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '陪伴手册与就诊资料',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '本周回顾、家庭分工、育儿笔记与就诊清单',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: context.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.chevron_right,
                          size: 14, color: context.inkMuted),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 十月孕记 · 纪念册导出入口
                GlassCard(
                  onTap: () => context.push('/memory-book'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  radius: 22,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.inkChip,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(CupertinoIcons.book_fill,
                            size: 16, color: context.inkPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '生成十月孕记纪念册',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '汇总孕周里程碑、产检足迹与温暖日记',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: context.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.chevron_right,
                          size: 14, color: context.inkMuted),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 住院紧急联系卡
                GlassCard(
                  onTap: () => context.push('/emergency-card'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  radius: 22,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.inkPeachSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(CupertinoIcons.phone_fill,
                            size: 16, color: AppColors.ember),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '住院紧急联系卡',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '血型、过敏史、产检医院与一键拨号',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: context.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        config.hospitalName.isEmpty
                            ? '待完善'
                            : config.hospitalName,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.inkSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.chevron_right,
                          size: 14, color: context.inkMuted),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                const SectionHeader(title: '同步与偏好'),
                const SizedBox(height: 8),

                GlassCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  radius: 22,
                  child: Column(
                    children: [
                      _ProfileMenuRow(
                        icon: CupertinoIcons.cloud,
                        iconColor: AppColors.hazeBlue,
                        iconBg: AppColors.hazeSoft,
                        title: '家庭同步、备份与 AI',
                        trailing: '设置',
                        onTap: () => context.push('/settings'),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.wheatSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(CupertinoIcons.moon,
                                  size: 17, color: AppColors.wheatGold),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                '夜间深色模式',
                                style: TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                            ),
                            CupertinoSwitch(
                              value: config.darkMode,
                              activeTrackColor: AppColors.primaryCoral,
                              onChanged: (v) => ref
                                  .read(bumpAppProvider.notifier)
                                  .updateConfig(config.copyWith(darkMode: v)),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      _ProfileMenuRow(
                        icon: CupertinoIcons.arrow_down_circle,
                        iconColor: AppColors.sageGreen,
                        iconBg: AppColors.sageSoft,
                        title: AppUpdateService.preview ? '海湾体验版' : '检查在线更新',
                        trailing: _checkingUpdate
                            ? '检查中...'
                            : (_versionLabel.isEmpty ? '查看版本' : _versionLabel),
                        onTap: AppUpdateService.preview
                            ? () => showAboutDialog(
                                context: context,
                                applicationName: '小满孕记',
                                applicationVersion: _versionLabel)
                            : _handleCheckUpdate,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    '小满孕记仅作家庭日常记录与健康参考，不替代医院临床诊断。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String trailing;
  final VoidCallback onTap;

  const _ProfileMenuRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
            ),
            Text(
              trailing,
              style:
                  const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(width: 4),
            const Icon(CupertinoIcons.chevron_right,
                size: 14, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
