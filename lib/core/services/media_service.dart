import 'family_cipher.dart';
import 'package:cryptography/cryptography.dart' as crypt;
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MediaService {
  static crypt.SecretKey? deviceKey;
  static final _cipher = crypt.AesGcm.with256bits();
  static Future<File> resolve(String path) async {
    final direct = File(path);
    if (await direct.exists()) return direct;
    final marker = '/family-media/';
    final idx = path.lastIndexOf(marker);
    if (idx != -1) {
      final name = path.substring(idx + marker.length);
      if (name.isNotEmpty && !name.contains('/')) {
        final dir = await getApplicationDocumentsDirectory();
        final candidate = File('${dir.path}/family-media/$name');
        if (await candidate.exists()) return candidate;
      }
    }
    return direct;
  }

  static Future<Uint8List> read(String path) async {
    final file = await resolve(path);
    final bytes = await file.readAsBytes();
    if (!file.path.endsWith('.xmi')) return bytes;
    final box = crypt.SecretBox.fromConcatenation(bytes,
        nonceLength: 12, macLength: 16);
    return Uint8List.fromList(
        await _cipher.decrypt(box, secretKey: deviceKey!));
  }

  static Widget thumbnail(String path,
          {required double width, required double height, BoxFit? fit}) =>
      FutureBuilder<Uint8List>(
          future: read(path),
          builder: (_, snap) => snap.hasData
              ? Image.memory(snap.data!,
                  width: width,
                  height: height,
                  cacheWidth: (width * 3).round(),
                  fit: fit)
              : SizedBox(
                  width: width,
                  height: height,
                  child: Icon(snap.hasError
                      ? Icons.broken_image_outlined
                      : Icons.photo_outlined)));
  static const _bucket = 'family-media';
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  static final _digest = RegExp(r'^[0-9a-f]{64}$');

  static Future<void> validateImage(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > 25 * 1024 * 1024) {
      throw const FormatException('Invalid image size');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width * descriptor.height > 64000000) {
        throw const FormatException('Image dimensions exceed limit');
      }
      codec =
          await descriptor.instantiateCodec(targetWidth: 1, targetHeight: 1);
      (await codec.getNextFrame()).image.dispose();
    } catch (_) {
      throw const FormatException('Invalid image');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  static Future<Map<String, dynamic>> upload(
      SupabaseClient client, String family, Map<String, dynamic> payload,
      {FamilyCipher? cipher}) async {
    final bucket = client.storage.from(_bucket);
    final uploaded = <String>{};
    return _translate(family, payload, (path) async {
      final raw = await read(path);
      final bytes = cipher == null ? raw : await cipher.seal(raw, 'image');
      final key = '$family/${sha256.convert(bytes)}';
      if (uploaded.add(key) && !await bucket.exists(key)) {
        await bucket.uploadBinary(key, bytes,
            fileOptions: const FileOptions(upsert: false));
      }
      return key;
    });
  }

  static Future<Map<String, dynamic>> download(
      SupabaseClient client, String family, Map<String, dynamic> payload,
      {FamilyCipher? cipher}) async {
    final bucket = client.storage.from(_bucket);
    return _translate(family, payload, (key) async {
      final hash = key.split('/').last;
      if (key != '$family/$hash' || !_digest.hasMatch(hash)) {
        throw const FormatException('Invalid family media key');
      }
      final file = await _localFile(hash);
      if (cipher == null &&
          await file.exists() &&
          sha256.convert(await read(file.path)).toString() == hash) {
        return file.path;
      }
      final bytes = await bucket.download(key);
      if (sha256.convert(bytes).toString() != hash) {
        throw const FormatException('Image checksum mismatch');
      }
      if (cipher != null) return importImage(await cipher.open(bytes, 'image'));
      await validateImage(bytes);
      return _save(file, bytes);
    });
  }

  static Future<Map<String, dynamic>> _translate(
      String family,
      Map<String, dynamic> payload,
      Future<String> Function(String) convert) async {
    if (!_uuid.hasMatch(family)) {
      throw const FormatException('Invalid family ID');
    }
    final copy = jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;
    final paths = <String, String>{};
    const fields = {
      'checkups': 'reportImagePaths',
      'diaryEntries': 'imagePaths'
    };
    for (final field in fields.entries) {
      for (final row in copy[field.key] as List? ?? []) {
        final images = row[field.value] as List? ?? [];
        for (var i = 0; i < images.length; i++) {
          final original = images[i] as String;
          images[i] = paths[original] ??= await convert(original);
        }
      }
    }
    return copy;
  }

  static Future<String> importImage(Uint8List bytes) async {
    await validateImage(bytes);
    return _save(await _localFile(sha256.convert(bytes).toString()), bytes);
  }

  static Future<String> persist(String path) async {
    final bytes = await File(path).readAsBytes();
    if (deviceKey != null) await validateImage(bytes);
    return _save(await _localFile(sha256.convert(bytes).toString()), bytes);
  }

  static Future<File> _localFile(String hash) async {
    final dir = await getApplicationDocumentsDirectory();
    return File(
        '${dir.path}/family-media/$hash${deviceKey == null ? '' : '.xmi'}');
  }

  static Future<String> _save(File file, Uint8List bytes) async {
    if (deviceKey != null) {
      bytes =
          (await _cipher.encrypt(bytes, secretKey: deviceKey!)).concatenation();
    }
    await file.parent.create(recursive: true);
    final temp = await file.parent.createTemp('write-');
    try {
      final staged =
          await File('${temp.path}/image').writeAsBytes(bytes, flush: true);
      await staged.rename(file.path);
      return file.path;
    } finally {
      await temp.delete(recursive: true);
    }
  }
}
