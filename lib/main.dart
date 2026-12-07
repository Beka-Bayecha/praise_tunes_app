import 'dart:async';

import 'package:audio_service/audio_service.dart' as audio;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  try {
    await StartupSplash.preloadSvg();
  } catch (_) {
    // StartupSplash will fall back cleanly if SVG preloading fails.
  }
  runApp(
    PraiseTunesApp(
      audioServiceFuture: _initializeServicesAfterFirstFrame(),
    ),
  );
}
