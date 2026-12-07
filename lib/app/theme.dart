import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppearancePreset {
  const AppearancePreset({
    required this.id,
    required this.name,
    required this.background,
    required this.surface,
    required this.accent,
    required this.gradient,
    this.highlight,
  });

  final String id;
  final String name;
  final Color background;
  final Color surface;
  final Color accent;
  final List<Color> gradient;
  final Color? highlight;
}

class AppTheme {
  static const midnight = Color(0xFF14142B);
  static const cream = Color(0xFFF6F1E7);
  static const coral = Color(0xFFFF6B4A);
  static Color background = midnight;
  static Color surface = const Color(0xFF202039);
  static Color primary = coral;
  static Color gold = cream;
  static bool isLightMode = false;
  static bool animationsEnabled = true;
  static Color get textPrimary => isLightMode ? midnight : cream;
  static Color get textSecondary =>
      isLightMode ? const Color(0xFF625D58) : cream.withValues(alpha: 0.7);
  static Color get textMuted =>
      isLightMode ? const Color(0xFF79736D) : cream.withValues(alpha: 0.54);
  static List<Color> backgroundGradient = const [
    midnight,
    Color(0xFF1E1D35),
    Color(0xFF292238),
  ];

  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
          surface: surface,
        ).copyWith(
          primary: primary,
          onPrimary: midnight,
          secondary: gold,
          surface: surface,
          onSurface: textPrimary,
        ),
    textTheme: ThemeData.dark().textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: primary.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : Colors.white54,
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
  );

  static ThemeData get lightTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          surface: surface,
        ).copyWith(
          primary: primary,
          onPrimary: midnight,
          secondary: gold,
          surface: surface,
          onSurface: textPrimary,
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: primary.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? textPrimary
              : textMuted,
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
  );
}

class AppAppearance extends ChangeNotifier {
  static const _presetKey = 'praisetunes_background_preset';
  static const _followAlbumColorsKey = 'praisetunes_follow_album_colors';
  static const _wallpaperKey = 'praisetunes_background_wallpaper';
  static const _animationsKey = 'praisetunes_animations_enabled';
  static const _languageKey = 'praisetunes_language';
  static const _lightModeKey = 'praisetunes_light_mode';

  static const presets = [
    AppearancePreset(
      id: 'praisetunes',
      name: 'Melos',
      background: AppTheme.midnight,
      surface: Color(0xFF202039),
      accent: AppTheme.coral,
      highlight: AppTheme.cream,
      gradient: [AppTheme.midnight, Color(0xFF1E1D35), Color(0xFF292238)],
    ),
    AppearancePreset(
      id: 'ocean',
      name: 'Ocean glow',
      background: Color(0xFF07111F),
      surface: Color(0xFF111E2E),
      accent: Color(0xFF48B8FF),
      gradient: [Color(0xFF07111F), Color(0xFF0A1729), Color(0xFF101A2D)],
    ),
    AppearancePreset(
      id: 'midnight',
      name: 'Midnight blue',
      background: Color(0xFF090B17),
      surface: Color(0xFF171A2B),
      accent: Color(0xFF8293FF),
      gradient: [Color(0xFF090B17), Color(0xFF101529), Color(0xFF191B31)],
    ),
    AppearancePreset(
      id: 'aurora',
      name: 'Aurora',
      background: Color(0xFF071512),
      surface: Color(0xFF12241F),
      accent: Color(0xFF65E0C0),
      gradient: [Color(0xFF071512), Color(0xFF10241F), Color(0xFF182A35)],
    ),
    AppearancePreset(
      id: 'graphite',
      name: 'Graphite',
      background: Color(0xFF0D0E13),
      surface: Color(0xFF1A1D25),
      accent: Color(0xFF9BC8FF),
      gradient: [Color(0xFF0D0E13), Color(0xFF171B24), Color(0xFF20232D)],
    ),
  ];

  AppearancePreset _preset = presets.first;
  bool _followAlbumColors = true;
  Color? _albumColor;
  String? _wallpaperPath;
  bool _animationsEnabled = true;
  bool _isLightMode = false;
  String _language = 'English';

