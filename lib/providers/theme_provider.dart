import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum QuickThemePreset {
  defaultAura,
  apple,
  google,
}

enum AppPaletteMode {
  dark,
  vibrant,
  light,
}

enum SurfaceStyle {
  liquidGlass,
  frost,
  solid,
}

enum PlayerThemeStyle {
  appleMusic,
  ytMusic,
  materialYou,
}

enum ProgressBarStyle {
  glow,
  wave,
  plain,
}

class ThemeProvider with ChangeNotifier {
  static const String _kPreset = 'dial_quick_preset';
  static const String _kPalette = 'dial_palette_mode';
  static const String _kSurface = 'dial_surface_style';
  static const String _kPlayerTheme = 'dial_player_theme';
  static const String _kProgressBar = 'dial_progress_bar_style';
  static const String _kGlassOpacity = 'dial_glass_opacity';
  static const String _kGlassBlur = 'dial_glass_blur';
  static const String _kCustomAccent = 'dial_custom_accent';
  static const String _kDialColumns = 'dial_grid_columns';
  static const String _kDialLabels = 'dial_show_labels';
  static const String _kStartTab = 'dial_start_tab_index';

  static const List<Color> accentSwatches = [
    Color(0xFF10B981), // Aura Emerald
    Color(0xFFFA2D48), // Apple Ruby
    Color(0xFF6366F1), // Material Indigo
    Color(0xFF38BDF8), // Sky Pulse
    Color(0xFFF59E0B), // Warm Amber
    Color(0xFFA855F7), // Electric Violet
    Color(0xFFEC4899), // Rose Pink
    Color(0xFF14B8A6), // Teal Mist
  ];

  QuickThemePreset _preset = QuickThemePreset.defaultAura;
  AppPaletteMode _palette = AppPaletteMode.dark;
  SurfaceStyle _surface = SurfaceStyle.liquidGlass;
  PlayerThemeStyle _playerTheme = PlayerThemeStyle.appleMusic;
  ProgressBarStyle _progressBarStyle = ProgressBarStyle.glow;
  double _glassOpacity = 0.72;
  double _glassBlur = 24.0;
  int? _customAccentValue;
  int _dialColumns = 3;
  bool _showDialLabels = true;
  int _startTabIndex = 0;

  ThemeProvider() {
    _load();
  }

