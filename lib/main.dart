import 'package:audio_service/audio_service.dart' as audio;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'config/supabase_config.dart';
import 'services/audio_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    publishableKey: SupabaseConfig.publishableKey,
  );

  late final MusicPlayerService audioService;
  await audio.AudioService.init<MusicPlayerService>(
    builder: () {
      audioService = MusicPlayerService();
      return audioService;
    },
    config: const audio.AudioServiceConfig(
      androidNotificationChannelId: 'com.praisetunes.app.playback',
      androidNotificationChannelName: 'PraiseTunes playback',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_notification_music',
      notificationColor: Color(0xFF050A28),
      artDownscaleWidth: 512,
      artDownscaleHeight: 512,
    ),
  );

  runApp(PraiseTunesApp(audioService: audioService));
}
