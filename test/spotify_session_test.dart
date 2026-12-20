import 'package:flutter_test/flutter_test.dart';
import 'package:aura_music/services/spotify_session_service.dart';

void main() {
  group('SpotifySessionService Cookie Tests', () {
    test('extractSpDcCookie extracts raw value and full Cookie header', () {
      const sample = 'AQD_abcdefghijklmnopqrstuvwxyz_123456';
      expect(SpotifySessionService.extractSpDcCookie(sample), sample);
      expect(
        SpotifySessionService.extractSpDcCookie('sp_dc=$sample; sp_key=xyz; path=/'),
        sample,
      );
      expect(
        SpotifySessionService.extractSpDcCookie('foo=bar; sp_dc=$sample'),
        sample,
      );
    });

    test('extractSpDcCookie rejects empty or invalid cookies', () {
      expect(SpotifySessionService.extractSpDcCookie(''), isNull);
      expect(SpotifySessionService.extractSpDcCookie('   '), isNull);
      expect(SpotifySessionService.extractSpDcCookie('short'), isNull);
      expect(SpotifySessionService.extractSpDcCookie('sp_key=abc123; foo=bar'), isNull);
    });

    test('SpotifySessionToken.isExpired checks expiration with safety buffer', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final valid = SpotifySessionToken(accessToken: 't', expiresAtMs: now + 300000);
      final almostExpired = SpotifySessionToken(accessToken: 't', expiresAtMs: now + 30000);
      expect(valid.isExpired, isFalse);
      expect(almostExpired.isExpired, isTrue);
    });

    test('SpotifyAccountProfile parses Spotify API response', () {
      final profile = SpotifyAccountProfile.fromSpotifyApi({
        'id': 'user_1',
        'display_name': 'Vaibhav',
        'email': 'v@example.com',
        'product': 'premium',
        'images': [
          {'url': 'https://i.scdn.co/avatar.jpg'}
        ],
      });
      expect(profile.id, 'user_1');
      expect(profile.displayName, 'Vaibhav');
      expect(profile.isPremium, isTrue);
      expect(profile.imageUrl, 'https://i.scdn.co/avatar.jpg');
    });
  });
}
