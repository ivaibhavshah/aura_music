import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_music/models/dial_item.dart';
import 'package:aura_music/providers/theme_provider.dart';
import 'package:aura_music/widgets/dial_progress_bar.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('DialItem serializes and deserializes cleanly', () {
    const item = DialItem(
      id: 'pl_1',
      type: DialItemType.playlist,
      title: 'Workout Mix',
      subtitle: '12 tracks',
      image: 'https://example.com/cover.jpg',
    );
    final decoded = DialItem.fromJson(item.toJson());
    expect(decoded.id, 'pl_1');
    expect(decoded.type, DialItemType.playlist);
    expect(decoded.title, 'Workout Mix');
    expect(decoded.subtitle, '12 tracks');
    expect(decoded.key, 'playlist:pl_1');
  });

  test('ThemeProvider quick presets update surface, player theme, and progress bar', () {
    final theme = ThemeProvider();

    theme.applyQuickPreset(QuickThemePreset.apple);
    expect(theme.surface, SurfaceStyle.frost);
    expect(theme.playerTheme, PlayerThemeStyle.appleMusic);
    expect(theme.progressBarStyle, ProgressBarStyle.plain);
    expect(theme.accent, const Color(0xFFFA2D48));

    theme.applyQuickPreset(QuickThemePreset.google);
    expect(theme.surface, SurfaceStyle.solid);
    expect(theme.playerTheme, PlayerThemeStyle.materialYou);
    expect(theme.progressBarStyle, ProgressBarStyle.wave);
    expect(theme.effectiveBlur, 0.0);

    theme.setPalette(AppPaletteMode.light);
    expect(theme.isLight, true);

    theme.setDialColumns(2);
    expect(theme.dialColumns, 2);
  });

  testWidgets('DialProgressBar renders Glow, Wave, and Plain styles', (tester) async {
    for (final style in ProgressBarStyle.values) {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 280,
                  child: DialProgressBar(
                    progress: 0.45,
                    isPlaying: false,
                    style: style,
                    activeColor: const Color(0xFF10B981),
                    inactiveColor: Colors.white24,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(DialProgressBar), findsOneWidget);
    }
  });
}
