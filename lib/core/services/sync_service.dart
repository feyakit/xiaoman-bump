import 'family_cipher.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import 'media_service.dart';

class SyncFailure implements Exception {
  const SyncFailure(this.message);
  final String message;
}

class FamilySyncService {
  const FamilySyncService();
  static const _vault = FlutterSecureStorage();
  static String _digest(String text) =>
      sha256.convert(utf8.encode(text)).toString();
  static String project(PregnancyConfig c) => (c.supabaseUrl.trim().isEmpty
          ? const String.fromEnvironment('SUPABASE_URL')
          : c.supabaseUrl.trim())
      .replaceFirst(RegExp(r'/+$'), '');
  static String scope(PregnancyConfig c) =>
      _digest('${project(c)}|${c.inviteCode}');

  // A client per operation: never reuse another project's auth or URL.
  Future<T> _withFamily<T>(
      PregnancyConfig c, Future<T> Function(SupabaseClient, String) run) async {
    final url = project(c);
    final key = c.supabaseAnonKey.trim().isEmpty
        ? const String.fromEnvironment('SUPABASE_ANON_KEY')
        : c.supabaseAnonKey.trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        key.isEmpty) {
      throw const SyncFailure('请填写 HTTPS 项目地址及 Supabase 公钥');
    }
    if (!PregnancyConfig.validCode(c.inviteCode)) {
      throw const SyncFailure('请使用应用生成的完整家庭同步码');
    }
    final client = SupabaseClient(url, key,
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final storageKey = 'bump_${_digest(url)}';
    try {
      final session = await _vault.read(key: storageKey);
      if (session == null) {
        await client.auth.signInAnonymously();
      } else {
        final saved = Session.fromJson(jsonDecode(session));
        if (saved == null || saved.refreshToken == null) {
          throw const SyncFailure('设备授权失效，请重新绑定');
        }
        if (saved.isExpired) {
          await client.auth.setSession(saved.refreshToken!);
        } else {
          await client.auth.recoverSession(session);
        }
      }
      final current = client.auth.currentSession;
      if (current == null) throw const SyncFailure('设备认证失败，请检查匿名登录设置');
      await _vault.write(key: storageKey, value: jsonEncode(current.toJson()));
      final family = await client
          .rpc('join_bump', params: {'code': _digest(c.inviteCode)}) as String;
      return await run(client, family);
    } on AuthException {
      throw const SyncFailure('设备登录失败，请检查匿名登录设置和设备授权');
    } on PostgrestException catch (e) {
      throw SyncFailure(switch (e.message) {
        'conflict' => '伴侣已更新云端，上传已停止。请先备份本机记录，再选择合并拉取并核对。',
        'full' => '家庭已有两台设备，请先在 Supabase 解除旧设备绑定',
        _ => '同步失败，请检查数据库是否已升级至新版',
      });
    } finally {
      await client.dispose();
    }
  }

  Future<int> push(
          PregnancyConfig c, Map<String, dynamic> payload, int revision) =>
      _withFamily(c, (client, family) async {
        final cipher = await FamilyCipher.create(c.inviteCode, family);
        final translated =
            await MediaService.upload(client, family, payload, cipher: cipher);
        final data = {
          'v5': base64Encode(await cipher.seal(
              utf8.encode(jsonEncode(translated)), 'records/${revision + 1}'))
        };
        return await client.rpc('save_bump',
            params: {'f': family, 'expected': revision, 'data': data}) as int;
      });
  Future<(int, Map<String, dynamic>)> pull(PregnancyConfig c) =>
      _withFamily(c, (client, family) async {
        final row = await client
            .from('bump_snapshots')
            .select('revision,payload')
            .eq('family_id', family)
            .maybeSingle();
        if (row == null) throw const SyncFailure('未找到记录，请核对同步码并让伴侣先上传');
        final raw = row['payload'] as Map<String, dynamic>;
        final cipher = raw.containsKey('v5')
            ? await FamilyCipher.create(c.inviteCode, family)
            : null;
        final body = cipher == null
            ? raw
            : jsonDecode(utf8.decode(await cipher.open(
                    base64Decode(raw['v5']), 'records/${row["revision"]}')))
                as Map<String, dynamic>;
        final data =
            await MediaService.download(client, family, body, cipher: cipher);
        return (row['revision'] as int, data);
      });
}
