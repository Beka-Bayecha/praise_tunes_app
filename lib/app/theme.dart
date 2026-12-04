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
  static Color background = const Color(0xFF07111F);
  static Color surface = const Color(0xFF111E2E);
  static Color primary = const Color(0xFF48B8FF);
  static Color gold = const Color(0xFF9AD9FF);
  static bool isLightMode = false;
  static bool animationsEnabled = true;
  static Color get textPrimary =>
      isLightMode ? const Color(0xFF152238) : Colors.white;
  static Color get textSecondary =>
      isLightMode ? const Color(0xFF53627A) : Colors.white70;
  static Color get textMuted =>
      isLightMode ? const Color(0xFF68768B) : Colors.white54;
  static List<Color> backgroundGradient = const [
    Color(0xFF07111F),
    Color(0xFF0A1729),
    Color(0xFF101A2D),
  ];

  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
      surface: surface,
    ).copyWith(primary: primary, secondary: gold, surface: surface),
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
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      surface: surface,
    ).copyWith(primary: primary, secondary: gold, surface: surface),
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
      name: 'PraiseTunes',
      background: Color(0xFF050A28),
      surface: Color(0xFF101A46),
      accent: Color(0xFF00BFFF),
      highlight: Color(0xFFFFC942),
      gradient: [Color(0xFF050A28), Color(0xFF0A1B58), Color(0xFF123A82)],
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
        ? const Color(0xFFF2F6FC)
        : albumColor == null
        ? _preset.background
        : Color.lerp(_preset.background, albumColor, 0.1)!;
    AppTheme.surface = _isLightMode
        ? const Color(0xFFFFFFFF)
        : albumColor == null
        ? _preset.surface
        : Color.lerp(_preset.surface, albumColor, 0.09)!;
    AppTheme.primary = accent;
    AppTheme.gold = _isLightMode
        ? const Color(0xFF8A6100)
        : _preset.highlight ?? Color.lerp(accent, Colors.white, 0.4) ?? accent;
    AppTheme.backgroundGradient = _isLightMode
        ? [
            const Color(0xFFF8FAFE),
            Color.lerp(const Color(0xFFE9F1FC), accent, 0.035)!,
            const Color(0xFFF2F6FC),
          ]
        : albumColor == null
        ? _preset.gradient
        : _preset.gradient
              .map((color) => Color.lerp(color, albumColor, 0.13)!)
              .toList(growable: false);
  }
}
