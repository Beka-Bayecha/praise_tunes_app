import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'localized_text.dart' hide Text;
import 'theme.dart';
import '../screens/home_screen.dart';
import '../services/audio_service.dart';
import '../widgets/startup_splash.dart';

class PraiseTunesApp extends StatefulWidget {
  const PraiseTunesApp({this.audioService, super.key});

  final MusicPlayerService? audioService;

  @override
  State<PraiseTunesApp> createState() => _PraiseTunesAppState();
}

class _PraiseTunesAppState extends State<PraiseTunesApp> {
  late final AppAppearance _appearance;

  @override
  void initState() {
    super.initState();
    _appearance = AppAppearance();
    unawaited(_appearance.load());
  }

  @override
  void dispose() {
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _appearance,
    builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PraiseTunes',
      locale: _appearance.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('am'),
        Locale('es'),
        Locale('fr'),
        Locale('ar'),
        Locale('hi'),
        Locale('pt'),
        Locale('zh'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _appearance.themeMode,
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppTheme.backgroundGradient,
              ),
            ),
          ),
          if (_appearance.wallpaperPath case final wallpaperPath?)
            Image.file(
              File(wallpaperPath),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppTheme.isLightMode
                    ? const [Color(0x08FFFFFF), Color(0x18FFFFFF)]
                    : const [Color(0x99050910), Color(0xAA050910)],
              ),
            ),
          ),
          AppLanguageScope(
            language: _appearance.language,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: !_appearance.animationsEnabled),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: !_appearance.animationsEnabled),
            child: const StartupSplash(key: ValueKey('startup-splash')),
          ),
        ],
      ),
      home: HomeScreen(
        appearance: _appearance,
        audioService: widget.audioService,
      ),
    ),
  );
}
