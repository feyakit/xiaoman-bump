import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xiaoman_bump/core/models/models.dart';
import 'package:xiaoman_bump/core/services/app_state.dart';
import 'package:xiaoman_bump/core/theme/app_theme.dart';
import 'package:xiaoman_bump/features/archive/labs.dart';
import 'package:xiaoman_bump/features/kick_counter/kick_counter_screen.dart';
import 'package:xiaoman_bump/features/contraction_timer/contraction_timer_screen.dart';
import 'package:xiaoman_bump/features/health_metrics/health_metrics_screen.dart';
import 'package:xiaoman_bump/features/checklist/checklist_and_diary_screen.dart';
import 'package:xiaoman_bump/features/food_guide/food_guide_screen.dart';
import 'memory_store.dart';
import 'sync_test.dart' show FakeCloud;

class Device extends MemoryStore {
  String? raw;
  @override
  Future<String?> read({bool previous = false}) async => raw;
  @override
  Future<void> save(String value) async { raw = value; }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final sample = Lab('id','测试项目','U','method','0.50','',DateTime(2026,1,1));
  test('shared diary moves across devices but personal labs stay on their device', () async {
    final cloud = FakeCloud();
    final a = BumpAppNotifier(store: Device(),sync: cloud);
    final b = BumpAppNotifier(store: Device(),sync: cloud);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await Future.wait([a.ready,b.ready]);
    await b.updateConfig(a.state.config.copyWith(role:'dad'));
    await a.personal({labKey:[sample.toJson()]});
    await a.addDiaryEntry(content:'家庭日记');
    expect(await a.pushToCloud(),isNull);
    expect(jsonEncode(cloud.data),isNot(contains(labKey)));
    expect(await b.pullFromCloud(),isNull);
    expect(b.state.diaryEntries.single.content,'家庭日记');
    expect(b.state.config.role,'dad');
    expect(Lab.read(b.state.personal),isEmpty);
    await b.addDiaryEntry(content:'回复');
    expect(await b.pushToCloud(),isNull);
    expect(await a.pullFromCloud(),isNull);
    expect(a.state.diaryEntries,hasLength(2));
    expect(Lab.read(a.state.personal).single.value,'0.50');
  });
  test('legacy reports survive save, restart and backup restore', () async {
    final device = Device()..raw=jsonEncode({
      'config': PregnancyConfig.initial().toJson(),
      'checkups':[{'id':'legacy','weekNumber':12,'title':'旧报告','aiAnalysis':'历史内容',
        'reportImagePaths':['old.jpg'],'isCompleted':true}],
    });
    final a = BumpAppNotifier(store:device);
    await a.ready;
    await a.personal({labKey:[sample.toJson()]});
    a.dispose();
    final b = BumpAppNotifier(store:device);
    addTearDown(b.dispose);
    await b.ready;
    expect(b.state.checkups.single.matchesReport,isFalse);
    expect(b.state.checkups.single.isCompleted,isTrue);
    expect(b.exportAllAsJson(),isNot(contains(labKey)));
    final backup = jsonDecode(jsonEncode(b.backupData())) as Map<String,dynamic>;
    await b.personal({labKey:[]});
    expect(await b.restore(backup,b.state),isNull);
    expect(Lab.read(b.state.personal).single.toJson(),sample.toJson());
    expect(b.state.checkups.single.aiAnalysis,'历史内容');
    expect(b.state.checkups.single.reportImagePaths,['old.jpg']);
  });
  for (final page in const <Widget>[
    KickCounterScreen(), ContractionTimerScreen(), HealthMetricsScreen(),
    ChecklistAndDiaryScreen(initialTab:1), FoodGuideScreen(), LabsScreen(),
  ]) {
    testWidgets('compact dark layout with enlarged text: ${page.runtimeType}', (tester) async {
      tester.view.physicalSize = const Size(320,640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ProviderScope(overrides:[storeProvider.overrideWithValue(Device())],
        child:MaterialApp(theme:AppTheme.dark(),home:MediaQuery(
          data:const MediaQueryData(size:Size(320,640),disableAnimations:true,
            textScaler:TextScaler.linear(1.3)),child:page))));
      await tester.pump(const Duration(seconds:1));
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
