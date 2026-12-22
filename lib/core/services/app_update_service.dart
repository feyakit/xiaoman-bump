import 'package:crypto/crypto.dart';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseNotes;
  final String apkDownloadUrl;
  final String apkFileName;
  final int apkSizeBytes;
  final String digest;
  final bool hasUpdate;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseNotes,
    required this.apkDownloadUrl,
    required this.apkFileName,
    required this.apkSizeBytes,
    this.digest = '',
    required this.hasUpdate,
  });

  String get formattedSize {
    if (apkSizeBytes <= 0) return '';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class AppUpdateService {
  static const String _repoOwner = 'feyakit';
  static const String _repoName = 'xiaoman-bump';
  static const String _fallbackVersion =
      String.fromEnvironment('APP_VERSION', defaultValue: '5.2.1');

  static const MethodChannel _channel =
      MethodChannel('com.xiaomanbump.xiaoman_bump/updater');

  static const preview = bool.fromEnvironment('TIDE_PREVIEW');
  static bool _autoCheckedThisSession = false;

  static Future<String> getCurrentVersion() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final data = await _channel.invokeMapMethod<String, dynamic>(
          'getAppVersion',
        );
        final name = data?['versionName']?.toString().trim();
        if (name != null && name.isNotEmpty) {
          return normalizeVersion(name);
        }
      } catch (_) {}
    }
    return normalizeVersion(_fallbackVersion);
  }

  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIndex = v.indexOf('+');
    if (plusIndex != -1) {
      v = v.substring(0, plusIndex);
    }
    final dashIndex = v.indexOf('-');
    if (dashIndex != -1) {
      v = v.substring(0, dashIndex);
    }
    return v;
  }

  /// Returns true when [remote] is strictly newer than [current].
  static bool isNewerVersion(String remote, String current) {
    final rParts = normalizeVersion(remote)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final cParts = normalizeVersion(current)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final maxLen =
        rParts.length > cParts.length ? rParts.length : cParts.length;
    for (var i = 0; i < maxLen; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }

  static bool get shouldRunAutoCheck {
    if (preview || kIsWeb || !Platform.isAndroid || _autoCheckedThisSession) {
      return false;
    }
    _autoCheckedThisSession = true;
    return true;
  }

  static Future<AppUpdateInfo> checkForUpdate({Dio? dioClient}) async {
    final current = await getCurrentVersion();
    final dio = dioClient ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'XiaoManBump-Android',
            },
          ),
        );

    final resp = await dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/$_repoOwner/$_repoName/releases/latest',
    );
    final json = resp.data ?? const <String, dynamic>{};
    final tagName = (json['tag_name'] ?? '').toString().trim();
    final latest = normalizeVersion(tagName);
    final notes = (json['body'] ?? '').toString().trim();
    final assets = (json['assets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final apkAsset = _pickBestApkAsset(assets);
    final downloadUrl =
        (apkAsset?['browser_download_url'] ?? '').toString().trim();
    final fileName =
        (apkAsset?['name'] ?? 'xiaoman-bump-$tagName.apk').toString().trim();
    final size = (apkAsset?['size'] as num?)?.toInt() ?? 0;

    final hasUpdate = latest.isNotEmpty &&
        downloadUrl.isNotEmpty &&
        isNewerVersion(latest, current);

    return AppUpdateInfo(
      currentVersion: current,
      latestVersion: latest.isEmpty ? current : latest,
      tagName: tagName.isEmpty ? 'v$current' : tagName,
      releaseNotes: notes.isEmpty ? '性能优化与体验升级' : notes,
      apkDownloadUrl: downloadUrl,
      apkFileName: fileName,
      apkSizeBytes: size,
      digest: apkAsset?['digest']?.toString() ?? '',
      hasUpdate: hasUpdate,
    );
  }

  static Map<String, dynamic>? _pickBestApkAsset(
    List<Map<String, dynamic>> assets,
  ) {
    final apks = assets.where((a) {
      final name = (a['name'] ?? '').toString().toLowerCase();
      return name.endsWith('.apk');
    }).toList();
    if (apks.isEmpty) return null;

    // Prefer arm64-v8a / arm64 build for modern Android devices.
    for (final a in apks) {
      final name = (a['name'] ?? '').toString().toLowerCase();
      if (name.contains('arm64')) return a;
    }
    return apks.first;
  }

  static Future<String> downloadApk(
    AppUpdateInfo info, {
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName =
        info.apkFileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final savePath = '${dir.path}/$safeName';
    final file = File(savePath);
    if (await file.exists()) {
      await file.delete();
    }

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(minutes: 5),
        followRedirects: true,
        maxRedirects: 5,
      ),
    );

    await dio.download(
      info.apkDownloadUrl,
      savePath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
    );
    final actual = 'sha256:${await sha256.bind(file.openRead()).first}';
    if (info.digest != actual || info.apkSizeBytes != await file.length()) {
      await file.delete();
      throw const FormatException('安装包校验失败，请从官方发布页重新下载');
    }
    return savePath;
  }

  /// Returns `'ok'` when system installer launched, `'need_permission'` when
  /// Android unknown-sources settings screen was opened.
  static Future<String> installApk(String filePath) async {
    if (kIsWeb || !Platform.isAndroid) {
      return 'unsupported';
    }
    final res = await _channel.invokeMethod<String>(
      'installApk',
      {'path': filePath},
    );
    return res ?? 'ok';
  }

  /// Opens the system dialer pre-filled with [phone] (no CALL_PHONE permission needed).
  static Future<bool> dialPhone(String phone) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty || kIsWeb || !Platform.isAndroid) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>(
        'dialPhone',
        {'phone': trimmed},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
