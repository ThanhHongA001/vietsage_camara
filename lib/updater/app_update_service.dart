import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    this.tagName = '',
    this.releaseTitle = '',
    this.releaseNotes = '',
    this.apkDownloadUrl = '',
    this.apkFileName = '',
    this.apkSizeBytes = 0,
    this.htmlUrl = '',
    this.message = '',
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String tagName;
  final String releaseTitle;
  final String releaseNotes;
  final String apkDownloadUrl;
  final String apkFileName;
  final int apkSizeBytes;
  final String htmlUrl;
  final String message;

  bool get hasApkAsset => apkDownloadUrl.trim().isNotEmpty;
}

/// Dich vu tu dong kiem tra va tai cap nhat APK moi nhat tu GitHub Releases:
/// https://github.com/ThanhHongA001/vietsage_camara/releases
class AppUpdateService {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  static const String githubOwner = 'ThanhHongA001';
  static const String githubRepo = 'vietsage_camara';
  static const String fallbackVersion = '1.0.0';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/$githubOwner/$githubRepo/releases';

  static const MethodChannel _channel =
      MethodChannel('com.example.vietsage_camara/updater');

  Future<String> getCurrentVersion() async {
    if (!Platform.isAndroid) return fallbackVersion;
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      final name = map?['versionName']?.toString().trim() ?? '';
      return name.isNotEmpty ? name : fallbackVersion;
    } catch (_) {
      return fallbackVersion;
    }
  }

  Future<AppUpdateInfo> checkForUpdate({http.Client? httpClient}) async {
    final currentVersion = await getCurrentVersion();
    final client = httpClient ?? http.Client();
    final ownsClient = httpClient == null;

    try {
      final response = await client
          .get(
            Uri.parse(latestReleaseApiUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'VietSageCamera/$fallbackVersion',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 404) {
        return AppUpdateInfo(
          currentVersion: currentVersion,
          latestVersion: currentVersion,
          hasUpdate: false,
          htmlUrl: releasesPageUrl,
          message:
              'Bạn đang dùng phiên bản mới nhất (v$currentVersion).',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('GitHub API phản hồi HTTP ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Phản hồi bản phát hành không hợp lệ.');
      }

      return parseGitHubRelease(
        decoded,
        currentVersion: currentVersion,
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  static AppUpdateInfo parseGitHubRelease(
    Map<String, dynamic> releaseJson, {
    required String currentVersion,
  }) {
    final tagName = (releaseJson['tag_name'] ?? '').toString().trim();
    final latestVersion = normalizeVersion(tagName);
    final title = (releaseJson['name'] ?? tagName).toString().trim();
    final notes = (releaseJson['body'] ?? '').toString().trim();
    final htmlUrl =
        (releaseJson['html_url'] ?? releasesPageUrl).toString().trim();

    var apkUrl = '';
    var apkName = '';
    var apkSize = 0;

    final assets = releaseJson['assets'];
    if (assets is List) {
      for (final item in assets) {
        if (item is! Map<String, dynamic>) continue;
        final name = (item['name'] ?? '').toString();
        final url = (item['browser_download_url'] ?? '').toString();
        if (name.toLowerCase().endsWith('.apk') && url.isNotEmpty) {
          apkUrl = url;
          apkName = name;
          apkSize = (item['size'] as num?)?.toInt() ?? 0;
          // Uu tien ban release/universal neu co nhieu file APK
          if (name.toLowerCase().contains('release') ||
              name.toLowerCase().contains('arm64')) {
            break;
          }
        }
      }
    }

    final hasNewer =
        latestVersion.isNotEmpty && compareVersions(latestVersion, currentVersion) > 0;

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: latestVersion.isNotEmpty ? latestVersion : currentVersion,
      hasUpdate: hasNewer,
      tagName: tagName,
      releaseTitle: title,
      releaseNotes: notes,
      apkDownloadUrl: apkUrl,
      apkFileName: apkName,
      apkSizeBytes: apkSize,
      htmlUrl: htmlUrl,
      message: hasNewer
          ? 'Đã có phiên bản mới v$latestVersion!'
          : 'Bạn đang dùng phiên bản mới nhất (v$currentVersion).',
    );
  }

  /// Tai file APK ve thu muc cache va bao cao tien trinh (0.0..1.0).
  Future<String> downloadApk(
    AppUpdateInfo info, {
    required void Function(double progress, int receivedBytes, int totalBytes)
        onProgress,
  }) async {
    if (!info.hasApkAsset) {
      throw Exception('Bản phát hành chưa đính kèm file cài đặt APK.');
    }

    final tempDir = await getTemporaryDirectory();
    final safeVer = info.latestVersion.replaceAll(RegExp(r'[^0-9a-zA-Z._-]'), '_');
    final filePath =
        '${tempDir.path}${Platform.pathSeparator}vietsage_camera_$safeVer.apk';
    final file = File(filePath);

    final client = http.Client();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(info.apkDownloadUrl))
        ..headers['User-Agent'] = 'VietSageCamera/${info.currentVersion}';
      final streamed = await client.send(request).timeout(
            const Duration(seconds: 30),
          );

      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw Exception('Không thể tải APK (HTTP ${streamed.statusCode}).');
      }

      final total = streamed.contentLength ?? info.apkSizeBytes;
      var received = 0;
      sink = file.openWrite();

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress(progress, received, total);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      return file.path;
    } catch (e) {
      await sink?.close();
      if (await file.exists()) {
        await file.delete().catchError((_) => file);
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Mo trinh cai dat APK he thong Android thong qua FileProvider.
  /// Tra ve 'LAUNCHED' hoac 'NEED_PERMISSION'.
  Future<String> installApk(String filePath) async {
    if (!Platform.isAndroid) {
      throw Exception('Tự cài đặt APK chỉ hỗ trợ trên thiết bị Android.');
    }
    final status = await _channel.invokeMethod<String>(
      'installApk',
      {'filePath': filePath},
    );
    return status ?? 'LAUNCHED';
  }

  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    return v.trim();
  }

  /// So sanh SemVer (+ build optional): >0 neu a > b, 0 neu bang, <0 neu a < b.
  static int compareVersions(String a, String b) {
    final normA = normalizeVersion(a);
    final normB = normalizeVersion(b);

    final partsA = normA.split('+');
    final partsB = normB.split('+');

    final coreA = partsA.first
        .split('.')
        .map((s) => int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();
    final coreB = partsB.first
        .split('.')
        .map((s) => int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();

    final maxLen = coreA.length > coreB.length ? coreA.length : coreB.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < coreA.length ? coreA[i] : 0;
      final vb = i < coreB.length ? coreB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }

    final buildA = partsA.length > 1 ? (int.tryParse(partsA[1]) ?? 0) : 0;
    final buildB = partsB.length > 1 ? (int.tryParse(partsB[1]) ?? 0) : 0;
    return buildA.compareTo(buildB);
  }
}
