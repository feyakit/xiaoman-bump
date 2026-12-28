import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'layout_test.dart' show openApp;

void main() {
  testWidgets('small screen opens agenda, date switching and archive', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('日程'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('下周'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('今天'));
    await tester.pumpAndSettle();
    expect(find.text('用药日程与药箱'), findsOneWidget);
    await tester.tap(find.text('档案'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '样例');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加报告'));
    await tester.pumpAndSettle();
    expect(find.text('选择报告所属的产检'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
