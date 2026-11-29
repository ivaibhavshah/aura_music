import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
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
      final uri = Uri.parse(manifestUrl);
      final response = await http.get(uri, headers: {
        'User-Agent': 'AuraMusic-AppUpdateChecker',
      }).timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        return AppUpdateInfo.noUpdate(
          currentVersion: currentVer,
          currentBuildNumber: currentBuild,
        );
      }

      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      final String remoteVer = (data['version'] ?? data['tag_name'] ?? '1.0.0')
          .toString()
          .replaceAll(RegExp(r'[^0-9\.]'), '');
      final int remoteBuild = (data['build_number'] as num?)?.toInt() ?? 0;
      final String changelog = (data['changelog'] ?? data['body'] ?? 'Performance improvements and bug fixes.').toString();
      final String apkUrl = (data['apk_url'] ?? data['html_url'] ?? '').toString();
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
        downloadUrl: apkUrl,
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
