import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'media_service.dart';

/// XMB1: salt followed by length-prefixed AES-GCM boxes. The first box
/// authenticates the manifest, including the ordered media digests.
class BackupService {
  static Map<String, dynamic> legacy(String text,
      {Map<String, String> photos = const {}, Set<String>? missing}) {
    if (text.length > 4000000) throw const FormatException();
    final doc = jsonDecode(text) as Map<String, dynamic>;
    final c = doc['config'] as Map<String, dynamic>;
    DateTime.parse(doc['exportedAt']);
    DateTime.parse(c['lmpDate']);
    DateTime.parse(c['dueDate']);
    final data = <String, dynamic>{
      'config': c,
      for (final key in [
        'lmpDate',
        'dueDate',
        'cycleLengthDays',
        'babyNickname',
        'preHeightCm',
        'preWeightKg'
      ])
        if (c.containsKey(key)) key: c[key],
      for (final key in [
        'kickSessions',
        'contractionLogs',
        'healthMetrics',
        'checkups',
        'checklist',
        'diaryEntries'
      ])
        key: doc[key] as List,
    };
    for (final paths in _images(data)) {
      final found = <String>[];
      for (final path in paths) {
        final hash = path.toString().split('/').last;
        if (photos.containsKey(hash)) {
          found.add(photos[hash]!);
        } else {
          missing?.add(hash);
        }
      }
      paths
        ..clear()
        ..addAll(found);
    }
    return data;
  }

  static const limit = 96 * 1024 * 1024;
  static const _header = [88, 77, 66, 49];
  static final _aes = AesGcm.with256bits();
  static Future<SecretKey> _key(String password, List<int> salt) async {
    final bytes = await Isolate.run(() async {
      final key = await Pbkdf2(
              macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256)
          .deriveKeyFromPassword(password: password, nonce: salt);
      return key.extractBytes();
    });
    return SecretKey(bytes);
  }

  static Iterable<List> _images(Map data) sync* {
    for (final m in data['medicine']?['plans'] ?? []) {
      if (m['photos'] != null) yield m['photos'] as List;
    }
    for (final e in data['personal']?['trash'] ?? []) {
      if (e['label'] == '日记') yield e['data']['imagePaths'] as List;
    }
    for (final (table, column) in [
      ('checkups', 'reportImagePaths'),
      ('diaryEntries', 'imagePaths')
    ]) {
      for (final record in data[table] as List) {
        yield record[column] as List;
      }
    }
  }

  /// Yield one independently authenticated volume at a time. The manifest
  /// refers only to indices, so no source device paths need to be trusted.
  static Stream<(int, int, Uint8List)> volumes(
      Map<String, dynamic> source, String password,
      {int target = 32 * 1024 * 1024}) async* {
    final snapshot = jsonDecode(jsonEncode(source)) as Map<String, dynamic>;
    final indexes = <String, int>{};
    final parts = <List<String>>[[]];
    var used = 0;
    for (final paths in _images(snapshot)) {
      for (int i = 0; i < paths.length; i++) {
        final path = paths[i] as String;
        if (!indexes.containsKey(path)) {
          final file = File(path);
          if (!await file.exists()) {
            throw const FormatException('部分图片缺失，请先补齐图片');
          }
          final size = await file.length();
          if (size > 25 * 1024 * 1024 + 28) {
            throw const FormatException('单张图片超过 25 MB');
          }
          if (used > 0 && used + size > target) {
            parts.add([]);
            used = 0;
          }
          indexes[path] = indexes.length;
          parts.last.add(path);
          used += size;
        }
        paths[i] = indexes[path];
      }
    }
    if (parts.length == 1) {
      yield (1, 1, await create(source, password));
      return;
    }
    final random = Random.secure();
    final group = base64Encode(List.generate(24, (_) => random.nextInt(256)));
    for (final (i, paths) in parts.indexed) {
      final bytes = await create({
        'checkups': [],
        'diaryEntries': [
          {'imagePaths': paths}
        ],
        'volume': i,
        'total': parts.length,
        'group': group,
        if (i == 0) 'manifest': snapshot
      }, password);
      yield (i + 1, parts.length, bytes);
    }
  }

