import 'package:xiaoman_bump/features/companion/extract.dart';
import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:xiaoman_bump/features/medicine/medicine.dart';
import 'package:xiaoman_bump/features/companion/hub.dart';
import 'package:xiaoman_bump/core/services/app_state.dart';
import 'package:xiaoman_bump/core/services/journal_store.dart';
import 'package:xiaoman_bump/core/services/media_service.dart';
import 'package:xiaoman_bump/core/services/backup_service.dart';
import 'package:xiaoman_bump/core/services/family_cipher.dart';
import 'memory_store.dart';
import 'layout_test.dart' show openApp;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('metric suggestions reject unsupported types and unmentioned numbers',
      () {
    final rows = metricDrafts(
        '[{"kind":"weight","value":61.5},{"kind":"blood_pressure","value":116,"second":71},{"kind":"dose","value":1},{"kind":"weight","value":75}]',
        '体重 61.5 kg 血压116/71 mmHg',
        DateTime(2026));
    expect(rows, hasLength(2));
    expect(rows.last.valueSecondary, 71);
  });
  final start = DateTime(2026, 1, 31);
  test('two-on one-off spans February, partial stock reversal is exact', () {
    final med = Medicine(
        id: 'm',
        name: 'sample',
        dose: 'example',
        times: const [480],
        start: start,
        stock: 5,
        perDose: 2,
        unit: '片',
        cycleOn: 2,
        cycleOff: 1);
    var b = PillBox.fromJson(PillBox(plans: [med]).toJson());
    expect(med.runsOut(b, start), DateTime(2026, 2, 1));
    expect(b.on(DateTime(2026, 2, 2)), isEmpty);
    for (final day in [start, DateTime(2026, 2, 1), DateTime(2026, 2, 3)]) {
      b = b.record(b.on(day).single, DoseState.taken, day);
    }
    expect(b.plans.single.stock, 0);
    b = PillBox.fromJson(b.toJson());
    final d = b.on(DateTime(2026, 2, 3)).single;
    b = b.record(d, null, d.planned);
    expect(b.plans.single.stock, 1);
    expect(b.record(d, null, start).plans.single.stock, 1);
  });
  test('encrypted family data roundtrip with revision binding', () async {
    final a = await FamilyCipher.create('sample', 'family');
    final b = await FamilyCipher.create('sample', 'family');
    final sealed = await a.seal([1, 2, 3], 'records/1');
    expect(await b.open(sealed, 'records/1'), [1, 2, 3]);
    await expectLater(b.open(sealed, 'records/2'),
        throwsA(isA<SecretBoxAuthenticationError>()));
  });
  test('private records survive local recycle without sharing', () async {
    SharedPreferences.setMockInitialValues({});
    final app = BumpAppNotifier(store: MemoryStore());
    await app.ready;
    addTearDown(app.dispose);
    await app.personal({
      'baby': [
        {'text': 'private'}
      ]
    });
    await app.addDiaryEntry(content: 'hello');
    await app.deleteDiaryEntry(app.state.diaryEntries.first.id);
    expect(jsonEncode(app.toSyncPayload()), isNot(contains('private')));
    expect(app.exportAllAsJson(), isNot(contains('hello')));
    await app.recover(0);
    expect(app.state.diaryEntries.first.content, 'hello');
  });
  test('v1 SQLite snapshots survive upgrade and reuse v2 sections', () async {
    sqfliteFfiInit();
    final temp = await Directory.systemTemp.createTemp('upgrade5');
    addTearDown(() => temp.delete(recursive: true));
    final path = '${temp.path}/db';
    final aes = AesGcm.with256bits(), key = await aes.newSecretKey();
    final db = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) => db.execute(
                'CREATE TABLE journal (seq INTEGER PRIMARY KEY, body BLOB NOT NULL)')));
    const raw = '{"a":[1],"b":true}';
    await db.insert('journal', {
      'body':
          (await aes.encrypt(utf8.encode(raw), secretKey: key)).concatenation()
    });
    await db.close();
    final store =
        JournalStore(driver: databaseFactoryFfi, path: path, testKey: key);
    addTearDown(store.close);
    expect(await store.read(), raw);
    await store.save(raw);
    expect(await store.read(previous: true), raw);
    await store.save(raw);
    expect(await store.read(), raw);
    expect(
        await (await databaseFactoryFfi.openDatabase(path)).query('sections'),
        hasLength(2));
  });
  test('two-volume backups restore encrypted photos in any order', () async {
    final temp = await Directory.systemTemp.createTemp('volumes5');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => temp.path);
    addTearDown(() async {
      MediaService.deviceKey = null;
      messenger.setMockMethodCallHandler(channel, null);
      await temp.delete(recursive: true);
    });
    MediaService.deviceKey = await AesGcm.with256bits().newSecretKey();
    final pic = img.encodePng(img.Image(width: 20, height: 30));
    final a = await MediaService.importImage(pic);
    final b = await MediaService.importImage(
        img.encodePng(img.Image(width: 15, height: 10)));
    expect(await File(a).readAsBytes(), isNot(equals(pic)));
    final files = <File>[];
    const pass = 'test-archive-1234';
    await for (final (index, _, bytes) in BackupService.volumes({
      'diaryEntries': [
        {
          'imagePaths': [a]
        }
      ],
      'medicine': {
        'plans': [
          {
            'photos': [b]
          }
        ]
      },
      'checkups': []
    }, pass, target: 1)) {
      files.add(await File('${temp.path}/$index').writeAsBytes(bytes));
    }
    expect(files, hasLength(2));
    final doc =
        await BackupService.restoreVolumes(files.reversed.toList(), pass);
    expect(
        await MediaService.read(doc['diaryEntries'][0]['imagePaths'][0]), pic);
    expect(doc['medicine']['plans'][0]['photos'][0], b);
    await expectLater(BackupService.restoreVolumes([files.first], pass),
        throwsFormatException);
  }, timeout: const Timeout(Duration(minutes: 2)));
  testWidgets('small screen hub routes and layout choices', (tester) async {
    await openApp(tester);
    await tester.tap(find.byTooltip('首页布局'));
    await tester.pumpAndSettle();
    expect(find.text('恢复默认布局'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('本周回顾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本周回顾'));
    await tester.pumpAndSettle();
    expect(find.byType(Hub), findsOneWidget);
    for (final tab in ['家庭', '育儿', '就诊']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
