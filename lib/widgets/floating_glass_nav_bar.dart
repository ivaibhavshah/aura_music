import 'dart:ui';
import 'package:flutter/material.dart';
import '../providers/theme_provider.dart';

class FloatingGlassNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool showDownloads;

  const FloatingGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.showDownloads = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ThemeProvider.maybeWatch(context);
    final blur = theme.effectiveBlur;

    return Container(
      margin: const EdgeInsets.fromLTRB(22, 4, 22, 14),
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: theme.isLight ? 0.14 : 0.55),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: theme.accent.withValues(alpha: theme.isLight ? 0.12 : 0.16),
            blurRadius: 20,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            decoration: BoxDecoration(
              color: theme.glassFill,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(
                color: theme.borderColor,
                width: 1.2,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildNavItem(
                  index: 0,
                  activeIcon: Icons.home_filled,
                  inactiveIcon: Icons.home_outlined,
                  label: 'Home',
                  theme: theme,
                ),
                _buildNavItem(
                  index: 1,
                  activeIcon: Icons.search_rounded,
                  inactiveIcon: Icons.search_rounded,
                  label: 'Search',
                  theme: theme,
                ),
                _buildNavItem(
                  index: 2,
                  activeIcon: Icons.library_music_rounded,
                  inactiveIcon: Icons.library_music_outlined,
                  label: 'Library',
                  theme: theme,
                ),
                if (showDownloads)
                  _buildNavItem(
                    index: 3,
                    activeIcon: Icons.offline_pin_rounded,
                    inactiveIcon: Icons.offline_pin_outlined,
                    label: 'Offline',
                    theme: theme,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData activeIcon,
    required IconData inactiveIcon,
    required String label,
    required ThemeProvider theme,
  }) {
    final isSelected = currentIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 18 : 14,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.accent.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: isSelected
              ? Border.all(
                  color: theme.accent.withValues(alpha: 0.35),
                  width: 1,
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : inactiveIcon,
              color: isSelected ? theme.accent : theme.textMuted,
              size: 23,
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
