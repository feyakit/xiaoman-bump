import '../companion/extract.dart';
import '../archive/labs.dart';
import 'report_view.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import '../companion/visit.dart';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../core/constants/pregnancy_data.dart';
import '../../core/models/models.dart';
import '../../core/services/ai_service.dart';
import '../../core/services/app_state.dart';
import '../../core/services/media_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class CheckupDetailScreen extends ConsumerStatefulWidget {
  final String checkupId;
  final bool showReports;
  const CheckupDetailScreen({super.key, required this.checkupId, this.showReports = false});

  @override
  ConsumerState<CheckupDetailScreen> createState() =>
      _CheckupDetailScreenState();
}

class _CheckupDetailScreenState extends ConsumerState<CheckupDetailScreen> {
  final _reportSection = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.showReports) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _reportSection.currentContext;
        if (mounted && target != null) Scrollable.ensureVisible(target);
      });
    }
  }

  final _picker = ImagePicker();
  final _aiService = AiService();
  final _noteCtrl = TextEditingController();
  final _bpdCtrl = TextEditingController();
  final _hcCtrl = TextEditingController();
  final _acCtrl = TextEditingController();
  final _flCtrl = TextEditingController();
  bool _analyzing = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _bpdCtrl.dispose();
    _hcCtrl.dispose();
    _acCtrl.dispose();
    _flCtrl.dispose();
    super.dispose();
  }

  /// Hadlock 医学公式估算胎儿体重 (g)，输入单位为 mm
  double? _computeHadlockEfw() {
    final bpd = double.tryParse(_bpdCtrl.text.trim());
    final hc = double.tryParse(_hcCtrl.text.trim());
    final ac = double.tryParse(_acCtrl.text.trim());
    final fl = double.tryParse(_flCtrl.text.trim());
    if (bpd == null || ac == null || fl == null) return null;
    if (bpd <= 0 || ac <= 0 || fl <= 0) return null;

    final bpdCm = bpd / 10.0;
    final acCm = ac / 10.0;
    final flCm = fl / 10.0;

    final double log10Efw;
    if (hc != null && hc > 0) {
      final hcCm = hc / 10.0;
      log10Efw = 1.3596 +
          0.0064 * hcCm +
          0.0424 * acCm +
          0.174 * flCm +
          0.00061 * bpdCm * acCm -
          0.00386 * acCm * flCm;
    } else {
      log10Efw = 1.335 -
          0.0034 * acCm * flCm +
          0.0316 * bpdCm +
          0.0457 * acCm +
          0.1623 * flCm;
    }
    final grams = math.pow(10, log10Efw).toDouble();
    if (grams.isNaN || grams.isInfinite || grams < 50 || grams > 7000) {
      return null;
    }
    return grams;
  }

  String? _prepGuideForWeek(int week) {
    for (final tpl in PregnancyData.defaultCheckupTemplates) {
      if (tpl['week'] == week) return tpl['prep'] as String?;
    }
    return null;
  }

  Future<void> _pickReport(CheckupItem item, ImageSource source) async {
    final String path;
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 80);
      if (file == null) return;
      path = await MediaService.persist(file.path);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('无法保存报告图片，请重试')),
        );
      }
      return;
    }
    if (!mounted) return;
    final latest = ref.read(bumpAppProvider).checkups.where((v) => v.id == item.id).firstOrNull;
    if (latest == null) return;
    final updated = latest.copyWith(
      reportImagePaths: [...latest.reportImagePaths, path],
    );
    await ref.read(bumpAppProvider.notifier).updateCheckup(updated);
  }

  Future<void> _importDocument(CheckupItem item) async {
    try {
      final chosen = await FilePicker.platform
          .pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
      final path = chosen?.files.single.path;
      if (path == null || !mounted) return;
      const channel = MethodChannel('com.xiaomanbump.xiaoman_bump/updater');
      final pages = await channel
          .invokeMethod<int>('pdfPage', {'path': path, 'index': -1});
      if (pages == null || pages == 0 || pages > 24) {
        throw const FormatException();
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                  title: Text('将 $pages 页转为报告图片？'),
                  content: const Text('图片参与家庭同步，原 PDF 请另行保留。'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('导入'))
                  ]));
      if (ok != true) return;
      final paths = <String>[];
      for (int i = 0; i < pages; i++) {
        final bytes = await channel
            .invokeMethod<Uint8List>('pdfPage', {'path': path, 'index': i});
        if (!mounted) return;
        paths.add(await MediaService.importImage(bytes!));
      }
      if (!mounted) return;
      final latest =
          ref.read(bumpAppProvider).checkups.firstWhere((v) => v.id == item.id);
      await ref.read(bumpAppProvider.notifier).updateCheckup(latest
          .copyWith(reportImagePaths: [...latest.reportImagePaths, ...paths]));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('请使用未加密且不超过 24 页的 PDF')));
      }
    }
  }

  Future<void> _deleteReportImage(CheckupItem item, int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这张报告图片？'),
        content: const Text('仅从本次产检档案中移除，不会影响其他记录。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final latest =
        ref.read(bumpAppProvider).checkups.firstWhere((v) => v.id == item.id);
    if (index < 0 || index >= latest.reportImagePaths.length) return;
    final next = List<String>.of(latest.reportImagePaths)..removeAt(index);
    await ref
        .read(bumpAppProvider.notifier)
        .updateCheckup(latest.copyWith(reportImagePaths: next));
  }

  Future<void> _runAiAnalysis(CheckupItem item) async {
    if (item.reportImagePaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先拍照或上传一张产检报告图片')),
      );
      return;
    }
    final config = ref.read(bumpAppProvider).config;
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('发送最后一张报告？'),
                scrollable: true,
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  MediaService.thumbnail(item.reportImagePaths.last, width: 220, height: 150, fit: BoxFit.contain),
                  const SizedBox(height: 12),
                  Text(
                    '将向 ${Uri.tryParse(config.aiBaseUrl)?.host ?? ''} 发送压缩后的最后一张图片、孕周和项目名称。请先遮挡姓名、证件号码及条码。解读会存入产检记录，家庭同步后家人可见。单独保存的个人指标不参与同步。AI 解读可能出错，请以医生意见为准。'),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('同意并发送'))
                ]));
    if (!mounted || ok != true) return;
    setState(() => _analyzing = true);
    final result = await _aiService.analyzeCheckupReport(
      config: config,
      checkupTitle: item.title,
      imagePath: item.reportImagePaths.last,
    );
    if (!mounted) return;
    if (!AiService.isReportResponse(result)) {
      setState(() => _analyzing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
      return;
    }
    final latest = ref
        .read(bumpAppProvider)
        .checkups
        .where((e) => e.id == item.id)
        .firstOrNull;
    if (latest != null &&
        latest.reportImagePaths.lastOrNull == item.reportImagePaths.last) {
      await ref
          .read(bumpAppProvider.notifier)
          .updateCheckup(latest.copyWith(aiAnalysis: result, analysisSource: item.reportImagePaths.last));
    }
    if (mounted) setState(() => _analyzing = false);
  }

  Future<void> _saveUltrasoundToNote(CheckupItem item, double efw) async {
    final summary =
        'B超记录：BPD ${_bpdCtrl.text.trim()}mm / HC ${_hcCtrl.text.trim().isEmpty ? "--" : _hcCtrl.text.trim()}mm / AC ${_acCtrl.text.trim()}mm / FL ${_flCtrl.text.trim()}mm → 估重约 ${efw.round()}g (${(efw / 500).toStringAsFixed(2)}斤)';
    final combined = _noteCtrl.text.trim().isEmpty
        ? summary
        : '${_noteCtrl.text.trim()}\n$summary';
    _noteCtrl.text = combined;
    await ref
        .read(bumpAppProvider.notifier)
        .updateCheckup(item.copyWith(note: combined));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('B 超估重结果已存入本次产检档案')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkups = ref.watch(bumpAppProvider).checkups;
    final item = checkups.where((c) => c.id == widget.checkupId).firstOrNull;
    if (item == null) {
      return Scaffold(appBar: AppBar(title: const Text('产检档案')),
        body: const Center(child: Text('没有找到这条产检记录，请返回档案重新选择。')));
    }
    if (_noteCtrl.text.isEmpty && (item.note ?? '').isNotEmpty) {
      _noteCtrl.text = item.note!;
    }
    final prep = _prepGuideForWeek(item.weekNumber);
    final efw = _computeHadlockEfw();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text('孕 ${item.weekNumber} 周产检档案'), actions: [
        IconButton(
            tooltip: '安排预约',
            icon: const Icon(Icons.event_available),
            onPressed: () => appointment(context, ref, item))
      ]),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                          ),
                          CupertinoSwitch(
                            value: item.isCompleted,
                            activeTrackColor: AppColors.sageGreen,
                            onChanged: (v) => ref
                                .read(bumpAppProvider.notifier)
                                .updateCheckup(item.copyWith(isCompleted: v)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.isCompleted ? '已完成本次产检' : '待完成（右侧开关可标记完成）',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                          onPressed: () => appointment(context, ref, item),
                          icon: const Icon(Icons.calendar_month),
                          label: Text(
                              '预约与费用 · ${item.scheduledDate == null ? "未安排" : item.scheduledDate.toString().substring(0, 16)}')),
                      Text(item.description,
                          style: const TextStyle(fontSize: 13, height: 1.5)),
                      if (prep != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.wheatSoft.withAlpha(200),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              const Icon(CupertinoIcons.info_circle,
                                  size: 15, color: AppColors.wheatGold),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  '产检前准备：$prep',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: item.scheduledDate ?? DateTime.now(),
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 300)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 300)),
                          );
                          if (picked != null) {
                            await ref
                                .read(bumpAppProvider.notifier)
                                .updateCheckup(
                                    item.copyWith(scheduledDate: picked));
                          }
                        },
                        child: StatusPill(
                          text:
                              '产检日期：${item.scheduledDate != null ? DateFormat('yyyy.MM.dd').format(item.scheduledDate!) : '点击设置'}',
                          textColor: AppColors.primaryCoral,
                          bgColor: AppColors.primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: 'B 超指标与胎儿估重（Hadlock 公式）'),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '输入 B 超单数值（单位 mm），自动按医学 Hadlock 公式估算胎儿体重：',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _bpdCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                  labelText: 'BPD 双顶径(mm)', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: TextField(
                              controller: _hcCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                  labelText: 'HC 头围(可选)', isDense: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _acCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                  labelText: 'AC 腹围(mm)', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: TextField(
                              controller: _flCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                  labelText: 'FL 股骨长(mm)', isDense: true),
                            ),
                          ),
                        ],
                      ),
                      if (efw != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.sageSoft.withAlpha(210),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '胎儿估重约 ${efw.round()} g（${(efw / 500).toStringAsFixed(2)} 斤）',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.sageGreen,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      '误差范围约 ±10%，仅供孕期参考，请以产科医生评估为准',
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _saveUltrasoundToNote(item, efw),
                                child: const Text('存入档案'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                KeyedSubtree(key: _reportSection, child: const SectionHeader(title: '报告存档与 AI 解读')),
                if (item.matchesReport)
                  for (final draft in labDrafts(item.aiAnalysis ?? '', DateTime.now()))
                    OutlinedButton(
                      onPressed: () => reviewLab(context, ref, draft, item.reportImagePaths.last),
                      child: Text('核对 ${draft.name}  ${draft.value} ${draft.unit}')),
                if (item.matchesReport && item.aiAnalysis?.isNotEmpty == true)
                  TextButton(
                      onPressed: () => extract(context, ref, item.aiAnalysis!),
                      child: const Text('提取体征并核对原报告')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _pickReport(item, ImageSource.camera),
                              icon: const Icon(CupertinoIcons.camera, size: 16),
                              label: const Text('拍照上传',
                                  style: TextStyle(fontSize: 13)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _pickReport(item, ImageSource.gallery),
                              icon: const Icon(CupertinoIcons.photo, size: 16),
                              label: const Text('相册选择',
                                  style: TextStyle(fontSize: 13)),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                          onPressed: () => _importDocument(item),
                          icon: const Icon(Icons.picture_as_pdf),
                          label: const Text('导入 PDF 报告')),
                      if (item.reportImagePaths.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 100,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: item.reportImagePaths.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, idx) {
                              final path = item.reportImagePaths[idx];
                              return Stack(
                                children: [
                                  GestureDetector(
                                    onTap: () async {
                                      final result =
                                          await Navigator.push<String>(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      ReportView(path)));
                                      if (!mounted || result == null) return;
                                      final latest = ref
                                          .read(bumpAppProvider)
                                          .checkups
                                          .firstWhere((v) => v.id == item.id);
                                      await ref
                                          .read(bumpAppProvider.notifier)
                                          .updateCheckup(latest.copyWith(
                                              reportImagePaths: [
                                                ...latest.reportImagePaths,
                                                result
                                              ]));
                                    },
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: MediaService.thumbnail(path,
                                          width: 100,
                                          height: 100,
                                          fit: BoxFit.cover),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () =>
                                          _deleteReportImage(item, idx),
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: Colors.black.withAlpha(165),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          CupertinoIcons.xmark,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              _analyzing ? null : () => _runAiAnalysis(item),
                          icon: _analyzing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(CupertinoIcons.sparkles, size: 16),
                          label:
                              Text(_analyzing ? 'AI 正在解读报告...' : 'AI 一键解读最新报告'),
                        ),
                      ),
                      if (item.aiAnalysis != null) ...[
                        if (!item.matchesReport)
                          const Text('历史解读，无法确认与最新图片对应。请核对原报告。'),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(160),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SelectableText(
                            item.aiAnalysis!,
                            style: const TextStyle(fontSize: 13, height: 1.6),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: '医生嘱咐与待问问题'),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    children: [
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: '记录医生叮嘱、B 超数值或下次进诊室想问医生的问题...',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            await ref
                                .read(bumpAppProvider.notifier)
                                .updateCheckup(
                                    item.copyWith(note: _noteCtrl.text.trim()));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('产检笔记已保存')),
                              );
                            }
                          },
                          child: const Text('保存笔记'),
                        ),
                      ),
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
