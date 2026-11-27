import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/song.dart';
import 'saavn_service.dart';

class DownloadService {
  static Future<Directory> _getDownloadDir() async {
    final docDir = await getApplicationDocumentsDirectory();
    final downloadDir = Directory('${docDir.path}/aura_offline');
    if (!await downloadDir.exists()) {
      await downloadDir.create(recursive: true);
    }
    return downloadDir;
  }

  /// Downloads a song to local storage for offline playback
  static Future<Song?> downloadSong(
    Song song, {
    void Function(double progress)? onProgress,
  }) async {
    try {
      final dir = await _getDownloadDir();
      // Clean safe filename using song id
      final safeId = song.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final targetFile = File('${dir.path}/$safeId.m4a');

      // If already downloaded and valid
      if (await targetFile.exists() && await targetFile.length() > 1024) {
        return song.copyWith(localFilePath: targetFile.path);
      }

      // Ensure stream URL is available
      String? url = song.streamUrl;
      if (url == null || url.isEmpty) {
        final resolved = await SaavnService.resolveTrack('${song.title} ${song.artist}');
        if (resolved != null && resolved.streamUrl != null && resolved.streamUrl!.isNotEmpty) {
          url = resolved.streamUrl;
        }
      }

      if (url == null || url.isEmpty) {
        debugPrint('Download error: Could not resolve stream URL for ${song.title}');
        return null;
      }

      final client = http.Client();
      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)';
      final response = await client.send(request);

      if (response.statusCode != 200) {
        debugPrint('Download HTTP error: ${response.statusCode}');
        return null;
      }

      final contentLength = response.contentLength ?? 0;
      int downloadedBytes = 0;
      final sink = targetFile.openWrite();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        if (contentLength > 0 && onProgress != null) {
          onProgress(downloadedBytes / contentLength);
        }
      }

      await sink.flush();
      await sink.close();
      client.close();

      return song.copyWith(
        localFilePath: targetFile.path,
        streamUrl: url,
      );
    } catch (e) {
      debugPrint('Download error: $e');
      return null;
    }
  }

  /// Deletes local file for a song
  static Future<bool> deleteSong(Song song) async {
    try {
      if (song.localFilePath != null) {
        final f = File(song.localFilePath!);
        if (await f.exists()) {
          await f.delete();
        }
      } else {
        final dir = await _getDownloadDir();
        final safeId = song.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final f = File('${dir.path}/$safeId.m4a');
        if (await f.exists()) {
          await f.delete();
        }
      }
      return true;
    } catch (e) {
      debugPrint('Delete download error: $e');
      return false;
    }
  }

  /// Checks if file exists on disk
  static bool isFileAvailable(Song song) {
    if (song.localFilePath == null) return false;
    return File(song.localFilePath!).existsSync();
  }
}