  /// Safe lookup that works even in isolated widget tests without ThemeProvider.
  static ThemeProvider maybeWatch(BuildContext context) {
    try {
      return Provider.of<ThemeProvider>(context, listen: true);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  static ThemeProvider maybeRead(BuildContext context) {
    try {
      return Provider.of<ThemeProvider>(context, listen: false);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  static final ThemeProvider _fallbackInstance = ThemeProvider._detached();
  ThemeProvider._detached();

  // Getters
  QuickThemePreset get preset => _preset;
  AppPaletteMode get palette => _palette;
  SurfaceStyle get surface => _surface;
  PlayerThemeStyle get playerTheme => _playerTheme;
  ProgressBarStyle get progressBarStyle => _progressBarStyle;
  double get glassOpacity => _glassOpacity;
  double get glassBlur => _glassBlur;
  int? get customAccentValue => _customAccentValue;
  int get dialColumns => _dialColumns;
  bool get showDialLabels => _showDialLabels;
  int get startTabIndex => _startTabIndex;

  bool get isLight => _palette == AppPaletteMode.light;

  Color get accent {
    if (_customAccentValue != null) {
      return Color(_customAccentValue!);
    }
    switch (_preset) {
      case QuickThemePreset.apple:
        return const Color(0xFFFA2D48);
      case QuickThemePreset.google:
        return const Color(0xFF818CF8);
      case QuickThemePreset.defaultAura:
        return const Color(0xFF10B981);
    }
  }

  Color get accentSecondary {
    switch (_preset) {
      case QuickThemePreset.apple:
        return const Color(0xFFFF6B81);
      case QuickThemePreset.google:
        return const Color(0xFF38BDF8);
      case QuickThemePreset.defaultAura:
        return const Color(0xFF8B5CF6);
    }
  }

  Color get background {
    switch (_palette) {
      case AppPaletteMode.light:
        return const Color(0xFFF3F5F9);
      case AppPaletteMode.vibrant:
        return Color.alphaBlend(
          accent.withValues(alpha: 0.14),
          const Color(0xFF0A0B14),
        );
      case AppPaletteMode.dark:
        return const Color(0xFF090C12);
    }
  }

  Color get surfaceColor {
    switch (_palette) {
      case AppPaletteMode.light:
        return Colors.white;
      case AppPaletteMode.vibrant:
        return Color.alphaBlend(
          accent.withValues(alpha: 0.12),
          const Color(0xFF141826),
        );
      case AppPaletteMode.dark:
        return const Color(0xFF141923);
    }
  }

  Color get surfaceElevated {
    switch (_palette) {
      case AppPaletteMode.light:
        return const Color(0xFFE8ECF4);
      case AppPaletteMode.vibrant:
        return Color.alphaBlend(
          accent.withValues(alpha: 0.18),
          const Color(0xFF1D2336),
        );
      case AppPaletteMode.dark:
        return const Color(0xFF1C2331);
    }
  }

  Color get textPrimary => isLight ? const Color(0xFF0F172A) : Colors.white;
  Color get textSecondary =>
      isLight ? const Color(0xFF334155) : Colors.white.withValues(alpha: 0.72);
  Color get textMuted =>
      isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.48);

  Color get borderColor {
    switch (_surface) {
      case SurfaceStyle.liquidGlass:
        return isLight
            ? Colors.white.withValues(alpha: 0.65)
            : Colors.white.withValues(alpha: 0.18);
      case SurfaceStyle.frost:
        return isLight
            ? Colors.black.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.11);
      case SurfaceStyle.solid:
        return isLight
            ? Colors.black.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.07);
    }
  }

  double get effectiveBlur {
    switch (_surface) {
      case SurfaceStyle.liquidGlass:
        return _glassBlur;
      case SurfaceStyle.frost:
        return (_glassBlur * 0.55).clamp(4.0, 20.0);
      case SurfaceStyle.solid:
        return 0.0;
    }
  }

  double get effectiveGlassAlpha {
    switch (_surface) {
      case SurfaceStyle.liquidGlass:
        return _glassOpacity.clamp(0.35, 0.92);
      case SurfaceStyle.frost:
        return (_glassOpacity + 0.12).clamp(0.55, 0.95);
      case SurfaceStyle.solid:
        return 1.0;
    }
  }

  Color get glassFill => surfaceColor.withValues(alpha: effectiveGlassAlpha);

  ThemeData get themeData {
    final brightness = isLight ? Brightness.light : Brightness.dark;
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      primaryColor: accent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
        primary: accent,
        secondary: accentSecondary,
        surface: surfaceColor,
      ),
      fontFamily: GoogleFonts.inter().fontFamily,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pIdx = prefs.getInt(_kPreset);
      if (pIdx != null && pIdx >= 0 && pIdx < QuickThemePreset.values.length) {
        _preset = QuickThemePreset.values[pIdx];
      }
      final palIdx = prefs.getInt(_kPalette);
      if (palIdx != null && palIdx >= 0 && palIdx < AppPaletteMode.values.length) {
        _palette = AppPaletteMode.values[palIdx];
      }
      final sIdx = prefs.getInt(_kSurface);
      if (sIdx != null && sIdx >= 0 && sIdx < SurfaceStyle.values.length) {
        _surface = SurfaceStyle.values[sIdx];
      }
      final plIdx = prefs.getInt(_kPlayerTheme);
      if (plIdx != null && plIdx >= 0 && plIdx < PlayerThemeStyle.values.length) {
        _playerTheme = PlayerThemeStyle.values[plIdx];
      }
      final pbIdx = prefs.getInt(_kProgressBar);
      if (pbIdx != null && pbIdx >= 0 && pbIdx < ProgressBarStyle.values.length) {
        _progressBarStyle = ProgressBarStyle.values[pbIdx];
      }
      _glassOpacity = (prefs.getDouble(_kGlassOpacity) ?? 0.72).clamp(0.35, 0.95);
      _glassBlur = (prefs.getDouble(_kGlassBlur) ?? 24.0).clamp(0.0, 32.0);
      _customAccentValue = prefs.getInt(_kCustomAccent);
      _dialColumns = (prefs.getInt(_kDialColumns) ?? 3).clamp(2, 3);
      _showDialLabels = prefs.getBool(_kDialLabels) ?? true;
      _startTabIndex = (prefs.getInt(_kStartTab) ?? 0).clamp(0, 2);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveInt(String key, int val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, val);
    } catch (_) {}
  }

  Future<void> _saveDouble(String key, double val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(key, val);
    } catch (_) {}
  }

  Future<void> _saveBool(String key, bool val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, val);
    } catch (_) {}
  }

  void applyQuickPreset(QuickThemePreset preset) {
    _preset = preset;
    _customAccentValue = null;
    switch (preset) {
      case QuickThemePreset.defaultAura:
        _surface = SurfaceStyle.liquidGlass;
        _playerTheme = PlayerThemeStyle.appleMusic;
        _progressBarStyle = ProgressBarStyle.glow;
        _glassOpacity = 0.72;
        _glassBlur = 24.0;
        break;
      case QuickThemePreset.apple:
        _surface = SurfaceStyle.frost;
        _playerTheme = PlayerThemeStyle.appleMusic;
        _progressBarStyle = ProgressBarStyle.plain;
        _glassOpacity = 0.78;
        _glassBlur = 28.0;
        break;
      case QuickThemePreset.google:
        _surface = SurfaceStyle.solid;
        _playerTheme = PlayerThemeStyle.materialYou;
        _progressBarStyle = ProgressBarStyle.wave;
        _glassOpacity = 0.92;
        _glassBlur = 12.0;
        break;
    }
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) async {
      await prefs.setInt(_kPreset, _preset.index);
      await prefs.remove(_kCustomAccent);
      await prefs.setInt(_kSurface, _surface.index);
      await prefs.setInt(_kPlayerTheme, _playerTheme.index);
      await prefs.setInt(_kProgressBar, _progressBarStyle.index);
      await prefs.setDouble(_kGlassOpacity, _glassOpacity);
      await prefs.setDouble(_kGlassBlur, _glassBlur);
    }).catchError((_) {});
  }

  void setPalette(AppPaletteMode mode) {
    _palette = mode;
    notifyListeners();
    _saveInt(_kPalette, mode.index);
  }

  void setSurface(SurfaceStyle style) {
    _surface = style;
    notifyListeners();
    _saveInt(_kSurface, style.index);
  }

  void setPlayerTheme(PlayerThemeStyle style) {
    _playerTheme = style;
    notifyListeners();
    _saveInt(_kPlayerTheme, style.index);
  }

  void setProgressBarStyle(ProgressBarStyle style) {
    _progressBarStyle = style;
    notifyListeners();
    _saveInt(_kProgressBar, style.index);
  }

  void setGlassOpacity(double opacity) {
    _glassOpacity = opacity.clamp(0.35, 0.95);
    notifyListeners();
    _saveDouble(_kGlassOpacity, _glassOpacity);
  }

  void setGlassBlur(double blur) {
    _glassBlur = blur.clamp(0.0, 32.0);
    notifyListeners();
    _saveDouble(_kGlassBlur, _glassBlur);
  }

  void setCustomAccent(Color? color) {
    _customAccentValue = color?.toARGB32();
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) async {
      if (color == null) {
        await prefs.remove(_kCustomAccent);
      } else {
        await prefs.setInt(_kCustomAccent, color.toARGB32());
      }
    }).catchError((_) {});
  }

  void setDialColumns(int cols) {
    _dialColumns = cols.clamp(2, 3);
    notifyListeners();
    _saveInt(_kDialColumns, _dialColumns);
  }

  void setShowDialLabels(bool show) {
    _showDialLabels = show;
    notifyListeners();
    _saveBool(_kDialLabels, show);
  }

  void setStartTabIndex(int index) {
    _startTabIndex = index.clamp(0, 2);
    notifyListeners();
    _saveInt(_kStartTab, _startTabIndex);
  }
}
