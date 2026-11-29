import 'dart:convert';
import 'dart:io' show File, Platform, Process, ProcessStartMode, exit;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/update_info.dart';

class UpdateService {
  /// Default Update Manifest endpoint.
  /// You can replace this URL with your GitHub Raw URL, Cloudflare Worker, or hosting URL.
  /// Example JSON format:
  /// {
  ///   "version": "1.1.0",
  ///   "build_number": 2,
  ///   "release_date": "2026-11-25",
  ///   "changelog": "- Added offline downloads\n- Fixed audio glitch\n- Faster lyrics sync",
  ///   "apk_url": "https://github.com/your-username/aura-music/releases/latest/download/app-release.apk",
  ///   "force_update": false
  /// }
  static String manifestUrl = 'https://raw.githubusercontent.com/ivaibhavshah/aura_music/main/version.json';
  static const String githubReleaseFallbackUrl =
      'https://api.github.com/repos/ivaibhavshah/aura_music/releases/latest';

  static const String _keySkippedVersion = 'aura_skipped_version';

  /// Fetches current app version from package_info_plus
  static Future<Map<String, dynamic>> getCurrentAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return {
        'version': info.version,
        'buildNumber': int.tryParse(info.buildNumber) ?? 1,
      };
    } catch (_) {
      return {'version': '1.0.0', 'buildNumber': 1};
    }
  }

  /// Checks for update against remote manifest or GitHub release
  static Future<AppUpdateInfo> checkForUpdate({bool ignoreSkipped = false}) async {
    final currentInfo = await getCurrentAppVersion();
    final String currentVer = currentInfo['version'];
    final int currentBuild = currentInfo['buildNumber'];

    try {
      Map<String, dynamic>? data = await _fetchJson(
        Uri.parse('$manifestUrl?t=${DateTime.now().millisecondsSinceEpoch}'),
      );
      data ??= await _fetchJson(Uri.parse(githubReleaseFallbackUrl));
      if (data == null) {
        return AppUpdateInfo.noUpdate(
          currentVersion: currentVer,
          currentBuildNumber: currentBuild,
        );
      }

      final String remoteVer = (data['version'] ?? data['tag_name'] ?? '1.0.0')
          .toString()
          .replaceAll(RegExp(r'[^0-9\.]'), '');
      final int remoteBuild = (data['build_number'] as num?)?.toInt() ?? 0;
      final String changelog = (data['changelog'] ?? data['body'] ?? 'Performance improvements and bug fixes.').toString();
      final String downloadUrl = _resolveDownloadUrl(data);
      final String releaseDate = (data['release_date'] ?? data['published_at'] ?? '').toString();
      final bool isForce = data['force_update'] as bool? ?? false;

      // Check if user previously chose to skip this version
      if (!ignoreSkipped && !isForce) {
        final prefs = await SharedPreferences.getInstance();
        final skippedVer = prefs.getString(_keySkippedVersion);
        if (skippedVer == remoteVer) {
          return AppUpdateInfo.noUpdate(
            currentVersion: currentVer,
            currentBuildNumber: currentBuild,
          );
        }
      }

      final bool isNewer = _isVersionGreater(
        remoteVer: remoteVer,
        remoteBuild: remoteBuild,
        currentVer: currentVer,
        currentBuild: currentBuild,
      );

      return AppUpdateInfo(
        currentVersion: currentVer,
        currentBuildNumber: currentBuild,
        latestVersion: remoteVer,
        latestBuildNumber: remoteBuild,
        hasUpdate: isNewer,
        releaseNotes: changelog,
        downloadUrl: downloadUrl,
        releaseDate: releaseDate,
        isForceUpdate: isForce,
      );
    } catch (e) {
      return AppUpdateInfo.noUpdate(
        currentVersion: currentVer,
        currentBuildNumber: currentBuild,
      );
    }
  }

  /// Compares Semantic Versions (e.g. 1.1.0 > 1.0.9)
  static bool _isVersionGreater({
    required String remoteVer,
    required int remoteBuild,
    required String currentVer,
    required int currentBuild,
  }) {
    final remoteParts = remoteVer.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final currentParts = currentVer.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    while (remoteParts.length < 3) {
      remoteParts.add(0);
    }
    while (currentParts.length < 3) {
      currentParts.add(0);
    }

    for (int i = 0; i < 3; i++) {
      if (remoteParts[i] > currentParts[i]) return true;
      if (remoteParts[i] < currentParts[i]) return false;
    }

    // If semver is identical, compare build number
    return remoteBuild > currentBuild;
  }

  /// Saves version to skipped list so user isn't prompted repeatedly
  static Future<void> skipVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySkippedVersion, version);
  }

  static Future<Map<String, dynamic>?> _fetchJson(Uri uri) async {
    try {
      final response = await http.get(uri, headers: {
        'User-Agent': 'AuraMusic-AppUpdateChecker',
        'Cache-Control': 'no-cache',
      }).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      return json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String _resolveDownloadUrl(Map<String, dynamic> data) {
    final isWindows = !kIsWeb && Platform.isWindows;
    final directUrl = isWindows
        ? (data['windows_url'] ?? '').toString()
        : (data['apk_url'] ?? '').toString();
    if (directUrl.isNotEmpty) return directUrl;

    if (data['assets'] is List) {
      if (isWindows) {
        String? versionedExe;
        String? fallbackExe;
        String? fallbackZip;
        for (final asset in (data['assets'] as List)) {
          if (asset is Map && asset['browser_download_url'] is String) {
            final url = asset['browser_download_url'] as String;
            final name = url.split('/').last;
            if (name.startsWith('AuraMusic-v') && name.endsWith('windows-x64-setup.exe')) {
              versionedExe = url;
              break;
            }
            if (name.endsWith('windows-x64-setup.exe')) fallbackExe = url;
            if (name.endsWith('.exe')) fallbackExe ??= url;
            if (name.endsWith('windows-x64.zip')) fallbackZip ??= url;
          }
        }
        if (versionedExe != null) return versionedExe;
        if (fallbackExe != null) return fallbackExe;
        if (fallbackZip != null) return fallbackZip;
      } else {
        String? versionedApk;
        String? fallbackApk;
        for (final asset in (data['assets'] as List)) {
          if (asset is Map && asset['browser_download_url'] is String) {
            final url = asset['browser_download_url'] as String;
            final name = url.split('/').last;
            if (name.startsWith('AuraMusic-v') && name.endsWith('.apk')) {
              versionedApk = url;
              break;
            }
            if (name.endsWith('app-release.apk')) fallbackApk = url;
            if (name.endsWith('.apk')) fallbackApk ??= url;
          }
        }
        if (versionedApk != null) return versionedApk;
        if (fallbackApk != null) return fallbackApk;
      }
    }

    return (data['html_url'] ?? '').toString();
  }

  static const MethodChannel _updaterChannel =
      MethodChannel('com.auramusic.aura_music/updater');

  static bool get supportsInAppInstall =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows);

  /// Downloads the release binary to the temp directory with progress callbacks.
  static Future<File> downloadUpdate({
    required AppUpdateInfo updateInfo,
    required void Function(int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
  }) async {
    final uri = Uri.parse(updateInfo.downloadUrl);
    final tempDir = await getTemporaryDirectory();
    final isWindows = !kIsWeb && Platform.isWindows;
    final urlFileName = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    final String fileName;
    if (isWindows) {
      fileName = urlFileName.endsWith('.zip')
          ? 'AuraMusic-v${updateInfo.latestVersion}-windows-x64.zip'
          : 'AuraMusic-v${updateInfo.latestVersion}-windows-x64-setup.exe';
    } else {
      fileName = 'AuraMusic-v${updateInfo.latestVersion}.apk';
    }

    final targetFile = File('${tempDir.path}${Platform.pathSeparator}$fileName');
    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    final client = http.Client();
    final sink = targetFile.openWrite();
    try {
      final request = http.Request('GET', uri)
        ..headers['User-Agent'] = 'AuraMusic-AppUpdater';
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Download failed (HTTP ${response.statusCode})');
      }

      final totalBytes = response.contentLength ?? 0;
      var receivedBytes = 0;

      await for (final chunk in response.stream) {
        if (isCancelled != null && isCancelled()) {
          throw Exception('Download cancelled');
        }
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress(receivedBytes, totalBytes);
      }
      await sink.flush();
      await sink.close();

      if (receivedBytes == 0) {
        throw Exception('Downloaded file is empty');
      }
      return targetFile;
    } catch (e) {
      await sink.close();
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Launches the platform installer directly for a downloaded update file.
  /// Returns `'started'` or `'permission_required'` (Android unknown sources).
  static Future<String> installDownloadedUpdate(String filePath) async {
    if (!kIsWeb && Platform.isAndroid) {
      final res = await _updaterChannel.invokeMethod<String>(
        'installApk',
        {'filePath': filePath},
      );
      return res ?? 'started';
    }

    if (!kIsWeb && Platform.isWindows) {
      if (filePath.toLowerCase().endsWith('.exe')) {
        await Process.start(
          filePath,
          [],
          mode: ProcessStartMode.detached,
        );
        // Exit shortly after spawning installer so aura_music.exe is not locked.
        Future.delayed(const Duration(milliseconds: 500), () => exit(0));
        return 'started';
      } else {
        await Process.start(
          'explorer.exe',
          ['/select,$filePath'],
          mode: ProcessStartMode.detached,
        );
        return 'started';
      }
    }

    return 'unsupported';
  }

  /// Launches the direct download link or GitHub release page in browser
  static Future<bool> launchDownload(String url) async {
    if (url.isEmpty) return false;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
