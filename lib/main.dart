import 'dart:async';

import 'package:audio_service/audio_service.dart' as audio;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app/app.dart';
import 'config/supabase_config.dart';
import 'services/audio_service.dart';
import 'widgets/startup_splash.dart';

Future<MusicPlayerService> _initializeServices() async {
  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    publishableKey: SupabaseConfig.publishableKey,
  );

  return audio.AudioService.init<MusicPlayerService>(
    builder: MusicPlayerService.new,
    config: const audio.AudioServiceConfig(
      androidNotificationChannelId: 'com.praisetunes.app.playback',
      androidNotificationChannelName: 'Melos playback',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_notification_music',
      notificationColor: Color(0xFF14142B),
      artDownscaleWidth: 512,
      artDownscaleHeight: 512,
    ),
  );
}

Future<MusicPlayerService> _initializeServicesAfterFirstFrame() {
  final serviceCompleter = Completer<MusicPlayerService>();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initializeServices().then(
      serviceCompleter.complete,
      onError: (Object error, StackTrace stackTrace) {
        serviceCompleter.completeError(error, stackTrace);
      },
    );
  });
  return serviceCompleter.future;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preload the SVG and start the WebView rendering BEFORE runApp so the
  // animated splash is already painting by the time Flutter draws frame 1.
  // Both calls are fire-and-forget safe — errors are swallowed and the
  // widget falls back gracefully.
  WebViewController? splashController;
  try {
    await StartupSplash.preloadSvg();
    splashController = await StartupSplash.prepare();
  } catch (_) {
    // StartupSplash handles missing controller with a solid-color fallback.
  }

  runApp(
    PraiseTunesApp(
      splashController: splashController,
      audioServiceFuture: _initializeServicesAfterFirstFrame(),
    ),
  );
}
