import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../../core/services/media_service.dart';

Future<Uint8List> enhance(Uint8List raw, int turns, bool clean) =>
    Isolate.run(() {
      final source = img.decodeImage(raw, frame: 0);
      if (source == null) throw const FormatException('图片格式不支持');
      var picture = img.bakeOrientation(source);
      if (turns != 0) picture = img.copyRotate(picture, angle: 90 * turns);
      if (clean) {
        final bounds = img.findTrim(picture, mode: img.TrimMode.topLeftColor);
        if (bounds[2] > picture.width * .55 &&
            bounds[3] > picture.height * .55) {
          picture = img.copyCrop(picture,
              x: bounds[0], y: bounds[1], width: bounds[2], height: bounds[3]);
        }
        picture = img.adjustColor(picture, contrast: 1.14);
      }
      picture.exif = img.ExifData();
      return img.encodeJpg(picture, quality: 94);
    });

class ReportView extends StatefulWidget {
  final String path;
  const ReportView(this.path, {super.key});
  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  late final raw = MediaService.read(widget.path);
  late Future<Uint8List> preview = raw;
  bool clean = false, busy = false;
  int turns = 0;
  void update() =>
      setState(() => preview = raw.then((v) => enhance(v, turns, clean)));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('报告预览')),
      body: SafeArea(
          child: Column(children: [
        Expanded(
            child: FutureBuilder<Uint8List>(
                future: preview,
                builder: (context, s) {
                  if (s.hasError) return const Center(child: Text('无法打开图片'));
                  if (s.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return InteractiveViewer(
                      key: ValueKey(s.data),
                      maxScale: 8,
                      child: Center(
                          child: Image.memory(s.data!, fit: BoxFit.contain)));
                })),
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              IconButton(
                  tooltip: '旋转',
                  onPressed: busy
                      ? null
                      : () {
                          turns = (turns + 1) % 4;
                          update();
                        },
                  icon: const Icon(Icons.rotate_right)),
              FilterChip(
                  label: const Text('裁边增强'),
                  selected: clean,
                  onSelected: busy
                      ? null
                      : (v) {
                          clean = v;
                          update();
                        }),
              FilledButton(
                  onPressed: busy || (!clean && turns == 0)
                      ? null
                      : () async {
                          setState(() => busy = true);
                          try {
                            final path =
                                await MediaService.importImage(await preview);
                            if (context.mounted) Navigator.pop(context, path);
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('无法保存副本')));
                            }
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                  child: const Text('保存副本'))
            ]),
        const Padding(
            padding: EdgeInsets.all(14), child: Text('请核对裁边和文字，原图仍会保留。'))
      ])));
}
