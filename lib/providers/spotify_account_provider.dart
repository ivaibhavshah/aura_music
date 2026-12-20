import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/spotify_session_service.dart';

class SpotifyAccountProvider with ChangeNotifier {
  static const String _kSpDc = 'sp_session_dc_cookie';
  static const String _kAccessToken = 'sp_session_access_token';
  static const String _kExpiresAt = 'sp_session_expires_at';
  static const String _kProfile = 'sp_session_profile';

  String? _spDcCookie;
  String? _accessToken;
  int _expiresAtMs = 0;
  SpotifyAccountProfile? _profile;

  bool _isBusy = false;
  bool _isSyncing = false;
  String? _statusMessage;
  String? _errorMessage;

  SpotifyAccountProvider() {
    _load();
  }

  bool get isSignedIn => _spDcCookie != null && _spDcCookie!.isNotEmpty;
  SpotifyAccountProfile? get profile => _profile;
  bool get isBusy => _isBusy;
  bool get isSyncing => _isSyncing;
  String? get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _spDcCookie = prefs.getString(_kSpDc);
      _accessToken = prefs.getString(_kAccessToken);
      _expiresAtMs = prefs.getInt(_kExpiresAt) ?? 0;
      final rawProfile = prefs.getString(_kProfile);
      if (rawProfile != null && rawProfile.isNotEmpty) {
        _profile = SpotifyAccountProfile.fromJson(
          json.decode(rawProfile) as Map<String, dynamic>,
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> signInWithSpDc(String rawInput) async {
    final spDc = SpotifySessionService.extractSpDcCookie(rawInput);
    if (spDc == null) {
      _errorMessage = 'Paste a valid sp_dc cookie value from open.spotify.com.';
      _statusMessage = null;
      notifyListeners();
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _statusMessage = 'Verifying Spotify session...';
    notifyListeners();

    final token = await SpotifySessionService.fetchAccessToken(spDc);
    if (token == null) {
      _isBusy = false;
      _statusMessage = null;
      _errorMessage =
          'Could not sign in with that sp_dc cookie. Make sure you are signed into open.spotify.com and copy a fresh sp_dc value.';
      notifyListeners();
      return false;
    }

    _spDcCookie = spDc;
    _accessToken = token.accessToken;
    _expiresAtMs = token.expiresAtMs;

    final profile = await SpotifySessionService.fetchProfile(token.accessToken);
    _profile = profile;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSpDc, spDc);
    await prefs.setString(_kAccessToken, token.accessToken);
    await prefs.setInt(_kExpiresAt, token.expiresAtMs);
    if (profile != null) {
      await prefs.setString(_kProfile, json.encode(profile.toJson()));
    }

    _isBusy = false;
    _statusMessage = profile != null
        ? 'Signed in as ${profile.displayName}'
        : 'Signed in to Spotify';
    notifyListeners();
    return true;
  }

  Future<String?> _ensureValidToken() async {
    if (_spDcCookie == null || _spDcCookie!.isEmpty) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_accessToken != null &&
        _accessToken!.isNotEmpty &&
        now < (_expiresAtMs - 60000)) {
      return _accessToken;
    }
    final refreshed = await SpotifySessionService.fetchAccessToken(_spDcCookie!);
    if (refreshed == null) {
      _errorMessage = 'Spotify session expired. Please sign in again with a fresh sp_dc cookie.';
      notifyListeners();
      return null;
    }
    _accessToken = refreshed.accessToken;
    _expiresAtMs = refreshed.expiresAtMs;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccessToken, refreshed.accessToken);
    await prefs.setInt(_kExpiresAt, refreshed.expiresAtMs);
    return refreshed.accessToken;
  }

  Future<void> signOut() async {
    _spDcCookie = null;
    _accessToken = null;
    _expiresAtMs = 0;
    _profile = null;
    _statusMessage = null;
    _errorMessage = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSpDc);
    await prefs.remove(_kAccessToken);
    await prefs.remove(_kExpiresAt);
    await prefs.remove(_kProfile);
  }

  Future<List<Playlist>> syncPlaylists() async {
    final token = await _ensureValidToken();
    if (token == null) return [];
    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = 'Loading Spotify playlists...';
    notifyListeners();
    try {
      final playlists = await SpotifySessionService.fetchUserPlaylists(token);
      _statusMessage = playlists.isNotEmpty
          ? 'Synced ${playlists.length} Spotify playlists'
          : 'No Spotify playlists found';
      return playlists;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<List<Song>> syncLikedSongs() async {
    final token = await _ensureValidToken();
    if (token == null) return [];
    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = 'Loading Spotify Liked Songs...';
    notifyListeners();
    try {
      final tracks = await SpotifySessionService.fetchSavedTracks(token);
      _statusMessage = tracks.isNotEmpty
          ? 'Synced ${tracks.length} liked songs from Spotify'
          : 'No saved tracks found';
      return tracks;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
