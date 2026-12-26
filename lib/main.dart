import 'dart:async';

import 'package:audio_service/audio_service.dart' as audio;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'config/supabase_config.dart';
import 'services/audio_service.dart';

Future<void> _initializeSupabase() async {
  try {
    await Supabase.initialize(
      url: SupabaseConfig.projectUrl,
      publishableKey: SupabaseConfig.publishableKey,
    );
  } catch (error) {
    debugPrint('Supabase initialization failed: $error');
  }
}

Future<MusicPlayerService> _initializeServices() {
  unawaited(_initializeSupabase());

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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final audioServiceFuture = _initializeServices();
  runApp(
    PraiseTunesApp(
      audioServiceFuture: audioServiceFuture,
    ),
  );
}
