import 'dart:io' show File;
import 'package:flutter/material.dart';
import '../models/update_info.dart';
import '../services/update_service.dart';

class UpdateDialog extends StatefulWidget {
  final AppUpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  static Future<void> show(BuildContext context, AppUpdateInfo info) async {
    return showDialog(
      context: context,
      barrierDismissible: !info.isForceUpdate,
      builder: (_) => UpdateDialog(updateInfo: info),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  bool _isInstalling = false;
  bool _cancelled = false;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  File? _downloadedFile;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _startInAppUpdate() async {
    if (!UpdateService.supportsInAppInstall) {
      await UpdateService.launchDownload(widget.updateInfo.downloadUrl);
      if (mounted && !widget.updateInfo.isForceUpdate) {
        Navigator.pop(context);
      }
      return;
    }

    if (_downloadedFile != null && await _downloadedFile!.exists()) {
      await _installFile(_downloadedFile!);
      return;
    }

    setState(() {
      _isDownloading = true;
      _cancelled = false;
      _receivedBytes = 0;
      _totalBytes = 0;
      _errorMessage = null;
      _statusMessage = 'Starting download...';
    });

    try {
      final file = await UpdateService.downloadUpdate(
        updateInfo: widget.updateInfo,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
            _statusMessage = total > 0
                ? 'Downloading... ${_formatMb(received)} / ${_formatMb(total)} MB (${((received / total) * 100).toStringAsFixed(0)}%)'
                : 'Downloading... ${_formatMb(received)} MB';
          });
        },
        isCancelled: () => _cancelled,
      );

      if (!mounted) return;
      _downloadedFile = file;
      setState(() {
        _isDownloading = false;
      });
      await _installFile(file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _isInstalling = false;
        _statusMessage = null;
        _errorMessage = _cancelled
            ? 'Download cancelled.'
            : 'Update failed: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  Future<void> _installFile(File file) async {
    setState(() {
      _isInstalling = true;
      _errorMessage = null;
      _statusMessage = 'Launching installer...';
    });

    try {
      final result = await UpdateService.installDownloadedUpdate(file.path);
      if (!mounted) return;

      if (result == 'permission_required') {
        setState(() {
          _isInstalling = false;
          _statusMessage =
              'Enable "Install unknown apps" for Aura Music, then tap Install Update.';
        });
        return;
      }

      setState(() {
        _isInstalling = false;
        _statusMessage = 'Installer opened.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInstalling = false;
        _statusMessage = null;
        _errorMessage = 'Could not start installer: $e';
      });
    }
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final updateInfo = widget.updateInfo;
    final canDismiss = !updateInfo.isForceUpdate && !_isDownloading;

    return PopScope(
      canPop: canDismiss,
      child: Dialog(
        backgroundColor: const Color(0xFF161B26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 420,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Icon
              Center(
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.system_update_rounded,
                      color: Color(0xFF10B981),
                      size: 34,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              const Center(
                child: Text(
                  'Update Available! 🎉',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Version Pill
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0E14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'v${updateInfo.currentVersion}',
                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.arrow_forward_rounded, color: Color(0xFF10B981), size: 14),
                      ),
                      Text(
                        'v${updateInfo.latestVersion}',
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // What's New Section
              const Text(
                "WHAT'S NEW",
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 140),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0E14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    updateInfo.releaseNotes.isNotEmpty
                        ? updateInfo.releaseNotes
                        : '• New features & performance improvements\n• Bug fixes and stability enhancements',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Action Buttons / Progress
              if (_isDownloading || _isInstalling) ...[
                LinearProgressIndicator(
                  value: _isDownloading && _totalBytes > 0
                      ? _receivedBytes / _totalBytes
                      : null,
                  backgroundColor: const Color(0xFF0B0E14),
                  color: const Color(0xFF10B981),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 10),
                if (_statusMessage != null)
                  Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                if (_isDownloading && !updateInfo.isForceUpdate) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () {
                      setState(() => _cancelled = true);
                    },
                    child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                  ),
                ],
              ] else ...[
                if (_statusMessage != null) ...[
                  Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF10B981), fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_errorMessage != null) ...[
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                ],
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(
                    _downloadedFile != null ? Icons.install_mobile_rounded : Icons.download_rounded,
                    size: 20,
                  ),
                  label: Text(
                    _downloadedFile != null ? 'Install Update' : 'Update Now',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  onPressed: _startInAppUpdate,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => UpdateService.launchDownload(updateInfo.downloadUrl),
                    child: const Text(
                      'Download in Browser instead',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ],
              ],

              if (!updateInfo.isForceUpdate && !_isDownloading && !_isInstalling) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      child: const Text('Skip Version', style: TextStyle(color: Colors.white38, fontSize: 12)),
                      onPressed: () {
                        UpdateService.skipVersion(updateInfo.latestVersion);
                        Navigator.pop(context);
                      },
                    ),
                    TextButton(
                      child: const Text('Later', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
