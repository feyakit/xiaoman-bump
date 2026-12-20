import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/core/widgets/bay.dart';

void main() {
  for (final night in [false, true]) {
    final name = night ? 'night' : 'day';
    testWidgets('Bay $name', (tester) async {
      final key = ValueKey(name);
      await tester.pumpWidget(Center(
          child: RepaintBoundary(
              key: key,
              child: SizedBox(
                  width: 354,
                  height: 205,
                  child: CustomPaint(
                      painter: BayPainter(night, 18, .5, hour: 12))))));
      await expectLater(
          find.byKey(key), matchesGoldenFile('goldens/$name.png'));
    });
  }
}
