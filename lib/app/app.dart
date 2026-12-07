import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'localized_text.dart' hide Text;
import 'theme.dart';
import '../screens/home_screen.dart';
import '../services/audio_service.dart';
import '../widgets/startup_splash.dart';

class PraiseTunesApp extends StatefulWidget {
  const PraiseTunesApp({
    this.audioService,
    this.audioServiceFuture,
    this.splashController,
    super.key,
  });

  final MusicPlayerService? audioService;
  final Future<MusicPlayerService>? audioServiceFuture;

  /// Pre-built WebViewController from [StartupSplash.prepare], already loading
  /// the animated SVG before [runApp] was called.
  final WebViewController? splashController;

  @override
  State<PraiseTunesApp> createState() => _PraiseTunesAppState();
}

class _PraiseTunesAppState extends State<PraiseTunesApp> {
  late final AppAppearance _appearance;
  late final Future<MusicPlayerService?> _audioServiceFuture;
  bool _startupSplashDismissed = false;

  @override
  void initState() {
    super.initState();
    _appearance = AppAppearance();
    _audioServiceFuture =
        widget.audioServiceFuture ?? Future.value(widget.audioService);
    unawaited(_appearance.load());
  }

  @override
  void dispose() {
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<MusicPlayerService?>(
    future: _audioServiceFuture,
    builder: (context, audioSnapshot) => AnimatedBuilder(
      animation: _appearance,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Melos',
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
                      : const [Color(0x9914142B), Color(0xAA14142B)],
                ),
              ),
            ),
            AppLanguageScope(
              language: _appearance.language,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: !_appearance.animationsEnabled),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            if (!_startupSplashDismissed)
              MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: !_appearance.animationsEnabled),
                child: StartupSplash(
                  key: const ValueKey('startup-splash'),
                  prebuiltController: widget.splashController,
                  canDismiss:
                      audioSnapshot.connectionState == ConnectionState.done,
                  onDismissed: _dismissStartupSplash,
                ),
              ),
          ],
        ),
        home: _buildHome(audioSnapshot),
      ),
    ),
  );

  Widget _buildHome(AsyncSnapshot<MusicPlayerService?> audioSnapshot) {
    if (audioSnapshot.hasError) {
      return _StartupFailureScreen(error: audioSnapshot.error!);
    }
    if (audioSnapshot.connectionState != ConnectionState.done) {
      return const ColoredBox(color: Color(0xFF14142B));
    }
    return HomeScreen(
      appearance: _appearance,
      audioService: audioSnapshot.data ?? widget.audioService,
    );
  }

  void _dismissStartupSplash() {
    if (mounted) setState(() => _startupSplashDismissed = true);
  }
}

class _StartupFailureScreen extends StatelessWidget {
  const _StartupFailureScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF14142B),
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Melos could not start',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(error.toString(), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}
