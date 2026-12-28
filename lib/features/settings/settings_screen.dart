import '../companion/hub.dart';
import 'privacy.dart';
import 'backup_panel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _inviteCtrl;
  late TextEditingController _aiBaseUrlCtrl;
  late TextEditingController _aiApiKeyCtrl;
  late TextEditingController _aiModelCtrl;
  late TextEditingController _supabaseUrlCtrl;
  late TextEditingController _supabaseKeyCtrl;
  bool _syncing = false;
  bool _showCode = false;

  @override
  void initState() {
    super.initState();
    final c = ref.read(bumpAppProvider).config;
    _inviteCtrl = TextEditingController(text: c.inviteCode);
    _aiBaseUrlCtrl = TextEditingController(text: c.aiBaseUrl);
    _aiApiKeyCtrl = TextEditingController(text: c.aiApiKey);
    _aiModelCtrl = TextEditingController(text: c.aiModel);
    _supabaseUrlCtrl = TextEditingController(text: c.supabaseUrl);
    _supabaseKeyCtrl = TextEditingController(text: c.supabaseAnonKey);
  }

  @override
  void dispose() {
    _inviteCtrl.dispose();
    _aiBaseUrlCtrl.dispose();
    _aiApiKeyCtrl.dispose();
    _aiModelCtrl.dispose();
    _supabaseUrlCtrl.dispose();
    _supabaseKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings({bool notify = true}) async {
    final c = ref.read(bumpAppProvider).config;
    await ref.read(bumpAppProvider.notifier).updateConfig(
          c.copyWith(
            inviteCode: _inviteCtrl.text.trim().toLowerCase(),
            aiBaseUrl: _aiBaseUrlCtrl.text.trim(),
            aiApiKey: _aiApiKeyCtrl.text.trim(),
            aiModel: _aiModelCtrl.text.trim(),
            supabaseUrl: _supabaseUrlCtrl.text.trim(),
            supabaseAnonKey: _supabaseKeyCtrl.text.trim(),
          ),
        );
    if (mounted && notify) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('配置已保存')),
      );
    }
  }

  void _applyAiPreset(String baseUrl, String model) {
    setState(() {
      _aiBaseUrlCtrl.text = baseUrl;
      _aiModelCtrl.text = model;
    });
  }

  Future<void> _transfer(
      {bool merge = false, bool pull = false, bool undo = false}) async {
    if (_syncing) return;
    if (pull || undo) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: Text(merge
                    ? '合并两端记录？'
                    : undo
                        ? '撤销上一次拉取？'
                        : '替换本机记录？'),
                content: Text(merge
                    ? '保留双方独立修改，冲突时停止。核对合并结果后请上传，伴侣才会收到。用药档案不共享。'
                    : undo
                        ? '恢复拉取前的本机记录，不修改云端。'
                        : '云端孕期记录和图片将替换本机共享记录，不会自动合并。请先备份。再次编辑或上传前可以撤销。'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(merge
                          ? '合并'
                          : undo
                              ? '恢复'
                              : '确认拉取'))
                ],
              ));
      if (ok != true || !mounted) return;
    }
    setState(() => _syncing = true);
    String? message;
    try {
      if (!undo) await _saveSettings(notify: false);
      if (!mounted) return;
      final app = ref.read(bumpAppProvider.notifier);
      message = await (undo
          ? app.undoPull()
          : pull
              ? app.pullFromCloud(merge: merge)
              : app.pushToCloud());
      message ??= merge
          ? '已在本机合并，核对后请上传'
          : undo
              ? '已恢复本机记录'
              : pull
                  ? '已拉取家庭记录'
                  : '已上传家庭记录';
    } catch (_) {
      message = '无法保存，请检查本机可用空间';
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(bumpAppProvider).config;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('设置与同步'),
        actions: [
          TextButton(
              onPressed: _syncing ? null : () => _saveSettings(),
              child: const Text('保存')),
        ],
      ),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: AbsorbPointer(
              absorbing: _syncing,
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                                leading: const Icon(Icons.menu_book_outlined),
                                title: const Text('陪伴手册'),
                                subtitle: const Text('回顾、家庭、育儿与就诊'),
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) => const Hub()))),
                            const BackupPanel(),
                            const SizedBox(height: 16),
                            const PrivacyPanel(),
                            const SizedBox(height: 18),
                            const SectionHeader(title: '身份与外观'),
                            const SizedBox(height: 8),
                            GlassCard(
                              child: Column(
                                children: [
                                  SoftSegmentedSwitch<String>(
                                    items: const [
                                      ('mom', '准妈妈视角'),
                                      ('dad', '准爸爸视角')
                                    ],
                                    selected: config.role,
                                    onChanged: (role) {
                                      ref
                                          .read(bumpAppProvider.notifier)
                                          .updateConfig(
                                            config.copyWith(
                                              role: role,
                                              nickname: const ['准爸爸', '准妈妈'].contains(config.nickname)
                                                  ? (role == 'mom' ? '准妈妈' : '准爸爸')
                                                  : config.nickname,
                                            ),
                                          );
                                    },
                                  ),
                                  const Divider(height: 22),
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('夜间深色模式',
                                                style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            SizedBox(height: 2),
                                            Text('夜里数胎动、记宫缩更护眼',
                                                style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors
                                                        .textSecondary)),
                                          ],
                                        ),
                                      ),
                                      CupertinoSwitch(
                                        value: config.darkMode,
                                        activeTrackColor:
                                            AppColors.primaryCoral,
                                        onChanged: (v) => ref
                                            .read(bumpAppProvider.notifier)
                                            .updateConfig(
                                                config.copyWith(darkMode: v)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            const SectionHeader(title: 'AI 助手 · OpenAI 兼容'),
                            const SizedBox(height: 8),
                            GlassCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _PresetPill(
                                        label: 'OpenAI',
                                        onTap: () => _applyAiPreset(
                                            'https://api.openai.com/v1',
                                            'gpt-4o-mini'),
                                      ),
                                      _PresetPill(
                                        label: 'Gemini',
                                        onTap: () => _applyAiPreset(
                                          'https://generativelanguage.googleapis.com/v1beta/openai',
                                          'gemini-2.5-flash',
                                        ),
                                      ),
                                      _PresetPill(
                                        label: 'DeepSeek',
                                        onTap: () => _applyAiPreset(
                                            'https://api.deepseek.com/v1',
                                            'deepseek-chat'),
                                      ),
                                      _PresetPill(
                                        label: '通义千问',
                                        onTap: () => _applyAiPreset(
                                          'https://dashscope.aliyuncs.com/compatible-mode/v1',
                                          'qwen-vl-plus',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _aiBaseUrlCtrl,
                                    decoration: const InputDecoration(
                                        labelText: 'API Base URL',
                                        isDense: true),
                                  ),
                                  const SizedBox(height: 9),
                                  TextField(
                                    controller: _aiModelCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Model 模型名',
                                      helperText: '拍照解读产检单请选择支持视觉识图的模型',
                                      helperMaxLines: 2,
                                      helperStyle: TextStyle(fontSize: 11),
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  TextField(
                                    controller: _aiApiKeyCtrl,
                                    obscureText: true,
                                    decoration: const InputDecoration(
                                        labelText: 'API Key', isDense: true),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            const SectionHeader(title: '家庭同步 · Supabase'),
                            const SizedBox(height: 8),
                            GlassCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '双方请先升级到 5.0。新上传的共享记录及图片使用家庭码派生密钥加密，旧版无法读取。已上传的旧图片不会自动删除。第一台设备先上传，再将同步码私下分享给伴侣。第二台设备填入相同配置后拉取。最多绑定两台设备。用药数据仅保存在本机及加密备份。',
                                    style: TextStyle(fontSize: 13, height: 1.6),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _inviteCtrl,
                                    obscureText: !_showCode,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    decoration: InputDecoration(
                                        labelText: '家庭同步码',
                                        suffixIcon: IconButton(
                                            tooltip:
                                                _showCode ? '隐藏同步码' : '显示同步码',
                                            icon: Icon(_showCode
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined),
                                            onPressed: () => setState(
                                                () => _showCode = !_showCode))),
                                  ),
                                  TextButton.icon(
                                      icon: const Icon(Icons.copy, size: 16),
                                      label: const Text('复制同步码'),
                                      onPressed: () async {
                                        await Clipboard.setData(ClipboardData(
                                            text: _inviteCtrl.text.trim()));
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(const SnackBar(
                                                  content:
                                                      Text('已复制，请仅分享给伴侣')));
                                        }
                                      }),
                                  const SizedBox(height: 9),
                                  TextField(
                                    controller: _supabaseUrlCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Supabase Project URL',
                                      hintText: 'https://xxxx.supabase.co',
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  TextField(
                                    controller: _supabaseKeyCtrl,
                                    obscureText: true,
                                    decoration: const InputDecoration(
                                        labelText: 'Supabase Anon Key',
                                        isDense: true),
                                  ),
                                  const SizedBox(height: 14),
                                  if (_syncing) const LinearProgressIndicator(),
                                  SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                          onPressed: _syncing
                                              ? null
                                              : () => _transfer(),
                                          icon: const Icon(
                                              CupertinoIcons.cloud_upload),
                                          label: const Text('上传同步'))),
                                  const SizedBox(height: 8),
                                  if (ref
                                      .read(bumpAppProvider.notifier)
                                      .canMerge)
                                    OutlinedButton.icon(
                                        onPressed: () =>
                                            _transfer(pull: true, merge: true),
                                        icon: const Icon(Icons.merge),
                                        label: const Text('合并拉取')),
                                  SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                          onPressed: _syncing
                                              ? null
                                              : () => _transfer(pull: true),
                                          icon: const Icon(
                                              CupertinoIcons.cloud_download),
                                          label: const Text('拉取数据'))),
                                  if (ref
                                      .read(bumpAppProvider.notifier)
                                      .canUndo)
                                    TextButton(
                                        onPressed: () => _transfer(undo: true),
                                        child: const Text('撤销上次拉取')),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            const SectionHeader(title: '纯文字副本'),
                            const SizedBox(height: 8),
                            GlassCard(
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final jsonStr = ref
                                        .read(bumpAppProvider.notifier)
                                        .exportAllAsJson();
                                    await Clipboard.setData(
                                        ClipboardData(text: jsonStr));
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('记录已复制，请妥善保管并及时清空剪贴板')),
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                      CupertinoIcons.doc_on_clipboard,
                                      size: 16),
                                  label: const Text('复制记录（不含图片和密钥）',
                                      style: TextStyle(fontSize: 13.5)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )))),
        ),
      ),
    );
  }
}

class _PresetPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PresetPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: AppColors.primarySoft.withAlpha(190),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryCoral,
          ),
        ),
      ),
    );
  }
}
