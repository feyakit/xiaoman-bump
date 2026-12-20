import 'package:crypto/crypto.dart';
import '../../core/services/media_service.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/app_state.dart';
import '../../core/services/backup_service.dart';
import '../../core/widgets/bump_card.dart';

class BackupPanel extends ConsumerStatefulWidget {
  const BackupPanel({super.key});
  @override
  ConsumerState<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends ConsumerState<BackupPanel> {
  bool busy = false;
  Future<String?> _password(bool reading) async {
    final form = GlobalKey<FormState>();
    String password = '';
    return showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(reading ? '解锁备份' : '设置备份密码'),
                content: Form(
                    key: form,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(reading ? '验证文件后还需确认才会替换本机记录。' : '请妥善保管密码，遗失后无法找回。'),
                      const SizedBox(height: 14),
                      TextFormField(
                          autofocus: true,
                          obscureText: true,
                          decoration:
                              const InputDecoration(labelText: '密码（至少 10 位）'),
                          onChanged: (v) => password = v,
                          validator: (v) =>
                              (v ?? '').trim().length < 10 ? '至少 10 位' : null),
                      if (!reading) ...[
                        const SizedBox(height: 10),
                        TextFormField(
                            obscureText: true,
                            decoration:
                                const InputDecoration(labelText: '重复密码'),
                            validator: (v) => v != password ? '两次密码不一致' : null)
                      ]
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          Navigator.pop(ctx, password);
                        }
                      },
                      child: const Text('继续'))
                ]));
  }

  Future<void> _transfer(bool reading) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final current = ref.read(bumpAppProvider);
      final app = ref.read(bumpAppProvider.notifier);
      final files = <File>[];
      if (reading) {
        final picked = await FilePicker.platform.pickFiles(allowMultiple: true);
        if (picked == null || !mounted) return;
        for (final f in picked.files) {
          if (f.path == null) throw const FormatException('文件不可用');
          files.add(File(f.path!));
        }
        if (files.isEmpty) return;
      }
      final pass = await _password(reading);
      if (pass == null || !mounted) return;
      if (!reading) {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await for (final (i, total, bytes)
            in BackupService.volumes(app.backupData(), pass)) {
          if (!mounted) return;
          final result = await FilePicker.platform.saveFile(
              fileName: 'xiaoman-$stamp-$i-of-$total.xmb', bytes: bytes);
          if (result == null) {
            _notice('导出未完成，请重新备份');
            return;
          }
        }
        await app.personal(
            {'backupDate': DateTime.now().toIso8601String().substring(0, 10)});
        _notice('加密备份已导出');
      } else {
        final data = await BackupService.restoreVolumes(files, pass);
        if (!mounted) return;
        final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('替换本机档案？'),
                    content: Text(
                        '备份含 ${(data['checkups'] as List).length} 项产检、${(data['diaryEntries'] as List).length} 篇日记。现有记录及用药计划将被替换，保留本机 AI 和同步设置。此操作不会修改云端。请先导出现有档案。'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('确认恢复'))
                    ]));
        if (ok != true || !mounted) return;
        final message = await app.restore(data, current);
        _notice(message ?? '档案已恢复。请核对家庭同步设置。');
      }
    } on FormatException catch (e) {
      _notice(e.message);
    } catch (_) {
      _notice(reading ? '无法恢复，请核对密码和文件完整性' : '导出失败，请检查图片文件和剩余空间');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> importOld() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final current = ref.read(bumpAppProvider);
      final app = ref.read(bumpAppProvider.notifier);
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
      final missing = <String>{};
      var data = BackupService.legacy(text, missing: missing);
      final photos = <String, String>{};
      if (missing.isNotEmpty && mounted) {
        final pick = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text('旧版引用了 ${missing.length} 张图片'),
                    content: const Text(
                        '可以多选原始图片，通过内容校验自动关联。旧应用私有目录和经过压缩的副本无法自动恢复，请保留原应用。'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('只导入文字')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('选择原图'))
                    ]));
        if (pick == null) return;
        if (pick) {
          final selection =
              await FilePicker.platform.pickFiles(allowMultiple: true);
          if (selection == null) return;
          for (final entry in selection.files) {
            if (entry.path == null || entry.size > 25 * 1024 * 1024) continue;
            final bytes = await File(entry.path!).readAsBytes();
            final hash = sha256.convert(bytes).toString();
            if (missing.contains(hash)) {
              photos[hash] = await MediaService.importImage(bytes);
            }
          }
          missing.clear();
          data = BackupService.legacy(text, photos: photos, missing: missing);
        }
      }

      data['medicine'] = current.medicine.toJson();
      if (!mounted) return;
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('导入旧版孕期记录？'),
                  content: Text(
                      '含 ${data["checkups"].length} 项产检、${data["healthMetrics"].length} 条体征、${data["diaryEntries"].length} 篇日记。将替换当前孕期档案，保留用药计划和记录。匹配 ${photos.length} 张原图，仍缺 ${missing.length} 张，请保留旧应用。请先备份。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('确认导入'))
                  ]));
      if (ok != true || !mounted) return;
      final message = await app.restore(data, current);
      _notice(message ?? '已导入，请核对记录并清空剪贴板');
    } catch (_) {
      _notice('请先在旧版设置中复制完整的 JSON 记录，再重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => GlassCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('加密备份',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 6),
        const Text(
            '包含用药计划与历史、孕期记录、日记照片、报告和紧急联系人。密钥和家庭码留在本机。图片较多时自动分卷，请逐个保存，恢复时同时选中全部分卷。',
            style: TextStyle(height: 1.5, fontSize: 13)),
        const SizedBox(height: 14),
        if (busy)
          const LinearProgressIndicator()
        else
          Row(children: [
            Expanded(
                child: FilledButton(
                    onPressed: () => _transfer(false),
                    child: const Text('导出文件'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton(
                    onPressed: () => _transfer(true),
                    child: const Text('恢复文件')))
          ]),
        TextButton(
            onPressed: busy ? null : importOld,
            child: const Text('导入 3.x 记录并匹配原图'))
      ]));
}
