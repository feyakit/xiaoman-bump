import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/core/widgets/bay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render launch artwork', () async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(1024 / 183)
      ..translate(-171, 0);
    BayPainter(false, 18, 0, hour: 17).paint(canvas, const Size(354, 205));
    final image = await recorder.endRecording().toImage(1024, 1024);
    final png = await image.toByteData(format: ImageByteFormat.png);
    await File('assets/icon/tide.png').writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}
