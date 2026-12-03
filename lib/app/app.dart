import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'localized_text.dart' hide Text;
import 'theme.dart';
import '../screens/home_screen.dart';
import '../services/audio_service.dart';

class PraiseTunesApp extends StatefulWidget {
  const PraiseTunesApp({this.audioService, super.key});

  final MusicPlayerService? audioService;

  @override
  State<PraiseTunesApp> createState() => _PraiseTunesAppState();
}

class _PraiseTunesAppState extends State<PraiseTunesApp> {
  late final AppAppearance _appearance;
  Timer? _launchTimer;
  bool _showLaunchScreen = true;

  @override
  void initState() {
    super.initState();
    _appearance = AppAppearance();
    unawaited(_appearance.load());
    _launchTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _showLaunchScreen = false);
    });
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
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
      supportedLocales: const [Locale('en'), Locale('am')],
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
        ],
      ),
      home: _showLaunchScreen
          ? const _LaunchSplashScreen()
          : HomeScreen(
              appearance: _appearance,
              audioService: widget.audioService,
            ),
    ),
  );
}

class _LaunchSplashScreen extends StatefulWidget {
  const _LaunchSplashScreen();

  @override
  State<_LaunchSplashScreen> createState() => _LaunchSplashScreenState();
}

class _LaunchSplashScreenState extends State<_LaunchSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF010000),
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF010000), Color(0xFF010000), Color(0xFF010000)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  final pulse = Curves.easeInOut.transform(
                    _pulseController.value,
                  );
                  return Transform.scale(
                    key: const ValueKey('launch-icon'),
                    scale: 0.96 + pulse * 0.04,
                    child: Container(
                      width: 144,
                      height: 144,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00BFFF)
                                .withValues(alpha: 0.2 + pulse * 0.24),
                            blurRadius: 28 + pulse * 16,
                            spreadRadius: 2 + pulse * 3,
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/praisetunes_app_icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 26),
              const Text(
                'PraiseTunes',
                style: TextStyle(
                  color: Color(0xFFFFC942),
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Music for every moment',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
