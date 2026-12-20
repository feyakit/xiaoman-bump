import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// The service receives only a digest of the invitation, never the invitation itself.
class FamilyCipher {
  final SecretKey key;
  final String family;
  FamilyCipher._(this.key, this.family);
  static final cipher = AesGcm.with256bits();
  static Future<FamilyCipher> create(String code, String family) async {
    final secret = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(utf8.encode(code)),
        nonce: utf8.encode(family),
        info: utf8.encode('xiaoman-family-v5'));
    return FamilyCipher._(secret, family);
  }

  Future<Uint8List> seal(List<int> bytes, String purpose) async => (await cipher
          .encrypt(bytes, secretKey: key, aad: utf8.encode('$family/$purpose')))
      .concatenation();
  Future<Uint8List> open(Uint8List bytes, String purpose) async =>
      Uint8List.fromList(await cipher.decrypt(
          SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16),
          secretKey: key,
          aad: utf8.encode('$family/$purpose')));
}
