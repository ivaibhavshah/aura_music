class AppUpdateInfo {
  final String currentVersion;
  final int currentBuildNumber;
  final String latestVersion;
  final int latestBuildNumber;
  final bool hasUpdate;
  final String releaseNotes;
  final String downloadUrl;
  final String releaseDate;
  final bool isForceUpdate;

  AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuildNumber,
    required this.latestVersion,
    required this.latestBuildNumber,
    required this.hasUpdate,
    required this.releaseNotes,
    required this.downloadUrl,
    this.releaseDate = '',
    this.isForceUpdate = false,
  });

  factory AppUpdateInfo.noUpdate({
    required String currentVersion,
    required int currentBuildNumber,
  }) {
    return AppUpdateInfo(
      currentVersion: currentVersion,
      currentBuildNumber: currentBuildNumber,
      latestVersion: currentVersion,
      latestBuildNumber: currentBuildNumber,
      hasUpdate: false,
      releaseNotes: '',
      downloadUrl: '',
    );
  }
}
