import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_music/services/saavn_session_service.dart';
import 'package:aura_music/services/ytmusic_session_service.dart';

void main() {
  group('SaavnSessionService Tests', () {
    test('hasSessionCookie detects JioSaavn session cookies', () {
      expect(SaavnSessionService.hasSessionCookie('L=english; I=abc123; B=xyz'), isTrue);
      expect(SaavnSessionService.hasSessionCookie('UID=99999; foo=bar'), isTrue);
      expect(SaavnSessionService.hasSessionCookie('other=value'), isFalse);
      expect(SaavnSessionService.hasSessionCookie(''), isFalse);
    });

    test('normalizeCookieHeader accepts valid cookies and rejects invalid input', () {
      expect(
        SaavnSessionService.normalizeCookieHeader('  L=english; I=abc123  '),
        'L=english; I=abc123',
      );
      expect(SaavnSessionService.normalizeCookieHeader('not-a-cookie'), isNull);
    });

    test('ServiceProfile round-trips JSON', () {
      const profile = ServiceProfile(
        id: 'u1',
        displayName: 'Vaibhav',
        subtitle: 'JioSaavn Pro',
        imageUrl: 'https://example.com/a.jpg',
      );
      final decoded = ServiceProfile.fromJson(profile.toJson());
      expect(decoded.id, 'u1');
      expect(decoded.displayName, 'Vaibhav');
      expect(decoded.subtitle, 'JioSaavn Pro');
    });
  });

  group('YtMusicSessionService Tests', () {
    test('sha1Hex matches FIPS 180-4 test vector for "abc"', () {
      expect(
        YtMusicSessionService.sha1Hex(utf8.encode('abc')),
        'a9993e364706816aba3e25717850c26c9cd0d89d',
      );
    });

    test('extractSapisid prefers __Secure-3PAPISID and falls back to SAPISID', () {
      expect(
        YtMusicSessionService.extractSapisid('SAPISID=old; __Secure-3PAPISID=new123; a=b'),
        'new123',
      );
      expect(
        YtMusicSessionService.extractSapisid('SID=foo; SAPISID=sapi456'),
        'sapi456',
      );
      expect(YtMusicSessionService.extractSapisid('SID=foo; HSID=bar'), isNull);
    });

    test('buildSapisidHash formats standard SAPISIDHASH header', () {
      final header = YtMusicSessionService.buildSapisidHash(
        'test_sapisid',
        timestampSeconds: 1700000000,
      );
      expect(header.startsWith('SAPISIDHASH 1700000000_'), isTrue);
      expect(header.length, 'SAPISIDHASH 1700000000_'.length + 40);
    });
  });
}
