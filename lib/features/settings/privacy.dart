import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/app_state.dart';
import '../../core/widgets/bump_card.dart';
import '../medicine/reminders.dart';

Future<bool> verifyDevice() async {
  try {
    return await LocalAuthentication().authenticate(
        localizedReason: '验证身份以访问小满孕记',
        options: const AuthenticationOptions(stickyAuth: true));
  } catch (_) {
    return false;
  }
}

class PrivacyGate extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const PrivacyGate({super.key, required this.enabled, required this.child});
  @override
  State<PrivacyGate> createState() => _Gate();
}

class _Gate extends State<PrivacyGate> {
  late final AppLifecycleListener life;
  late bool locked = widget.enabled;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onPause: () {
      if (widget.enabled && !busy && mounted) setState(() => locked = true);
    });
  }

  @override
  void dispose() {
    life.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PrivacyGate old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) locked = false;
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Offstage(
            offstage: locked,
            child: TickerMode(enabled: !locked, child: widget.child)),
        if (locked)
          Material(
              child: Center(
                  child: FilledButton.icon(
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('解锁孕期档案'),
                      onPressed: () async {
                        if (busy) return;
                        busy = true;
                        final ok = await verifyDevice();
                        busy = false;
                        if (ok && mounted) setState(() => locked = false);
                      })))
      ]);
}

class PrivacyPanel extends ConsumerWidget {
  const PrivacyPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bumpAppProvider);
    final app = ref.read(bumpAppProvider.notifier);
    final p = s.personal;
    return GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('数据安全与显示',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      Text('本机档案加密 · 最近导出 ${p['backupDate'] ?? "暂无"}'),
      SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('应用锁'),
          subtitle: const Text('返回应用时验证指纹、面容或设备密码'),
          value: p['lock'] == true,
          onChanged: (v) async {
            if (await verifyDevice()) {
              await app.personal({'lock': v});
            } else if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('未完成设备验证，设置未变更')));
            }
          }),
      for (final (key, name) in [
        ('large', '大字模式'),
        ('quiet', '减少动态效果'),
        ('backupHint', '超过 7 天未备份时在首页提醒')
      ])
        SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(name),
            value: p[key] == true,
            onChanged: (v) => app.personal({key: v})),
      DropdownButtonFormField<int>(
          initialValue: p['accent'] ?? 0,
          decoration: const InputDecoration(labelText: '主题强调色'),
          items: const [
            DropdownMenuItem(value: 0, child: Text('海湾绿')),
            DropdownMenuItem(value: 1, child: Text('鸢尾蓝')),
            DropdownMenuItem(value: 2, child: Text('陶土红'))
          ],
          onChanged: (v) => app.personal({'accent': v})),
      const SizedBox(height: 14),
      ValueListenableBuilder(
          valueListenable: Reminders.status, builder: (_, v, child) => Text(v)),
      Wrap(children: [
        if (Platform.isAndroid)
          TextButton(
              onPressed: () async {
                await const MethodChannel(
                        'com.xiaomanbump.xiaoman_bump/updater')
                    .invokeMethod('soundSettings');
              },
              child: const Text('声音与振动')),
        const TextButton(onPressed: Reminders.test, child: Text('测试通知')),
        TextButton(
            onPressed: () => Reminders.sync(s.medicine, request: true),
            child: const Text('重排用药提醒'))
      ]),
      const Text('请允许通知、后台运行及自启动。强制停止或更改时区后，请重新打开并核对提醒。',
          style: TextStyle(fontSize: 13))
    ]));
  }
}
