import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    publishableKey: SupabaseConfig.publishableKey,
  );

  // Initialize background audio
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.praisetunes.app.playback',
    androidNotificationChannelName: 'PraiseTunes playback',
    androidNotificationOngoing: true,
  );

  runApp(const PraiseTunesApp());
}
