import 'media_service.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// The device vault persists the encryption key. Each write uses a fresh nonce.
abstract interface class RecordStore {
  bool get importing;
  Future<String?> read({bool previous = false});
  Future<void> save(String raw);
}

class JournalStore implements RecordStore {
  static const legacy = 'xiaoman_bump_app_state_v1';
  static const _alias = 'xiaoman.local.v2';
  static const _vault = FlutterSecureStorage();
  final _cipher = AesGcm.with256bits();
  final DatabaseFactory factory;
  final String path;
  final SecretKey? testKey;
  Database? _db;
  SecretKey? _key;

  JournalStore(
      {DatabaseFactory? driver, this.path = 'xiaoman.db', this.testKey})
      : factory = driver ?? databaseFactory;

  static Future<void> _sections(Database db) async {
    await db.execute(
        'CREATE TABLE sections (id TEXT PRIMARY KEY, body BLOB NOT NULL)');
    await db.execute(
        'CREATE TABLE snapshot_parts (seq INTEGER NOT NULL,id TEXT NOT NULL,PRIMARY KEY(seq,id))');
  }

  final _mac = Hmac.sha256();
  Future<String> _id(String text) async => base64Encode(
      (await _mac.calculateMac(utf8.encode(text), secretKey: _key!)).bytes);
  Future<String> _expand(DatabaseExecutor db, Uint8List body) async {
    final text = await _unseal(body);
    final header = jsonDecode(text);
    if (header is! Map || header['schema'] != 'parts-v2') return text;
    final result = <String, dynamic>{};
    for (final e in (header['parts'] as Map).entries) {
      final row =
          await db.query('sections', where: 'id=?', whereArgs: [e.value]);
      final encoded = await _unseal(row.single['body'] as Uint8List);
      if (await _id(encoded) != e.value) {
        throw const FormatException('档案分段校验失败');
      }
      result[e.key] = jsonDecode(encoded);
    }
    return jsonEncode(result);
  }

  Future<Database> _open() async {
    final db = _db ??= await factory.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 2,
            onUpgrade: (db, old, next) => _sections(db),
            onCreate: (db, _) async {
              await db.execute(
                  'CREATE TABLE journal (seq INTEGER PRIMARY KEY, body BLOB NOT NULL)');
              await _sections(db);
            }));
    if (_key != null) return db;
    if (testKey != null) {
      _key = testKey;
      return db;
    }
    var encoded = await _vault.read(key: _alias);
    if (encoded == null) {
      if ((await db.query('journal', limit: 1)).isNotEmpty) {
        throw StateError('Unlock required');
      }
      final fresh =
          base64Encode(await (await _cipher.newSecretKey()).extractBytes());
      await _vault.write(key: _alias, value: fresh);
      encoded = await _vault.read(key: _alias);
      if (encoded != fresh) throw StateError('Vault unavailable');
    }
    _key = SecretKey(base64Decode(encoded!));
    MediaService.deviceKey = await Hkdf(hmac: Hmac.sha256(), outputLength: 32)
        .deriveKey(secretKey: _key!, info: utf8.encode('xiaoman-media-v1'));
    return db;
  }

  Future<String> _unseal(Uint8List bytes) async {
    final box =
        SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16);
    return utf8.decode(await _cipher.decrypt(box, secretKey: _key!));
  }

  @override
  bool importing = false;
  @override
  Future<String?> read({bool previous = false}) async {
    final db = await _open();
    final rows = await db.query('journal',
        orderBy: 'seq DESC', limit: 1, offset: previous ? 1 : 0);
    if (rows.isNotEmpty) return _expand(db, rows.single['body'] as Uint8List);
    if (previous) throw StateError('No previous snapshot');
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(legacy);
    importing = raw != null;
    return raw;
  }

  @override
  Future<void> save(String raw) async {
    final db = await _open();
    final groups = jsonDecode(raw) as Map<String, dynamic>;
    final manifest = <String, String>{};
    final chunks = <String, String>{};
    for (final group in groups.entries) {
      final text = jsonEncode(group.value);
      final id = await _id(text);
      manifest[group.key] = id;
      chunks[id] = text;
    }
    final body = (await _cipher.encrypt(
            utf8.encode(jsonEncode({'schema': 'parts-v2', 'parts': manifest})),
            secretKey: _key!))
        .concatenation();
    await db.transaction((tx) async {
      final id = await tx.insert('journal', {'body': body});
      final known = (await tx.query('sections', columns: ['id']))
          .map((r) => r['id'])
          .toSet();
      final batch = tx.batch();
      for (final part in chunks.entries) {
        if (!known.contains(part.key)) {
          final sealed =
              (await _cipher.encrypt(utf8.encode(part.value), secretKey: _key!))
                  .concatenation();
          batch.insert('sections', {'id': part.key, 'body': sealed});
        }
        batch.insert('snapshot_parts', {'seq': id, 'id': part.key});
      }
      await batch.commit(noResult: true);
      if (importing) {
        final check =
            await tx.query('journal', where: 'seq = ?', whereArgs: [id]);
        if (await _expand(tx, check.single['body'] as Uint8List) != raw) {
          throw StateError('Migration failed');
        }
      }
      await tx.delete('snapshot_parts', where: 'seq < ?', whereArgs: [id - 2]);
      await tx.execute(
          'DELETE FROM sections WHERE id NOT IN (SELECT id FROM snapshot_parts)');
      await tx.delete('journal', where: 'seq < ?', whereArgs: [id - 2]);
    });
    if (importing) {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.remove(legacy)) {
        throw StateError('Legacy cleanup failed');
      }
      importing = false;
    }
  }

  Future<void> close() async => _db?.close();
}
