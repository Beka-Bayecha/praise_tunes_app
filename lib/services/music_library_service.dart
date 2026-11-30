import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

class MusicLibraryService {
  static const _channel = MethodChannel('com.praisetunes.app/music_library');

  static bool get supportsAutomaticDeviceScan => Platform.isAndroid;

  static Future<List<Song>> scanDeviceMusic() async {
    if (!supportsAutomaticDeviceScan) return [];
    final rows = await _channel.invokeListMethod<dynamic>('scanDeviceMusic');
    return (rows ?? const []).whereType<Map>().map(Song.fromJson).toList();
  }

  static Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openAppSettings');
  }

  static Future<List<Map<String, String>>> pickMusic() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isEmpty) return [];

    final appDirectory = await getApplicationDocumentsDirectory();

    final musicDirectory = Directory('${appDirectory.path}/PraiseTunes/Music');

    if (!await musicDirectory.exists()) {
      await musicDirectory.create(recursive: true);
    }

    final savedFiles = <Map<String, String>>[];

    for (final file in files) {
      if (file.path == null) continue;

      final fileName = '${DateTime.now().microsecondsSinceEpoch}_${file.name}';

      final destination = File('${musicDirectory.path}/$fileName');

      await File(file.path!).copy(destination.path);

      savedFiles.add({'name': file.name, 'path': destination.path});
    }

    return savedFiles;
  }
}