  static Future<Map<String, dynamic>> restoreVolumes(
      List<File> files, String password) async {
    final parts = <int, List>{};
    String? group;
    Map<String, dynamic>? data;
    for (final f in files) {
      if (await f.length() > limit) throw const FormatException('分卷超过上限');
      final part = await read(await f.readAsBytes(), password);
      if (files.length == 1 && !part.containsKey('volume')) return part;
      group ??= part['group'];
      if (group == null ||
          group != part['group'] ||
          files.length != part['total'] ||
          parts.containsKey(part['volume'])) {
        throw const FormatException('请选择同一次备份的全部分卷');
      }
      final i = part['volume'] as int;
      if (i == 0) data = part['manifest'];
      parts[i] = part['diaryEntries'][0]['imagePaths'];
    }
    if (data == null) throw const FormatException('缺少首卷');
    final paths = [for (int i = 0; i < files.length; i++) ...parts[i]!];
    for (final row in _images(data)) {
      for (int i = 0; i < row.length; i++) {
        row[i] = paths[row[i] as int];
      }
    }
    return data;
  }

  static Future<Uint8List> create(
      Map<String, dynamic> source, String password) async {
    if (password.length < 10) throw const FormatException('密码至少 10 位');
    final data = jsonDecode(jsonEncode(source)) as Map<String, dynamic>;
    final files = <String, File>{};
    var size = 0;
    for (final images in _images(data)) {
      for (var i = 0; i < images.length; i++) {
        final file = File(images[i] as String);
        if (!await file.exists()) throw const FormatException('部分图片缺失，请先补齐图片');
        if (await file.length() > 25 * 1024 * 1024 + 28) {
          throw const FormatException('单张图片超过 25 MB');
        }
        final hash =
            sha256.convert(await MediaService.read(file.path)).toString();
        if (!files.containsKey(hash)) size += await file.length();
        if (size > limit) throw const FormatException('备份超过 96 MB 上限');
        files[hash] = file;
        images[i] = hash;
      }
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final key = await _key(password, salt);
    final out = BytesBuilder(copy: false)
      ..add(_header)
      ..add(salt);
    Future<void> append(List<int> bytes) async {
      if (out.length + bytes.length + 32 > limit) {
        throw const FormatException('备份超过 96 MB 上限');
      }
      final box = (await _aes.encrypt(bytes, secretKey: key)).concatenation();
      out.add((ByteData(4)..setUint32(0, box.length)).buffer.asUint8List());
      out.add(box);
    }

    await append(
        utf8.encode(jsonEncode({'data': data, 'files': files.keys.toList()})));
    for (final e in files.entries) {
      final bytes = await MediaService.read(e.value.path);
      if (sha256.convert(bytes).toString() != e.key) {
        throw const FormatException('图片已更改，请重试');
      }
      await MediaService.validateImage(bytes);
      await append(bytes);
    }
    return out.takeBytes();
  }

  static Future<Map<String, dynamic>> read(
      Uint8List bytes, String password) async {
    if (bytes.length > limit ||
        bytes.length < 52 ||
        !_header.asMap().entries.every((e) => bytes[e.key] == e.value)) {
      throw const FormatException('请选择有效的小满备份文件（最大 96 MB）');
    }
    final key = await _key(password, bytes.sublist(4, 20));
    int offset = 20;
    Future<Uint8List> next() async {
      final n = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0);
      offset += 4;
      final box = SecretBox.fromConcatenation(
          Uint8List.sublistView(bytes, offset, offset + n),
          nonceLength: 12,
          macLength: 16);
      offset += n;
      return Uint8List.fromList(await _aes.decrypt(box, secretKey: key));
    }

    final doc = jsonDecode(utf8.decode(await next()));
    final data = doc['data'] as Map<String, dynamic>;
    final paths = <String, String>{};
    for (final hash in doc['files'] as List) {
      final file = await next();
      if (sha256.convert(file).toString() != hash) {
        throw const FormatException('图片校验失败');
      }
      paths[hash as String] = await MediaService.importImage(file);
    }
    if (offset != bytes.length) throw const FormatException('备份长度异常');
    for (final images in _images(data)) {
      for (int i = 0; i < images.length; i++) {
        images[i] = paths[images[i]] ?? (throw const FormatException('缺少图片'));
      }
    }
    return data;
  }
}
