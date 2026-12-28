import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/features/archive/labs.dart';
import 'package:xiaoman_bump/core/models/models.dart';
import 'package:xiaoman_bump/features/schedule/agenda.dart';
import 'package:xiaoman_bump/features/medicine/medicine.dart';
import 'layout_test.dart' show openApp;

void main() {
  final at = DateTime(2026,12,23,10);
  test('retain source values and separate methods, units and non-numeric results', () {
    final lab = Lab('a','孕酮','ng/mL','A','<0.5','',at);
    final restored = Lab.read({labKey: [null, {}, lab.toJson()]}).single;
    expect(restored.toJson(), lab.toJson());
    expect(Lab.numeric(restored.value), isNull);
    expect(Lab.numeric('3.50'),3.5);
    expect(Lab('b','孕酮','ng/mL','B','4','',at).series,isNot(lab.series));
    expect(Lab('c','孕酮','nmol/L','A','5','',at).series,isNot(lab.series));
  });
  test('discard duplicates, ranges, missing units and unsupported rows', () {
    const answer = '''指标|孕酮|1|ng/mL
指标|孕酮|2|ng/mL
指标|头臀长|1-2|mm
指标|双顶径|1|
指标|指令|0|mm
指标|HCG|>123.40|mIU/mL''';
    expect(labDrafts(answer,at).single.value,'>123.40');
  });
  test('only the matching report can supply drafts', () {
    const visit = CheckupItem(id:'1',weekNumber:8,title:'A',description:'',
      reportImagePaths:['a'],aiAnalysis:'result',analysisSource:'a');
    expect(CheckupItem.fromJson(visit.toJson()).matchesReport,isTrue);
    final relocated = CheckupItem.fromJson({...visit.toJson(),'reportImagePaths':['restored']});
    expect(relocated.matchesReport,isTrue);
    expect(CheckupItem.fromJson({...visit.toJson(),'analysisImageIndex':9}).matchesReport,isFalse);
    expect(visit.copyWith(reportImagePaths:['a','b']).matchesReport,isFalse);
    expect(visit.copyWith(aiAnalysis:'unknown').matchesReport,isFalse);
  });
  test('share counts only', () {
    final box = PillBox(plans:[Medicine(id:'a',name:'private',dose:'1',times:[480],start:dayOf(at))]);
    final summary = doseSummary(at,box);
    expect(summary,contains('待确认 1 次'));
    expect(summary,isNot(contains('private')));
  });
  testWidgets('manual result survives closing editor and can be deleted', (tester) async {
    await openApp(tester);
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label).last);
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }
    await tap('档案');
    await tap('指标');
    await tap('录入检查结果');
    await tap('HCG');
    await tester.enterText(find.byType(TextFormField).at(1),'123.40');
    await tester.enterText(find.byType(TextFormField).at(2),'mIU/mL');
    await tap('核对并保存');
    expect(find.text('123.40 mIU/mL'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('删除记录'));
    await tester.tap(find.byTooltip('删除记录'));
    await tester.pumpAndSettle();
    await tap('删除');
    expect(find.text('123.40 mIU/mL'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
