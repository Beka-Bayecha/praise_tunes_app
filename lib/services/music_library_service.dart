import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

class MusicLibraryService {
  static const _channel = MethodChannel('com.praisetunes.app/music_library');

  static bool get supportsAutomaticDeviceScan => Platform.isAndroid;

  static bool isManagedMusicPath(String? path) {
    if (path == null || path.startsWith('content://')) return false;
    return RegExp(
      r'(?:^|[\\/])PraiseTunes[\\/]Music[\\/]',
      caseSensitive: false,
    ).hasMatch(path);
  }

  static Future<bool> ownsManagedMusicPath(String? path) async {
    if (!isManagedMusicPath(path)) return false;
    final documents = await getApplicationDocumentsDirectory();
    final root = Directory(
      '${documents.path}${Platform.pathSeparator}PraiseTunes${Platform.pathSeparator}Music',
    ).absolute.path;
    final filePath = File(path!).absolute.path;
    final comparisonRoot = Platform.isWindows ? root.toLowerCase() : root;
    final comparisonPath = Platform.isWindows
        ? filePath.toLowerCase()
        : filePath;
    return comparisonPath.startsWith(
      '$comparisonRoot${Platform.pathSeparator}',
    );
  }

  static Future<void> setAsRingtone(String path) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError(
        'Setting a ringtone is only available on Android.',
      );
    }
    await _channel.invokeMethod<void>('setAsRingtone', {'path': path});
  }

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
