import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/saavn_session_service.dart';
import '../services/ytmusic_session_service.dart';

class ConnectedAccountsProvider with ChangeNotifier {
  static const String _kSaavnCookie = 'saavn_session_cookie';
  static const String _kSaavnProfile = 'saavn_session_profile';
  static const String _kYtmCookie = 'ytm_session_cookie';
  static const String _kYtmProfile = 'ytm_session_profile';

  // JioSaavn state
  String? _saavnCookie;
  ServiceProfile? _saavnProfile;
  bool _saavnBusy = false;
  bool _saavnSyncing = false;
  String? _saavnMessage;
  String? _saavnError;

  // YouTube Music state
  String? _ytmCookie;
  ServiceProfile? _ytmProfile;
  bool _ytmBusy = false;
  bool _ytmSyncing = false;
  String? _ytmMessage;
  String? _ytmError;

  ConnectedAccountsProvider() {
    _load();
  }

  // JioSaavn getters
  bool get isSaavnSignedIn => _saavnCookie != null && _saavnCookie!.isNotEmpty;
  ServiceProfile? get saavnProfile => _saavnProfile;
  bool get isSaavnBusy => _saavnBusy;
  bool get isSaavnSyncing => _saavnSyncing;
  String? get saavnMessage => _saavnMessage;
  String? get saavnError => _saavnError;

  // YouTube Music getters
  bool get isYtmSignedIn => _ytmCookie != null && _ytmCookie!.isNotEmpty;
  ServiceProfile? get ytmProfile => _ytmProfile;
  bool get isYtmBusy => _ytmBusy;
  bool get isYtmSyncing => _ytmSyncing;
  String? get ytmMessage => _ytmMessage;
  String? get ytmError => _ytmError;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _saavnCookie = prefs.getString(_kSaavnCookie);
      final spRaw = prefs.getString(_kSaavnProfile);
      if (spRaw != null && spRaw.isNotEmpty) {
        _saavnProfile = ServiceProfile.fromJson(
          json.decode(spRaw) as Map<String, dynamic>,
        );
      }

      _ytmCookie = prefs.getString(_kYtmCookie);
      final ytRaw = prefs.getString(_kYtmProfile);
      if (ytRaw != null && ytRaw.isNotEmpty) {
        _ytmProfile = ServiceProfile.fromJson(
          json.decode(ytRaw) as Map<String, dynamic>,
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  // ==================== JIOSAAVN ====================

  Future<bool> signInSaavn(String rawCookies) async {
    final normalized = SaavnSessionService.normalizeCookieHeader(rawCookies);
    if (normalized == null) {
      _saavnError = 'No valid JioSaavn session cookie found.';
      _saavnMessage = null;
      notifyListeners();
      return false;
    }

    _saavnBusy = true;
    _saavnError = null;
    _saavnMessage = 'Verifying JioSaavn session...';
    notifyListeners();

    final profile = await SaavnSessionService.fetchProfile(normalized) ??
        const ServiceProfile(
          id: 'saavn_user',
          displayName: 'JioSaavn User',
          subtitle: 'Signed in',
        );

    _saavnCookie = normalized;
    _saavnProfile = profile;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSaavnCookie, normalized);
    await prefs.setString(_kSaavnProfile, json.encode(profile.toJson()));

    _saavnBusy = false;
    _saavnMessage = 'Signed in as ${profile.displayName}';
    notifyListeners();
    return true;
  }

  Future<void> signOutSaavn() async {
    _saavnCookie = null;
    _saavnProfile = null;
    _saavnMessage = null;
    _saavnError = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSaavnCookie);
    await prefs.remove(_kSaavnProfile);
  }

  Future<List<Playlist>> syncSaavnPlaylists({String quality = '320'}) async {
    if (!isSaavnSignedIn) return [];
    _saavnSyncing = true;
    _saavnError = null;
    _saavnMessage = 'Syncing JioSaavn playlists...';
    notifyListeners();
    try {
      final list = await SaavnSessionService.fetchUserPlaylists(
        _saavnCookie!,
        quality: quality,
      );
      _saavnMessage = list.isNotEmpty
          ? 'Synced ${list.length} JioSaavn playlists'
          : 'No JioSaavn playlists found';
      return list;
    } finally {
      _saavnSyncing = false;
      notifyListeners();
    }
  }

  Future<List<Song>> syncSaavnLikedSongs({String quality = '320'}) async {
    if (!isSaavnSignedIn) return [];
    _saavnSyncing = true;
    _saavnError = null;
    _saavnMessage = 'Syncing JioSaavn liked songs...';
    notifyListeners();
    try {
      final songs = await SaavnSessionService.fetchLikedSongs(
        _saavnCookie!,
        quality: quality,
      );
      _saavnMessage = songs.isNotEmpty
          ? 'Synced ${songs.length} liked songs from JioSaavn'
          : 'No saved JioSaavn songs found';
      return songs;
    } finally {
      _saavnSyncing = false;
      notifyListeners();
    }
  }

  // ==================== YOUTUBE MUSIC ====================

  Future<bool> signInYtMusic(String rawCookies) async {
    if (!YtMusicSessionService.hasSessionCookie(rawCookies)) {
      _ytmError = 'Missing SAPISID / __Secure-3PAPISID cookie from music.youtube.com.';
      _ytmMessage = null;
      notifyListeners();
      return false;
    }

    _ytmBusy = true;
    _ytmError = null;
    _ytmMessage = 'Verifying YouTube Music session...';
    notifyListeners();

    final trimmed = rawCookies.trim();
    final profile = await YtMusicSessionService.fetchProfile(trimmed) ??
        const ServiceProfile(
          id: 'ytmusic_user',
          displayName: 'YouTube Music User',
          subtitle: 'Signed in with Google',
        );

    _ytmCookie = trimmed;
    _ytmProfile = profile;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kYtmCookie, trimmed);
    await prefs.setString(_kYtmProfile, json.encode(profile.toJson()));

    _ytmBusy = false;
    _ytmMessage = 'Signed in as ${profile.displayName}';
    notifyListeners();
    return true;
  }

  Future<void> signOutYtMusic() async {
    _ytmCookie = null;
    _ytmProfile = null;
    _ytmMessage = null;
    _ytmError = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kYtmCookie);
    await prefs.remove(_kYtmProfile);
  }

  Future<List<Playlist>> syncYtMusicPlaylists() async {
    if (!isYtmSignedIn) return [];
    _ytmSyncing = true;
    _ytmError = null;
    _ytmMessage = 'Syncing YouTube Music playlists...';
    notifyListeners();
    try {
      final list = await YtMusicSessionService.fetchUserPlaylists(_ytmCookie!);
      _ytmMessage = list.isNotEmpty
          ? 'Synced ${list.length} YouTube Music playlists'
          : 'No YouTube Music playlists found';
      return list;
    } finally {
      _ytmSyncing = false;
      notifyListeners();
    }
  }

  Future<List<Song>> syncYtMusicLikedSongs() async {
    if (!isYtmSignedIn) return [];
    _ytmSyncing = true;
    _ytmError = null;
    _ytmMessage = 'Syncing YouTube Music Liked songs...';
    notifyListeners();
    try {
      final songs = await YtMusicSessionService.fetchLikedSongs(_ytmCookie!);
      _ytmMessage = songs.isNotEmpty
          ? 'Synced ${songs.length} liked songs from YouTube Music'
          : 'No liked YouTube Music songs found';
      return songs;
    } finally {
      _ytmSyncing = false;
      notifyListeners();
    }
  }
}
