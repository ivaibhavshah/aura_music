import 'package:flutter_test/flutter_test.dart';
import 'package:aura_music/services/saavn_service.dart';
import 'package:aura_music/services/youtube_service.dart';
import 'package:aura_music/services/lyrics_service.dart';
import 'package:aura_music/services/lyrics_translation_service.dart';
import 'package:aura_music/services/spotify_service.dart';
import 'package:aura_music/services/aura_link_service.dart';
import 'package:aura_music/models/genre.dart';
import 'package:aura_music/models/playlist.dart';
import 'package:aura_music/models/song.dart';
import 'package:aura_music/models/lyric_line.dart';

void main() {
  group('SaavnService Tests', () {
    test('DES Decryption handles empty or null gracefully', () {
      expect(SaavnService.decryptMediaUrl(null), isNull);
      expect(SaavnService.decryptMediaUrl(''), isNull);
    });

    test('HTML Unescaping decodes XML entities properly', () {
      expect(SaavnService.unescapeHtml('&quot;Hello&quot; &amp; World&#039;s'), '"Hello" & World\'s');
      expect(SaavnService.unescapeHtml('Song &amp; Melody'), 'Song & Melody');
    });

    test('Live Search returns valid songs with 320kbps streams', () async {
      final results = await SaavnService.search('Arijit Singh Kesariya', quality: '320');
      expect(results, isNotEmpty);
      final first = results.first;
      expect(first.title, isNotEmpty);
      expect(first.artist, isNotEmpty);
      expect(first.image, contains('500x500'));
      expect(first.streamUrl, isNotNull);
      expect(first.streamUrl, contains('.mp4'));
    });

    test('Live Search returns Classical and Ghazal maestos', () async {
      final classical = await SaavnService.search('Hariprasad Chaurasia Flute');
      expect(classical, isNotEmpty);
      expect(classical.first.artist.toLowerCase(), contains('chaurasia'));

      final ghazal = await SaavnService.search('Jagjit Singh Ghazals');
      expect(ghazal, isNotEmpty);
      expect(ghazal.first.artist.toLowerCase(), contains('jagjit'));
    });
  });

  group('Lyrics & Translation Tests', () {
    test('Live LRCLIB lyrics fetching and timestamp parsing', () async {
      final lyrics = await LyricsService.getLyrics('Kesariya', 'Arijit Singh');
      expect(lyrics.hasSynced || (lyrics.plainLyrics?.isNotEmpty ?? false), isTrue);
      if (lyrics.hasSynced) {
        expect(lyrics.syncedLines, isNotEmpty);
        expect(lyrics.syncedLines.first.text, isNotEmpty);
        expect(lyrics.syncedLines.first.time, isNotNull);
      }
    });

    test('Lyrics Translation to English meaning preserves timing', () async {
      final original = [
        LyricLine(time: const Duration(seconds: 5), text: 'पल पल दिल के पास तुम रहती हो'),
        LyricLine(time: const Duration(seconds: 10), text: 'जीवन मीठी प्यास यह कहती हो'),
      ];

      final translated = await LyricsTranslationService.transform(
        songId: 'test_song_1',
        lines: original,
        targetLang: 'en_meaning',
      );

      expect(translated.length, equals(original.length));
      expect(translated[0].time, equals(original[0].time));
      expect(translated[1].time, equals(original[1].time));
      expect(translated[0].text, isNotEmpty);
    });

    test('Lyrics Transliteration to Hindi Devanagari script', () async {
      final original = [
        LyricLine(time: const Duration(seconds: 2), text: 'pal pal dil ke paas'),
      ];

      final hindi = await LyricsTranslationService.transform(
        songId: 'test_song_2',
        lines: original,
        targetLang: 'hi',
      );

      expect(hindi.length, equals(1));
      expect(hindi[0].time, equals(original[0].time));
      expect(hindi[0].text, contains('पल'));
    });

    test('Lyrics Transliteration to Roman / English script', () async {
      final original = [
        LyricLine(time: const Duration(seconds: 3), text: 'ਕੁੜੀਏ ਨੀਂ ਤੇਰੇ ਬਰਾਊਨ ਰੰਗ ਨੇ'),
      ];

      final roman = await LyricsTranslationService.transform(
        songId: 'test_song_3',
        lines: original,
        targetLang: 'roman',
      );

      expect(roman.length, equals(1));
      expect(roman[0].time, equals(original[0].time));
    });
  });

  group('SpotifyService Tests', () {
    test('extractId parses various Spotify URL formats', () {
      expect(SpotifyService.extractId('https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M'), '37i9dQZF1DXcBWIGoYBM5M');
      expect(SpotifyService.extractId('https://open.spotify.com/album/4eLPsYPBmXABThSJ821sqY?si=123'), '4eLPsYPBmXABThSJ821sqY');
      expect(SpotifyService.extractId('invalid-url'), isNull);
    });

    test('parseTextList converts plaintext song lists to playlist', () {
      const text = '''
1. Kesariya - Arijit Singh
2. Cheques - Shubh
3. Brown Munde - AP Dhillon
''';
      final pl = SpotifyService.parseTextList(text, name: 'My Playlist');
      expect(pl.name, 'My Playlist');
      expect(pl.tracks.length, 3);
      expect(pl.tracks[0].title, 'Kesariya');
      expect(pl.tracks[0].artist, 'Arijit Singh');
    });
  });

  group('Genre Model Tests', () {
    test('allGenres list has diverse coverage and valid gradients', () {
      expect(MusicGenre.allGenres.length, greaterThanOrEqualTo(10));
      for (final g in MusicGenre.allGenres) {
        expect(g.id, isNotEmpty);
        expect(g.name, isNotEmpty);
        expect(g.searchQuery, isNotEmpty);
        expect(g.gradient.length, equals(2));
        expect(g.subcategories, isNotEmpty);
        expect(g.subcategories.first, equals('All'));
      }
    });

    test('Classical and Ghazal genres are present with maestro queries', () {
      final classical = MusicGenre.allGenres.firstWhere((g) => g.id == 'classical_ragas');
      expect(classical.searchQuery.toLowerCase(), contains('chaurasia'));
      expect(classical.subcategories, contains('Hariprasad Chaurasia Flute'));

      final ghazals = MusicGenre.allGenres.firstWhere((g) => g.id == 'ghazals');
      expect(ghazals.searchQuery.toLowerCase(), contains('jagjit'));
    });
  });

  group('YouTube & Saavn Playlist Importer Tests', () {
    test('YouTube extractPlaylistId parses multiple formats', () {
      expect(
        YouTubeService.extractPlaylistId('https://www.youtube.com/playlist?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI'),
        'PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI',
      );
      expect(
        YouTubeService.extractPlaylistId('https://music.youtube.com/playlist?list=PL4fGSIFgk5Uce-Wf3a4oX5oQhL9pU55hL&feature=share'),
        'PL4fGSIFgk5Uce-Wf3a4oX5oQhL9pU55hL',
      );
      expect(
        YouTubeService.extractPlaylistId('PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI'),
        'PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI',
      );
    });

    test('YouTube cleanTitle strips video descriptors', () {
      expect(YouTubeService.cleanTitle('Song Title (Official Music Video)'), 'Song Title');
      expect(YouTubeService.cleanTitle('Another Track [Official Audio]'), 'Another Track');
      expect(YouTubeService.cleanTitle('Melody (Lyric Video)'), 'Melody');
    });

    test('Saavn extractToken extracts valid tokens', () {
      expect(
        SaavnService.extractToken('https://www.jiosaavn.com/featured/romantic-hits-2023/8w1Zk0v,e2E_'),
        '8w1Zk0v,e2E_',
      );
      expect(
        SaavnService.extractToken('https://www.jiosaavn.com/album/blackmail/m5jK1zZ-wSg_/'),
        'm5jK1zZ-wSg_',
      );
    });
  });

  group('Song Model Offline Storage Tests', () {
    test('localFilePath properly serializes and reflects isDownloaded', () {
      final onlineSong = Song(
        id: 's1',
        title: 'Title',
        artist: 'Artist',
        image: 'img.jpg',
      );
      expect(onlineSong.isDownloaded, isFalse);
      expect(onlineSong.localFilePath, isNull);

      final offlineSong = onlineSong.copyWith(localFilePath: '/data/user/0/app/offline/s1.m4a');
      expect(offlineSong.isDownloaded, isTrue);
      expect(offlineSong.localFilePath, '/data/user/0/app/offline/s1.m4a');

      final json = offlineSong.toJson();
      expect(json['localFilePath'], '/data/user/0/app/offline/s1.m4a');

      final revived = Song.fromJson(json);
      expect(revived.isDownloaded, isTrue);
      expect(revived.localFilePath, '/data/user/0/app/offline/s1.m4a');
    });
  });

  group('Song Deduplication Tests', () {
    test('deduplicate removes exact ID and normalized title+artist duplicates', () {
      final songs = [
        Song(id: '1', title: 'Kesariya', artist: 'Arijit Singh, Pritam', image: ''),
        Song(id: '1', title: 'Kesariya', artist: 'Arijit Singh, Pritam', image: ''),
        Song(id: '2', title: 'Kesariya (From "Brahmastra")', artist: 'Pritam, Arijit Singh', image: ''),
        Song(id: '3', title: 'Kesariya (Lofi)', artist: 'Arijit Singh', image: ''),
        Song(id: '4', title: 'Tum Se Hi', artist: 'Mohit Chauhan', image: ''),
        Song(id: '5', title: 'Tum Se Hi (feat. Pritam)', artist: 'Mohit Chauhan', image: ''),
      ];

      final deduped = Song.deduplicate(songs);
      expect(deduped.map((s) => s.id).toList(), ['1', '3', '4']);
    });

    test('isSameTrack distinguishes different artists with same title', () {
      final a = Song(id: 'a', title: 'Stay', artist: 'Justin Bieber', image: '');
      final b = Song(id: 'b', title: 'Stay', artist: 'Rihanna', image: '');
      expect(Song.isSameTrack(a, b), isFalse);
    });
  });

  group('Vibe-Matched Recommendation Tests', () {
    test('detects devotional vibe for Krishna Ki Chetavani and builds devotional queries', () {
      final song = Song(
        id: 'pvKwTG_7',
        title: 'Krishna Ki Chetavani (Rashmirathi)',
        artist: 'Kalii, Lovenish Khatri',
        album: 'Krishna Ki Chetavani',
        image: '',
      );

      expect(SaavnService.detectVibeName(song), 'devotional');
      final queries = SaavnService.buildRecommendationQueries(song);
      expect(queries, contains('Kalii bhajan'));
      expect(queries, contains('krishna bhajan hindi devotional'));
    });

    test('word boundary prevents false devotional match on Brahmastra', () {
      final song = Song(
        id: 'r2',
        title: 'Kesariya',
        artist: 'Arijit Singh, Pritam',
        album: 'Brahmastra',
        image: '',
      );

      expect(SaavnService.detectVibeName(song), isNull);
    });
  });

  group('AuraLinkService Tests', () {
    test('builds and parses auramusic:// song share URL', () {
      final song = Song(
        id: 'pvKwTG_7',
        title: 'Krishna Ki Chetavani (Rashmirathi)',
        artist: 'Agam Aggarwal',
        album: 'Dev Vani',
        duration: 310,
        image: 'https://example.com/img.jpg',
      );

      final text = AuraLinkService.formatSongShareText(song);
      expect(text, contains('auramusic://song?'));

      final parsed = AuraLinkService.parse(text);
      expect(parsed, isA<AuraSongLink>());
      final restored = (parsed as AuraSongLink).song;
      expect(restored.id, 'pvKwTG_7');
      expect(restored.title, 'Krishna Ki Chetavani (Rashmirathi)');
      expect(restored.artist, 'Agam Aggarwal');
      expect(restored.duration, 310);
    });

    test('builds and parses compressed auramusic:// playlist share URL', () {
      final playlist = Playlist(
        id: 'pl_1',
        name: 'Bhakti Mix',
        cover: 'https://example.com/cover.jpg',
        tracks: [
          Song(id: '1', title: 'Krishna Ki Chetavani', artist: 'Agam Aggarwal', image: ''),
          Song(id: '2', title: 'Achyutam Keshavam', artist: 'Devi Radhike Ji', image: ''),
        ],
      );

      final text = AuraLinkService.formatPlaylistShareText(playlist);
      expect(text, contains('auramusic://playlist?d='));

      final parsed = AuraLinkService.parse(text);
      expect(parsed, isA<AuraPlaylistLink>());
      final restored = (parsed as AuraPlaylistLink).playlist;
      expect(restored.name, 'Bhakti Mix');
      expect(restored.tracks.length, 2);
      expect(restored.tracks[0].title, 'Krishna Ki Chetavani');
      expect(restored.tracks[1].artist, 'Devi Radhike Ji');
    });
  });
}
