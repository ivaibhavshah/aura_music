import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../providers/theme_provider.dart';

class AudioEffectsSheet extends StatelessWidget {
  const AudioEffectsSheet({super.key});

  static void show(BuildContext context) {
    final theme = ThemeProvider.maybeRead(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.surfaceColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const AudioEffectsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final theme = ThemeProvider.maybeWatch(context);
    final presets = const ['Normal', 'Slowed', 'Nightcore', 'Podcast', '8D Space'];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.tune_rounded, color: theme.accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Audio Effects',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Real-time speed & spatial panning',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: music.hasActiveEffects ? music.resetAudioEffects : null,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Reset'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.accent,
                    disabledForegroundColor: theme.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Presets
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets.map((preset) {
                final isSelected = (preset == 'Normal' && !music.hasActiveEffects) ||
                    (preset == 'Slowed' && (music.playbackSpeed - 0.84).abs() < 0.03) ||
                    (preset == 'Nightcore' && (music.playbackSpeed - 1.24).abs() < 0.03) ||
                    (preset == 'Podcast' && (music.playbackSpeed - 1.15).abs() < 0.03) ||
                    (preset == '8D Space' && music.is8DEnabled);
                return ChoiceChip(
                  label: Text(preset),
                  selected: isSelected,
                  onSelected: (_) => music.applyEffectPreset(preset),
                  selectedColor: theme.accent.withValues(alpha: 0.22),
                  backgroundColor: theme.surfaceElevated,
                  side: BorderSide(
                    color: isSelected ? theme.accent : theme.borderColor,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected ? theme.accent : theme.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            // Speed slider
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Playback Speed',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${music.playbackSpeed.toStringAsFixed(2)}×',
                  style: TextStyle(
                    color: theme.accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            Slider(
              value: music.playbackSpeed.clamp(0.5, 2.0),
              min: 0.5,
              max: 2.0,
              divisions: 30,
              activeColor: theme.accent,
              inactiveColor: theme.surfaceElevated,
              onChanged: music.setPlaybackSpeed,
            ),
            const SizedBox(height: 10),
            // Spatial Balance / 8D Panning
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Stereo Pan (L / R)',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  music.is8DEnabled
                      ? 'Auto 8D'
                      : (music.spatialBalance.abs() < 0.05
                          ? 'Center'
                          : music.spatialBalance < 0
                              ? 'L ${(-music.spatialBalance * 100).round()}%'
                              : 'R ${(music.spatialBalance * 100).round()}%'),
                  style: TextStyle(
                    color: theme.accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            Slider(
              value: music.spatialBalance.clamp(-1.0, 1.0),
              min: -1.0,
              max: 1.0,
              activeColor: theme.accent,
              inactiveColor: theme.surfaceElevated,
              onChanged: music.is8DEnabled ? null : music.setSpatialBalance,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '8D Spatial Auto-Pan',
                style: TextStyle(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                'Smoothly sweeps audio between left & right ears',
                style: TextStyle(color: theme.textMuted, fontSize: 12),
              ),
              value: music.is8DEnabled,
              activeThumbColor: theme.accent,
              onChanged: music.toggle8D,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Lock Effects Across Queue',
                style: TextStyle(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                'Keep speed and panning active on next track',
                style: TextStyle(color: theme.textMuted, fontSize: 12),
              ),
              value: music.effectsLocked,
              activeThumbColor: theme.accent,
              onChanged: music.setEffectsLocked,
            ),
          ],
        ),
      ),
    );
  }
}
