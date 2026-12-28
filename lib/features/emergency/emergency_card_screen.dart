import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/app_state.dart';
import '../../core/services/app_update_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

class EmergencyCardScreen extends ConsumerStatefulWidget {
  const EmergencyCardScreen({super.key});

  @override
  ConsumerState<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends ConsumerState<EmergencyCardScreen> {
  late TextEditingController _hospitalCtrl;
  late TextEditingController _hospitalPhoneCtrl;
  late TextEditingController _partnerPhoneCtrl;
  late TextEditingController _bloodCtrl;
  late TextEditingController _allergyCtrl;

  @override
  void initState() {
    super.initState();
    final c = ref.read(bumpAppProvider).config;
    _hospitalCtrl = TextEditingController(text: c.hospitalName);
    _hospitalPhoneCtrl = TextEditingController(text: c.hospitalPhone);
    _partnerPhoneCtrl = TextEditingController(text: c.partnerPhone);
    _bloodCtrl = TextEditingController(text: c.bloodType);
    _allergyCtrl = TextEditingController(text: c.allergies);
  }

  @override
  void dispose() {
    _hospitalCtrl.dispose();
    _hospitalPhoneCtrl.dispose();
    _partnerPhoneCtrl.dispose();
    _bloodCtrl.dispose();
    _allergyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final c = ref.read(bumpAppProvider).config;
    await ref.read(bumpAppProvider.notifier).updateConfig(
          c.copyWith(
            hospitalName: _hospitalCtrl.text.trim(),
            hospitalPhone: _hospitalPhoneCtrl.text.trim(),
            partnerPhone: _partnerPhoneCtrl.text.trim(),
            bloodType: _bloodCtrl.text.trim(),
            allergies: _allergyCtrl.text.trim().isEmpty ? '无' : _allergyCtrl.text.trim(),
          ),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('住院紧急联系卡已保存')),
      );
    }
  }

  Future<void> _copyText(String label, String value) async {
    if (value.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value.trim()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已复制$label：$value')),
      );
    }
  }

  Future<void> _dialOrHint(String label, String value) async {
    final phone = value.trim();
    if (phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('请先填写并保存$label')),
        );
      }
      return;
    }
    final ok = await AppUpdateService.dialPhone(phone);
    if (!ok && mounted) {
      await _copyText(label, phone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(bumpAppProvider).config;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('住院紧急联系卡'),
        actions: [
          TextButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Dawn Chapter 奶油急救卡片（带双一键拨号胶囊）
                FadeSlideIn(
                  child: GlassCard(
                    radius: 26,
                    padding: const EdgeInsets.all(18),
                    tint: context.inkPeachTint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: context.inkPeachSoft,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                CupertinoIcons.phone_fill,
                                size: 19,
                                color: context.inkAccent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    config.hospitalName.isEmpty
                                        ? '孕晚期急救速览'
                                        : config.hospitalName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.serif(
                                      20,
                                      color: context.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '孕 ${config.currentWeek} 周+${config.currentDayRemainder} 天 · 血型 ${config.bloodType.isEmpty ? "待填" : config.bloodType}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: InkPillButton(
                                label: '拨打医院急诊',
                                icon: CupertinoIcons.phone_fill,
                                height: 44,
                                onTap: () => _dialOrHint(
                                  '产科急诊电话',
                                  _hospitalPhoneCtrl.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SpringTap(
                                onTap: () => _dialOrHint(
                                  '紧急联系人电话',
                                  _partnerPhoneCtrl.text,
                                ),
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: context.inkCard,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: context.inkHairline,
                                    ),
                                  ),
                                  child: Text(
                                    '呼叫紧急联系人',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: context.inkPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  radius: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '档案信息编辑',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _hospitalCtrl,
                        decoration: const InputDecoration(
                          labelText: '建档 / 分娩医院名称',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _hospitalPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: '产科急诊电话',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: '复制号码',
                            icon: Icon(CupertinoIcons.doc_on_doc,
                                size: 18, color: context.inkAccent),
                            onPressed: () =>
                                _copyText('产科急诊电话', _hospitalPhoneCtrl.text),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _partnerPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: '伴侣 / 紧急联系人电话',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: '复制号码',
                            icon: Icon(CupertinoIcons.doc_on_doc,
                                size: 18, color: context.inkAccent),
                            onPressed: () =>
                                _copyText('紧急联系人电话', _partnerPhoneCtrl.text),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _bloodCtrl,
                              decoration: const InputDecoration(
                                labelText: '血型（如 O型 Rh+）',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: TextField(
                              controller: _allergyCtrl,
                              decoration: const InputDecoration(
                                labelText: '药物过敏史',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _save,
                          child: const Text('保存紧急联系卡'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: '什么情况需要立刻去医院？'),
                const SizedBox(height: 8),
                const GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _WarningBullet(text: '破水（羊水清亮或微黄流出，不受控制）— 请立即平躺前往医院。'),
                      SizedBox(height: 8),
                      _WarningBullet(text: '规律宫缩达到 5-1-1（间隔约 5 分钟、持续约 1 分钟、持续 1 小时）。'),
                      SizedBox(height: 8),
                      _WarningBullet(text: '阴道鲜红色出血量超过平时月经量，或伴随持续剧烈腹痛。'),
                      SizedBox(height: 8),
                      _WarningBullet(text: '胎动明显减少（如 1 小时不足 3 次）或突然异常剧烈后不动。'),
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

class _WarningBullet extends StatelessWidget {
  final String text;
  const _WarningBullet({required this.text});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Icon(CupertinoIcons.circle_fill, size: 6, color: context.inkDanger),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : context.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
