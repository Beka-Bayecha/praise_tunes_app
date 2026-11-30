import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.praisetunes.app.playback',
    androidNotificationChannelName: 'PraiseTunes playback',
    androidNotificationOngoing: true,
  );
  runApp(const PraiseTunesApp());
}