  AppearancePreset get preset => _preset;
  bool get followAlbumColors => _followAlbumColors;
  String? get wallpaperPath => _wallpaperPath;
  bool get animationsEnabled => _animationsEnabled;
  bool get isLightMode => _isLightMode;
  ThemeMode get themeMode => _isLightMode ? ThemeMode.light : ThemeMode.dark;
  String get language => _language;
  Locale get locale => switch (_language) {
    'Afaan Oromo' => const Locale('en'),
    'Amharic' => const Locale('am'),
    'Español' => const Locale('es'),
    'Français' => const Locale('fr'),
    'العربية' => const Locale('ar'),
    'हिन्दी' => const Locale('hi'),
    'Português' => const Locale('pt'),
    '中文' => const Locale('zh'),
    _ => const Locale('en'),
  };
  Color get activeAccent =>
      _followAlbumColors ? (_albumColor ?? _preset.accent) : _preset.accent;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final savedPreset = preferences.getString(_presetKey);
    _preset = presets.firstWhere(
      (preset) => preset.id == savedPreset,
      orElse: () => presets.first,
    );
    _followAlbumColors = preferences.getBool(_followAlbumColorsKey) ?? true;
    final savedWallpaper = preferences.getString(_wallpaperKey);
    if (savedWallpaper != null && await File(savedWallpaper).exists()) {
      _wallpaperPath = savedWallpaper;
    }
    _animationsEnabled = preferences.getBool(_animationsKey) ?? true;
    _isLightMode = preferences.getBool(_lightModeKey) ?? false;
    _language = preferences.getString(_languageKey) ?? 'English';
    AppTheme.animationsEnabled = _animationsEnabled;
    _applyPalette();
    notifyListeners();
  }

  Future<void> selectPreset(String id) async {
    _preset = presets.firstWhere((preset) => preset.id == id);
    _applyPalette();
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(_presetKey, id)) {
      throw StateError('Could not save the selected background.');
    }
  }

  Future<void> setFollowAlbumColors(bool value) async {
    _followAlbumColors = value;
    _applyPalette();
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_followAlbumColorsKey, value)) {
      throw StateError('Could not save the album color setting.');
    }
  }

  Future<void> setWallpaperPath(String? path) async {
    _wallpaperPath = path;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    final saved = path == null
        ? await preferences.remove(_wallpaperKey)
        : await preferences.setString(_wallpaperKey, path);
    if (!saved) throw StateError('Could not save the selected wallpaper.');
  }

  Future<void> setAnimationsEnabled(bool value) async {
    _animationsEnabled = value;
    AppTheme.animationsEnabled = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_animationsKey, value)) {
      throw StateError('Could not save the animation setting.');
    }
  }

  Future<void> setLightMode(bool value) async {
    _isLightMode = value;
    _applyPalette();
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_lightModeKey, value)) {
      throw StateError('Could not save the light mode setting.');
    }
  }

  Future<void> setLanguage(String value) async {
    _language = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(_languageKey, value)) {
      throw StateError('Could not save the language setting.');
    }
  }

  void setCurrentAlbumColor(String? hexColor) {
    Color? color;
    if (hexColor != null && hexColor.isNotEmpty) {
      try {
        color = Color(int.parse(hexColor.replaceFirst('#', ''), radix: 16))
            .withValues(alpha: 1);
      } on FormatException {
        color = null;
      }
    }
    if (_albumColor == color) return;
    _albumColor = color;
    _applyPalette();
    notifyListeners();
  }

  void _applyPalette() {
    final accent = activeAccent;
    final albumColor = _followAlbumColors ? _albumColor : null;
    AppTheme.isLightMode = _isLightMode;
    AppTheme.background = _isLightMode
        ? AppTheme.cream
        : albumColor == null
        ? _preset.background
        : Color.lerp(_preset.background, albumColor, 0.1)!;
    AppTheme.surface = _isLightMode
        ? const Color(0xFFFFFCF6)
        : albumColor == null
        ? _preset.surface
        : Color.lerp(_preset.surface, albumColor, 0.09)!;
    AppTheme.primary = accent;
    AppTheme.gold = _isLightMode
        ? const Color(0xFFB63F26)
        : _preset.highlight ??
              Color.lerp(accent, AppTheme.cream, 0.4) ??
              accent;
    AppTheme.backgroundGradient = _isLightMode
        ? [
            AppTheme.cream,
            Color.lerp(const Color(0xFFFFFCF6), accent, 0.035)!,
            AppTheme.cream,
          ]
        : albumColor == null
        ? _preset.gradient
        : _preset.gradient
              .map((color) => Color.lerp(color, albumColor, 0.13)!)
              .toList(growable: false);
  }
}
