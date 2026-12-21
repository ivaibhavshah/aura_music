import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../providers/spotify_account_provider.dart';
import '../providers/connected_accounts_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/dial_progress_bar.dart';
import 'connected_accounts_screen.dart';

class CustomizeScreen extends StatelessWidget {
  const CustomizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final music = context.watch<MusicProvider>();

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Text(
          'Customize',
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
        children: [
          // Live Preview Card
          _buildLivePreview(theme),
          const SizedBox(height: 22),

          _sectionHeader('QUICK THEMES', theme),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _presetCard(
                  label: 'Default',
                  subtitle: 'Glass • Glow',
                  swatch: const Color(0xFF10B981),
                  selected: theme.preset == QuickThemePreset.defaultAura &&
                      theme.customAccentValue == null,
                  theme: theme,
                  onTap: () => theme.applyQuickPreset(QuickThemePreset.defaultAura),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _presetCard(
                  label: 'Apple',
                  subtitle: 'Frost • Plain',
                  swatch: const Color(0xFFFA2D48),
                  selected: theme.preset == QuickThemePreset.apple &&
                      theme.customAccentValue == null,
                  theme: theme,
                  onTap: () => theme.applyQuickPreset(QuickThemePreset.apple),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _presetCard(
                  label: 'Google',
                  subtitle: 'Solid • Wave',
                  swatch: const Color(0xFF818CF8),
                  selected: theme.preset == QuickThemePreset.google &&
                      theme.customAccentValue == null,
                  theme: theme,
                  onTap: () => theme.applyQuickPreset(QuickThemePreset.google),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          _sectionHeader('PALETTE & SURFACES', theme),
          const SizedBox(height: 10),
          _cardContainer(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Color Palette',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _segmentedRow<AppPaletteMode>(
                  options: const [
                    (AppPaletteMode.dark, 'Dark'),
                    (AppPaletteMode.vibrant, 'Vibrant'),
                    (AppPaletteMode.light, 'Light'),
                  ],
                  selected: theme.palette,
                  onSelect: theme.setPalette,
                  theme: theme,
                ),
                const SizedBox(height: 16),
                Text('Surface Material',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _segmentedRow<SurfaceStyle>(
                  options: const [
                    (SurfaceStyle.liquidGlass, 'Liquid Glass'),
                    (SurfaceStyle.frost, 'Frost'),
                    (SurfaceStyle.solid, 'Solid'),
                  ],
                  selected: theme.surface,
                  onSelect: theme.setSurface,
                  theme: theme,
                ),
                if (theme.surface != SurfaceStyle.solid) ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Transparency',
                          style: TextStyle(color: theme.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                      Text('${(theme.glassOpacity * 100).round()}%',
                          style: TextStyle(color: theme.accent, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Slider(
                    value: theme.glassOpacity,
                    min: 0.35,
                    max: 0.95,
                    activeColor: theme.accent,
                    inactiveColor: theme.surfaceElevated,
                    onChanged: theme.setGlassOpacity,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Blur Strength',
                          style: TextStyle(color: theme.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                      Text('${theme.glassBlur.round()} px',
                          style: TextStyle(color: theme.accent, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Slider(
                    value: theme.glassBlur,
                    min: 0,
                    max: 32,
                    activeColor: theme.accent,
                    inactiveColor: theme.surfaceElevated,
                    onChanged: theme.setGlassBlur,
                  ),
                ],
                const SizedBox(height: 12),
                Text('Manual Accent Color',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: ThemeProvider.accentSwatches.map((color) {
                    final selected = theme.accent.toARGB32() == color.toARGB32();
                    return GestureDetector(
                      onTap: () => theme.setCustomAccent(color),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? theme.textPrimary : Colors.transparent,
                            width: 2.5,
                          ),
                          boxShadow: selected
                              ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 10)]
                              : null,
                        ),
                        child: selected
                            ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          _sectionHeader('NOW PLAYING & SCRUBBER', theme),
          const SizedBox(height: 10),
          _cardContainer(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Player Layout Theme',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _segmentedRow<PlayerThemeStyle>(
                  options: const [
                    (PlayerThemeStyle.appleMusic, 'Apple Music'),
                    (PlayerThemeStyle.ytMusic, 'YT Music'),
                    (PlayerThemeStyle.materialYou, 'Material You'),
                  ],
                  selected: theme.playerTheme,
                  onSelect: theme.setPlayerTheme,
                  theme: theme,
                ),
                const SizedBox(height: 16),
                Text('Progress Bar Style',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _segmentedRow<ProgressBarStyle>(
                  options: const [
                    (ProgressBarStyle.glow, 'Glow'),
                    (ProgressBarStyle.wave, 'Wave'),
                    (ProgressBarStyle.plain, 'Plain'),
                  ],
                  selected: theme.progressBarStyle,
                  onSelect: theme.setProgressBarStyle,
                  theme: theme,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          _sectionHeader('SPEED DIAL & NAVIGATION', theme),
          const SizedBox(height: 10),
          _cardContainer(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Grid Columns',
                        style: TextStyle(color: theme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    Row(
                      children: [2, 3].map((cols) {
                        final active = theme.dialColumns == cols;
                        return GestureDetector(
                          onTap: () => theme.setDialColumns(cols),
                          child: Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: active
                                  ? theme.accent.withValues(alpha: 0.2)
                                  : theme.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: active ? theme.accent : theme.borderColor,
                              ),
                            ),
                            child: Text(
                              '$cols ×',
                              style: TextStyle(
                                color: active ? theme.accent : theme.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Show Tile Labels',
                      style: TextStyle(color: theme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text('Display titles and subtitles over dial tiles',
                      style: TextStyle(color: theme.textMuted, fontSize: 12)),
                  value: theme.showDialLabels,
                  activeThumbColor: theme.accent,
                  onChanged: theme.setShowDialLabels,
                ),
                const Divider(height: 20),
                Text('Start Screen',
                    style: TextStyle(color: theme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _segmentedRow<int>(
                  options: const [
                    (0, 'Home'),
                    (1, 'Search'),
                    (2, 'Library'),
                  ],
                  selected: theme.startTabIndex,
                  onSelect: theme.setStartTabIndex,
                  theme: theme,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          _sectionHeader('CONNECTED ACCOUNTS', theme),
          const SizedBox(height: 10),
          Builder(
            builder: (ctx) {
              final linked = <String>[];
              try {
                if (ctx.watch<SpotifyAccountProvider>().isSignedIn) linked.add('Spotify');
                final acc = ctx.watch<ConnectedAccountsProvider>();
                if (acc.isSaavnSignedIn) linked.add('JioSaavn');
                if (acc.isYtmSignedIn) linked.add('YT Music');
              } catch (_) {}
              final subtitle = linked.isEmpty
                  ? 'Sign in to Spotify, JioSaavn & YouTube Music'
                  : 'Connected: ${linked.join(', ')}';
              return _cardContainer(
                theme: theme,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: theme.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.manage_accounts_rounded, color: theme.accent, size: 22),
                  ),
                  title: Text(
                    'Spotify • JioSaavn • YT Music',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    subtitle,
                    style: TextStyle(
                      color: linked.isNotEmpty ? theme.accent : theme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: theme.textMuted),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ConnectedAccountsScreen()),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),

          _sectionHeader('AUDIO QUALITY', theme),
          const SizedBox(height: 10),
          _cardContainer(
            theme: theme,
            child: _segmentedRow<String>(
              options: const [
                ('96', '96 kbps'),
                ('160', '160 kbps'),
                ('320', '320 kbps'),
              ],
              selected: music.audioQuality,
              onSelect: (q) => music.setAudioQuality(q),
              theme: theme,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'Dial-inspired UX • Aura Music',
              style: TextStyle(color: theme.textMuted, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLivePreview(ThemeProvider theme) {
    final blur = theme.effectiveBlur;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Container(
            height: 128,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.accent.withValues(alpha: 0.55),
                  theme.accentSecondary.withValues(alpha: 0.4),
                  theme.background,
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.glassFill,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: theme.borderColor, width: 1.2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: theme.accent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.graphic_eq_rounded, color: Colors.black, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Live Surface Preview',
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${theme.surface.name} • ${theme.playerTheme.name}',
                                style: TextStyle(
                                  color: theme.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    DialProgressBar(
                      progress: 0.62,
                      isPlaying: true,
                      style: theme.progressBarStyle,
                      activeColor: theme.accent,
                      inactiveColor: theme.textMuted.withValues(alpha: 0.28),
                      thumbColor: theme.textPrimary,
                      interactive: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, ThemeProvider theme) {
    return Text(
      title,
      style: TextStyle(
        color: theme.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _cardContainer({required ThemeProvider theme, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.borderColor),
      ),
      child: child,
    );
  }

  Widget _presetCard({
    required String label,
    required String subtitle,
    required Color swatch,
    required bool selected,
    required ThemeProvider theme,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? swatch.withValues(alpha: 0.16) : theme.surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? swatch : theme.borderColor,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
              child: selected
                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 15)
                  : null,
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentedRow<T>({
    required List<(T, String)> options,
    required T selected,
    required ValueChanged<T> onSelect,
    required ThemeProvider theme,
  }) {
    return Row(
      children: options.map((opt) {
        final isSelected = opt.$1 == selected;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(opt.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.accent.withValues(alpha: 0.2)
                    : theme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? theme.accent : theme.borderColor,
                ),
              ),
              child: Text(
                opt.$2,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? theme.accent : theme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
