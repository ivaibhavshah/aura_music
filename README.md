# Aura Music - Flutter Mobile App 🎵

Aura Music is a high-performance cross-platform music streaming player built with Flutter. It delivers subscription-free, ad-free 320kbps audio streaming with real-time synchronized scrolling lyrics, Spotify playlist importing, and offline persistence.

---

## 📦 Releases & Downloads

[![Latest Release](https://img.shields.io/github/v/release/ivaibhavshah/aura_music?style=flat-square)](https://github.com/ivaibhavshah/aura_music/releases/latest)

Download the latest builds from the [GitHub Releases](https://github.com/ivaibhavshah/aura_music/releases) page:

| Platform | Artifact | Direct Download |
| :--- | :--- | :--- |
| **Android** | Release APK | [AuraMusic-v1.2.5.apk](https://github.com/ivaibhavshah/aura_music/releases/download/v1.2.5/AuraMusic-v1.2.5.apk) |
| **Windows (x64)** | Installer (`.exe`) | [AuraMusic-v1.2.5-windows-x64-setup.exe](https://github.com/ivaibhavshah/aura_music/releases/download/v1.2.5/AuraMusic-v1.2.5-windows-x64-setup.exe) |
| **Windows (x64)** | Portable (`.zip`) | [AuraMusic-v1.2.5-windows-x64.zip](https://github.com/ivaibhavshah/aura_music/releases/download/v1.2.5/AuraMusic-v1.2.5-windows-x64.zip) |

### Release History
- **[v1.2.5](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.5)** *(2026-11-29)* — In-app update downloader & direct installer for Android/Windows, fixed Android Bluetooth media controls, and added Release Radar on Home screen.
- **[v1.2.4](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.4)** *(2026-11-29)* — Added Windows desktop support (media keys, CLI `auramusic://` links, Windows update resolver), fixed bottom clearance behind player layout & added swipe-to-skip gestures, and added cache-busting & GitHub Releases API fallback for in-app updates.
- **[v1.2.3](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.3)** *(2026-11-29)* — Added cache-busting and GitHub Releases API fallback in `UpdateService`.
- **[v1.2.2](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.2)** *(2026-11-29)* — Prevented `audioplayers` from stealing audio focus from `MediaSession`.
- **[v1.2.1](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.1)** *(2026-11-29)* — Configured `UpdateService` manifest URL, Android HTTPS query, and automated release APK workflow.
- **[v1.2.0](https://github.com/ivaibhavshah/aura_music/releases/tag/v1.2.0)** *(2026-11-27)* — Added offline downloads, YouTube/JioSaavn playlists, `auramusic://` sharing links, and app icon.

---

## 🚀 Key Features

- **320kbps CD-Quality Audio Streaming**: Direct high-bitrate AAC CDN streaming from JioSaavn with pure Dart DES-ECB PKCS7 decryption.
- **Dynamic Bitrate Selector**: Easily switch between `320 kbps (High/Lossless)`, `160 kbps (Standard)`, and `96 kbps (Data Saver)`.
- **Smart 3-Tier Multi-Track Resolver**:
  - *Tier 1*: Exact song query match.
  - *Tier 2*: Strips secondary collaborating artists (`ft.`, `feat.`, `,`, `&`).
  - *Tier 3*: Strips brackets, acoustic, remix, or video descriptors to guarantee zero playback misses.
- **Real-Time Synced Lyrics**: Powered by LRCLIB with microsecond accuracy. Highlights the active line, automatically scrolls to current lyrics, and lets you tap any line to seek immediately.
- **Full UTF-8 Localization**: Seamlessly renders Devanagari (Hindi) and Gurmukhi (Punjabi) lyrics with zero mojibake or corrupt characters.
- **In-App Direct Version Manager**:
  - Automatically checks for new versions on startup.
  - Manual "Updates" button in the Home header.
  - Shows an **Update Available Dialog** with changelog, version diff, and 1-tap download link.
  - Supports optional `force_update` and "Skip this version" preferences.
- **Spotify & Text Playlist Importer**:
  - Import any public Spotify playlist or album URL (`https://open.spotify.com/playlist/...`).
  - Import raw text song lists (`Song Title - Artist Name`).
- **Full Player & Mini Player**: Expandable bottom sheet mini-player, queue management, repeat, shuffle, and favorites.
- **Offline Storage**: Persists custom playlists, liked songs, recently played history, and audio quality preferences via `shared_preferences`.

---

## 🔄 How the Version Manager Works

1. **Host your `version.json`**:
   Place the included [`version.json`](file:///c:/Users/vaibh/Downloads/project/aura_music/version.json) on GitHub Raw, GitHub Releases, Cloudflare Worker, or any public hosting:
   ```json
   {
     "version": "1.0.1",
     "build_number": 2,
     "release_date": "2026-11-25",
     "changelog": "• Added real-time synced lyrics with tap-to-seek\n• Multi-tier fallback track resolution\n• 320kbps CD-quality audio streaming engine",
     "apk_url": "https://github.com/your-username/aura-music/releases/download/v1.0.1/app-release.apk",
     "force_update": false
   }
   ```
2. **Set your URL**:
   In [`lib/services/update_service.dart`](file:///c:/Users/vaibh/Downloads/project/aura_music/lib/services/update_service.dart):
   ```dart
   static String manifestUrl = 'https://raw.githubusercontent.com/<YOUR-REPO>/main/version.json';
   ```
3. **When you release a new version**:
   - Update `version: 1.0.1+2` in `pubspec.yaml` and build the APK.
   - Upload the APK to your release host.
   - Bump `version` and update `changelog` in `version.json`.
   - All users currently using the app will automatically get the **Update Available** popup with your release notes and a direct **Update Now** download button!

---

## 📁 Project Architecture (`aura_music/lib`)

```
lib/
├── main.dart                       # App entrypoint, Material theme, navigation shell & auto-update trigger
├── models/
│   ├── song.dart                   # Song metadata model with formatted duration
│   ├── playlist.dart               # Playlist schema supporting Spotify & custom mixes
│   ├── lyric_line.dart             # Synchronized LRC timestamp model
│   └── update_info.dart            # In-app version & update model
├── services/
│   ├── saavn_service.dart          # JioSaavn API, DES decryption & multi-tier resolver
│   ├── spotify_service.dart        # Spotify embed scraper & text list parser
│   ├── lyrics_service.dart         # LRCLIB synced & plain lyrics fetcher with UTF-8 support
│   ├── storage_service.dart        # Local persistence for playlists, favorites & recents
│   └── update_service.dart         # Version checker, semantic comparator & download launcher
├── providers/
│   └── music_provider.dart         # AudioPlayer controller, state, queue & playback logic
├── screens/
│   ├── home_screen.dart            # Featured artists, quick import banner, quality & update button
│   ├── search_screen.dart          # Live search with artist quick chips
│   ├── library_screen.dart         # Liked songs, playlists management & delete actions
│   ├── playlist_detail_screen.dart # Playlist cover, "Play All", "Delete", tracklist
│   ├── now_playing_screen.dart     # Full-screen player with artwork & lyrics toggle
│   └── lyrics_view.dart            # Auto-scrolling synced lyrics with tap-to-seek
└── widgets/
    ├── mini_player.dart            # Floating persistent bottom mini player
    ├── import_playlist_dialog.dart # Dual-tab modal for Spotify links & text lists
    ├── update_dialog.dart          # Beautiful in-app update prompt with changelog & download
    └── song_tile.dart              # Reusable song row with equalizer animation & favorites
```

---

## 📱 How to Run

### 1. Run on Android Device / Emulator:
```bash
cd c:\Users\vaibh\Downloads\project\aura_music
& "C:\flutterSdk\flutter\bin\flutter.bat" run
```

### 2. Build Release Android APK:
```bash
cd c:\Users\vaibh\Downloads\project\aura_music
& "C:\flutterSdk\flutter\bin\flutter.bat" build apk --release
```
The output APK will be generated at:
`aura_music/build/app/outputs/flutter-apk/app-release.apk`

### 3. Run in Chrome / Web:
```bash
cd c:\Users\vaibh\Downloads\project\aura_music
& "C:\flutterSdk\flutter\bin\flutter.bat" run -d chrome
```
