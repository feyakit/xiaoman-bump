import 'dart:convert';
import 'dart:io';
import 'package:xiaoman_bump/features/archive/labs.dart';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/core/services/media_service.dart';
import 'package:image/image.dart' as img;
import 'package:xiaoman_bump/core/models/models.dart';
import 'package:xiaoman_bump/core/services/ai_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory sandbox;
  late HttpServer server;
  late String url;

  final overrides = HttpOverrides.current;
  setUpAll(() => HttpOverrides.global = null);
  tearDownAll(() => HttpOverrides.global = overrides);
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('media-test');
    messenger.setMockMethodCallHandler(
        channel, (_) async => '${sandbox.path}/documents');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    url = 'http://127.0.0.1:${server.port}';
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await server.close(force: true);
    await sandbox.delete(recursive: true);
  });

  test('chat sends only the latest eight prior turns, then one question',
      () async {
    late List messages;
    server.listen((request) async {
      messages =
          jsonDecode(await utf8.decoder.bind(request).join())['messages'];
      request.response.headers.contentType = ContentType.json;
      request.response.write('{"choices":[{"message":{"content":"ok"}}]}');
      await request.response.close();
    });
    await AiService().askPregnancyAssistant(
        config: PregnancyConfig.initial()
            .copyWith(aiBaseUrl: url, aiApiKey: 'example'),
        history: [
          for (int i = 0; i < 12; i++)
            ChatMessage(
                id: '$i',
                isUser: i.isEven,
                text: '$i',
                timestamp: DateTime.now())
        ],
        question: 'new');
    expect(messages.skip(1).map((e) => e['content']),
        [for (int i = 4; i < 12; i++) '$i', 'new']);
    expect(AiService.allowed('http://example.org/chat'), isFalse);
    expect(AiService.allowed('https://example.org/v1'), isTrue);
  });
  test('picked image survives removal of the picker cache', () async {
    final bytes = img.encodePng(img.Image(width: 10, height: 12));
    final cache = await File('${sandbox.path}/picked.png').writeAsBytes(bytes);
    final saved = await MediaService.persist(cache.path);
    await cache.delete();
    expect(saved, startsWith('${sandbox.path}/documents/'));
    expect(await File(saved).readAsBytes(), bytes);
  });

  const family = 'abcd1234-1234-4567-abcd-1234567890ab';
  Map<String, dynamic> snapshot(String path) => {
        'checkups': [
          {
            'reportImagePaths': [path]
          }
        ],
        'diaryEntries': [
          {
            'imagePaths': [path]
          }
        ],
        'extra': {
          'notes': ['untouched']
        },
      };
  test('private immutable storage round trip across both collections',
      () async {
    final bytes = img.encodePng(img.Image(width: 10, height: 12));
    final photo = await File('${sandbox.path}/photo.png').writeAsBytes(bytes);
    final client = SupabaseClient(url, 'test');
    addTearDown(client.dispose);
    final key = '$family/${sha256.convert(bytes)}';
    final requests = <String>[];
    List<int>? stored;
    server.listen((request) async {
      expect(request.uri.path, '/storage/v1/object/family-media/$key');
      requests.add(request.method);
      final response = request.response;
      if (request.method == 'HEAD') {
        response.statusCode = stored == null ? 404 : 200;
      } else if (request.method == 'POST') {
        expect(request.headers.value('x-upsert'), isNot('true'));
        final boundary = request.headers.contentType!.parameters['boundary']!;
        final body = await latin1.decoder.bind(request).join();
        final part = body
            .split('--$boundary')
            .firstWhere((p) => p.contains('filename='));
        stored = latin1.encode(
            part.substring(part.indexOf('\r\n\r\n') + 4, part.length - 2));
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode({'Key': key}));
      } else {
        response.add(stored!);
      }
      await response.close();
    });
    final local = snapshot(photo.path);
    final cloud = await MediaService.upload(client, family, local);
    expect(stored, bytes);
    expect(local, snapshot(photo.path));
    expect(cloud, snapshot(key));
    cloud['extra']['notes'][0] = 'new';
    expect(local['extra']['notes'][0], 'untouched');
    await MediaService.upload(client, family, local);
    expect(requests.where((r) => r == 'POST'), hasLength(1));
    await photo.delete();
    final restored = await MediaService.download(client, family, cloud);
    final path = restored['checkups'][0]['reportImagePaths'][0] as String;
    expect(path, startsWith('${sandbox.path}/documents/'));
    expect(restored['diaryEntries'][0]['imagePaths'], [path]);
    expect(cloud['diaryEntries'][0]['imagePaths'], [key]);
    expect(await File(path).readAsBytes(), bytes);
    await MediaService.download(client, family, cloud);
    expect(requests.where((r) => r == 'GET'), hasLength(1));
  });

  test('rejects invalid families and untrusted keys before network access',
      () async {
    final client = SupabaseClient(url, 'test');
    addTearDown(client.dispose);
    var requests = 0;
    server.listen((request) async {
      requests++;
      await request.response.close();
    });
    final hash = sha256.convert([1]).toString();
    for (final value in [
      '/$hash',
      'other/$hash',
      '$family/../$hash',
      '$family/file'
    ]) {
      await expectLater(MediaService.download(client, family, snapshot(value)),
          throwsFormatException);
    }
    await expectLater(
        MediaService.upload(client, '../', {}), throwsFormatException);
    await expectLater(
        MediaService.download(client, '../', {}), throwsFormatException);
    expect(requests, 0);
  });

  test('rejects hash mismatch and non-image bytes before writing', () async {
    final client = SupabaseClient(url, 'test');
    addTearDown(client.dispose);
    final bytes = img.encodePng(img.Image(width: 4, height: 8));
    final invalid = [1, 2, 3];
    final hash = sha256.convert(invalid);
    server.listen((request) async {
      request.response
          .add(request.uri.path.endsWith('$hash') ? invalid : bytes);
      await request.response.close();
    });
    for (final digest in [
      sha256.convert([4]),
      hash
    ]) {
      await expectLater(
          MediaService.download(client, family, snapshot('$family/$digest')),
          throwsFormatException);
    }
    expect(sandbox.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test('invalid JPEG is rejected before making any request', () async {
    final file = await File('${sandbox.path}/invalid.jpg').writeAsBytes([255,216,255,0,0]);
    var requests = 0;
    server.listen((request) async {
      requests++;
      await request.response.close();
    });
    final result = await AiService().analyzeCheckupReport(
      config: PregnancyConfig.initial().copyWith(aiBaseUrl: url, aiApiKey: 'test'),
      checkupTitle: 'test',
      imagePath: file.path,
    );
    expect(requests,0);
    expect(AiService.isReportResponse(result),isFalse);
  });

  test('report response creates review drafts without guessing missing units', () async {
    final file = await File('${sandbox.path}/sample.png').writeAsBytes(
      img.encodePng(img.Image(width: 32, height: 32)));
    String prompt = '';
    server.listen((request) async {
      final body = jsonDecode(await utf8.decoder.bind(request).join());
      prompt = body['messages'][0]['content'][0]['text'];
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'choices':[{'message':{
        'content':'指标|HCG|>12.30|mIU/mL\n指标|孕酮|7|\n指标|头臀长|8|mm'
      }}]}));
      await request.response.close();
    });
    final answer = await AiService().analyzeCheckupReport(
      config: PregnancyConfig.initial().copyWith(aiBaseUrl:url,aiApiKey:'test'),
      checkupTitle:'样例报告',imagePath:file.path);
    expect(prompt,contains('指标|项目|结果|单位'));
    final rows = labDrafts(answer,DateTime(2026));
    expect(rows.map((r) => r.name),['HCG','头臀长']);
    expect(rows.first.value,'>12.30');
    expect(rows.last.unit,'mm');
  });
  test('AI sends a bounded JPEG without overwriting the report', () async {
    final original = img.encodePng(img.Image(width: 2400, height: 600));
    final file =
        await File('${sandbox.path}/report.png').writeAsBytes(original);
    late String data;
    server.listen((request) async {
      final body = jsonDecode(await utf8.decoder.bind(request).join());
      data = body['messages'][0]['content'][1]['image_url']['url'];
      request.response.headers.contentType = ContentType.json;
      request.response.write('{"choices":[{"message":{"content":"ok"}}]}');
      await request.response.close();
    });
    final result = await AiService().analyzeCheckupReport(
      config:
          PregnancyConfig.initial().copyWith(aiBaseUrl: url, aiApiKey: 'test'),
      checkupTitle: 'test',
      imagePath: file.path,
    );
    expect(result, startsWith('ok'));
    expect(AiService.isReportResponse(result),isTrue);
    expect(data, startsWith('data:image/jpeg;base64,'));
    final decoded = img.decodeJpg(base64Decode(data.split(',').last))!;
    expect([decoded.width, decoded.height], [1600, 400]);
    expect(await file.readAsBytes(), original);
  });
}
