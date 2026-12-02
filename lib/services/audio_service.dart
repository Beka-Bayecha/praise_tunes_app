import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart' as audio;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/song.dart';
import 'audius_service.dart';

class MusicPlayerService extends ChangeNotifier {
  static const _crossfadeKey = 'praisetunes_crossfade_enabled';
  static const _autoplayKey = 'praisetunes_autoplay_enabled';
  static const _resumeKey = 'praisetunes_resume_enabled';
  static const _sessionKey = 'praisetunes_last_playback_session';
  static const _transitionDuration = Duration(seconds: 2);

  MusicPlayerService() {
    _settingsReady = _loadPlaybackSettings();

    _indexSubscription = player.currentIndexStream.listen((index) {
      final nextIndex = index ?? 0;
      if (nextIndex != currentIndex) _stopCrossfade();
      currentIndex = nextIndex;
      _scheduleSessionSave();
      notifyListeners();
    });

    _stateSubscription = player.playerStateStream.listen((_) {
      _scheduleSessionSave();
      notifyListeners();
    });

    _positionSubscription = player.positionStream.listen(_handlePosition);
  }

  late final Future<void> _settingsReady;

  final AndroidEqualizer equalizer = AndroidEqualizer();

  late final AudioPlayer player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
  );

  final AudiusService _audiusService = AudiusService();
  final List<Song> queue = [];

  late final StreamSubscription<int?> _indexSubscription;
  late final StreamSubscription<PlayerState> _stateSubscription;
  late final StreamSubscription<Duration> _positionSubscription;

  Timer? _crossfadeTimer;
  Timer? _sessionSaveTimer;
  DateTime? _crossfadeStartedAt;
  int? _crossfadeIndex;

  double _volumeBeforeCrossfade = 1;
  Future<void> _volumeUpdate = Future<void>.value();

  bool _crossfadeEnabled = false;
  bool _autoplayEnabled = true;
  bool _resumeEnabled = true;

  int currentIndex = 0;
  bool equalizerAvailable = true;

  Song? get currentSong => queue.isEmpty || currentIndex >= queue.length
      ? null
      : queue[currentIndex];

  static Future<void> clearSavedPlaybackSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
  }

  Future<AndroidEqualizerParameters> getEqualizerParameters() async {
    try {
      return await equalizer.parameters;
    } on PlatformException catch (error, stackTrace) {
      _markEqualizerUnavailable(error);
      Error.throwWithStackTrace(
        StateError('Equalizer effects are not supported by this device.'),
        stackTrace,
      );
    }
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    try {
      await equalizer.setEnabled(enabled);
    } on PlatformException catch (error, stackTrace) {
      _markEqualizerUnavailable(error);
      Error.throwWithStackTrace(
        StateError('Equalizer effects are not supported by this device.'),
        stackTrace,
      );
    }
  }

  Future<void> setEqualizerBandGain(
    AndroidEqualizerBand band,
    double gain,
  ) async {
    try {
      await band.setGain(gain);
    } on PlatformException catch (error, stackTrace) {
      _markEqualizerUnavailable(error);
      Error.throwWithStackTrace(
        StateError('Equalizer effects are not supported by this device.'),
        stackTrace,
      );
    }
  }

  void _markEqualizerUnavailable(PlatformException error) {
    if (!equalizerAvailable) return;

    equalizerAvailable = false;
    debugPrint('Android equalizer is unavailable: ${error.message}');
    notifyListeners();
  }

  Future<void> _loadPlaybackSettings() async {
    final preferences = await SharedPreferences.getInstance();

    _crossfadeEnabled = preferences.getBool(_crossfadeKey) ?? false;
    _autoplayEnabled = preferences.getBool(_autoplayKey) ?? true;
    _resumeEnabled = preferences.getBool(_resumeKey) ?? true;

    await player.setLoopMode(_autoplayEnabled ? LoopMode.all : LoopMode.off);
  }

  Future<void> configurePlayback({
    required bool crossfade,
    required bool autoplay,
    required bool resume,
  }) async {
    await _settingsReady;

    _crossfadeEnabled = crossfade;
    _autoplayEnabled = autoplay;
    _resumeEnabled = resume;

    await player.setLoopMode(autoplay ? LoopMode.all : LoopMode.off);

    if (!resume) {
      _sessionSaveTimer?.cancel();
      await clearSavedPlaybackSession();
    } else {
      _scheduleSessionSave();
    }

    if (!crossfade) _stopCrossfade();
  }

  bool _isPlayable(Song song) {
    return song.isLocal ||
        song.isSupabaseMusic ||
        song.isExternalMusic ||
        song.isAudiusMusic;
  }

  Future<bool> restoreLastSession(List<Song> library) async {
    await _settingsReady;

    if (!_resumeEnabled) return false;

    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_sessionKey);

    if (encoded == null) return false;

    final decoded = jsonDecode(encoded);

    if (decoded is! Map) {
      throw const FormatException('Saved playback session is invalid.');
    }

    final ids = (decoded['songIds'] as List?)?.whereType<String>().toList();

    if (ids == null || ids.isEmpty) return false;

    final songsById = {for (final song in library) song.id: song};

    final restoredQueue = ids
        .map((id) => songsById[id])
        .whereType<Song>()
        .where(_isPlayable)
        .toList();

    if (restoredQueue.isEmpty) return false;

    final currentSongId = decoded['currentSongId']?.toString();

    final selectedIndex = restoredQueue.indexWhere(
      (song) => song.id == currentSongId,
    );

    final index = selectedIndex < 0 ? 0 : selectedIndex;

    final savedPosition = decoded['positionMs'];

    final position = Duration(
      milliseconds: savedPosition is int && savedPosition > 0
          ? savedPosition
          : 0,
    );

    final sources = await Future.wait(restoredQueue.map(_audioSource));

    await player.setAudioSources(
      sources,
      initialIndex: index,
      initialPosition: position,
    );

    queue
      ..clear()
      ..addAll(restoredQueue);

    currentIndex = index;
    notifyListeners();

    if (decoded['wasPlaying'] == true) {
      unawaited(_startPlayback());
    }

    return true;
  }

  Future<void> playSongs(List<Song> songs, Song selected) async {
    await _settingsReady;
    _stopCrossfade();

    final playableSongs = songs.where(_isPlayable).toList();

    final selectedIndex = playableSongs.indexWhere(
      (song) => song.id == selected.id,
    );

    if (selectedIndex < 0) {
      throw StateError('This song does not have a playable audio source.');
    }

    final sources = await Future.wait(playableSongs.map(_audioSource));

    await player.setAudioSources(sources, initialIndex: selectedIndex);

    queue
      ..clear()
      ..addAll(playableSongs);

    currentIndex = selectedIndex;

    unawaited(_startPlayback());
    _scheduleSessionSave();
    notifyListeners();
  }

  Future<void> enqueue(Song song) async {
    await _settingsReady;

    if (!_isPlayable(song)) {
      throw StateError('This song does not have a playable audio source.');
    }

    if (queue.any((item) => item.id == song.id)) return;

    if (queue.isEmpty) {
      await playSongs([song], song);
      return;
    }

    final source = await _audioSource(song);

    await player.addAudioSource(source);

    queue.add(song);
    _scheduleSessionSave();
    notifyListeners();
  }

  Future<void> togglePlayback() async {
    if (!player.playing) {
      await _startPlayback();
      return;
    }

    await pause();
  }

  Future<void> pause() async {
    if (!player.playing) return;

    _stopCrossfade();

    try {
      await player.pause();
      await _saveSession();
    } on PlayerException catch (error) {
      debugPrint(
        'Could not pause playback '
        '(${error.code}): ${error.message}',
      );
    }
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= queue.length) return;

    _stopCrossfade();

    await player.seek(Duration.zero, index: index);
    unawaited(_startPlayback());
  }

  Future<void> skipToNext() async {
    _stopCrossfade();

    if (currentIndex + 1 < queue.length || _autoplayEnabled) {
      await player.seekToNext();
    }
  }

  Future<void> skipToPrevious() async {
    _stopCrossfade();

    if (currentIndex > 0) {
      await player.seekToPrevious();
    } else {
      await player.seek(Duration.zero);
    }
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= queue.length) return;

    _stopCrossfade();

    if (queue.length > 1) {
      await player.removeAudioSourceAt(index);
      queue.removeAt(index);
      currentIndex = player.currentIndex ?? 0;
    } else {
      await player.stop();
      queue.clear();
      currentIndex = 0;
    }

    _scheduleSessionSave();
    notifyListeners();
  }

  Future<void> moveInQueue(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= queue.length ||
        newIndex < 0 ||
        newIndex >= queue.length) {
      return;
    }

    _stopCrossfade();

    await player.moveAudioSource(oldIndex, newIndex);

    final song = queue.removeAt(oldIndex);
    queue.insert(newIndex, song);

    currentIndex = player.currentIndex ?? currentIndex;

    _scheduleSessionSave();
    notifyListeners();
  }

  void _handlePosition(Duration position) {
    _scheduleSessionSave();

    if (!_crossfadeEnabled ||
        !player.playing ||
        queue.length < 2 ||
        _crossfadeTimer != null) {
      return;
    }

    final duration = player.duration;

    if (duration == null ||
        duration - position > _transitionDuration ||
        position == Duration.zero ||
        (currentIndex == queue.length - 1 && !_autoplayEnabled)) {
      return;
    }

    _startCrossfade();
  }

  void _startCrossfade() {
    _crossfadeIndex = currentIndex;
    _crossfadeStartedAt = DateTime.now();
    _volumeBeforeCrossfade = player.volume;

    _crossfadeTimer = Timer.periodic(const Duration(milliseconds: 80), (timer) {
      final startedAt = _crossfadeStartedAt;

      if (startedAt == null ||
          _crossfadeIndex != currentIndex ||
          !player.playing) {
        _stopCrossfade();
        return;
      }

      final elapsed = DateTime.now().difference(startedAt);

      final progress =
          (elapsed.inMilliseconds / _transitionDuration.inMilliseconds).clamp(
            0.0,
            1.0,
          );

      final volume = _volumeBeforeCrossfade * (1 - progress);

      _volumeUpdate = _volumeUpdate
          .then((_) => player.setVolume(volume))
          .catchError((Object error) {
            debugPrint('Could not fade audio volume: $error');
          });

      if (progress >= 1) {
        timer.cancel();
        _crossfadeTimer = null;
        unawaited(_finishCrossfade(_crossfadeIndex!));
      }
    });
  }

  Future<void> _finishCrossfade(int index) async {
    await _volumeUpdate;

    if (index != currentIndex) return;

    await skipToNext();
    await player.setVolume(_volumeBeforeCrossfade);

    _crossfadeIndex = null;
    _crossfadeStartedAt = null;
  }

  void _stopCrossfade() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;

    final shouldRestore = _crossfadeStartedAt != null;

    _crossfadeIndex = null;
    _crossfadeStartedAt = null;

    if (shouldRestore) {
      _volumeUpdate = _volumeUpdate
          .then((_) => player.setVolume(_volumeBeforeCrossfade))
          .catchError((Object error) {
            debugPrint('Could not restore audio volume: $error');
          });
    }
  }

  void _scheduleSessionSave() {
    if (!_resumeEnabled || queue.isEmpty || _sessionSaveTimer != null) {
      return;
    }

    _sessionSaveTimer = Timer(const Duration(seconds: 2), () {
      _sessionSaveTimer = null;
      unawaited(_saveSession());
    });
  }

  Future<void> _saveSession() async {
    if (!_resumeEnabled || queue.isEmpty) return;

    final session = jsonEncode({
      'songIds': queue.map((song) => song.id).toList(),
      'currentSongId': currentSong?.id,
      'positionMs': player.position.inMilliseconds,
      'wasPlaying': player.playing,
    });

    try {
      final preferences = await SharedPreferences.getInstance();

      if (!await preferences.setString(_sessionKey, session)) {
        throw StateError('Playback session could not be saved.');
      }
    } catch (error) {
      debugPrint('Could not save playback session: $error');
    }
  }

  Future<void> _startPlayback() async {
    try {
      await player.play();
    } on PlayerException catch (error) {
      debugPrint('Playback failed (${error.code}): ${error.message}');
    } on PlayerInterruptedException {
      // Replaced playback is expected when changing tracks quickly.
    }
  }

  Future<AudioSource> _audioSource(Song song) async {
    late final Uri uri;

    if (song.isLocal) {
      final path = song.path!;

      uri = path.startsWith('content://') || path.startsWith('file://')
          ? Uri.parse(path)
          : Uri.file(path);
    } else if (song.isSupabaseMusic) {
      final signedUrl = await Supabase.instance.client.storage
          .from('music')
          .createSignedUrl(song.audioPath!, 86400);

      uri = Uri.parse(signedUrl);
    } else if (song.isAudiusMusic) {
      final streamUrl = await _audiusService.getStreamUrl(
        song.audiusTrackId!,
        fallbackUrl: song.audiusStreamUrl,
      );

      uri = Uri.parse(streamUrl);
    } else if (song.isExternalMusic) {
      uri = Uri.parse(song.externalAudioUrl!);

      if (uri.scheme != 'https') {
        throw StateError('External music must use a secure HTTPS URL.');
      }
    } else {
      throw StateError('This song has no playable audio source.');
    }

    return AudioSource.uri(
      uri,
      tag: audio.MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.category,
      ),
    );
  }

  @override
  void dispose() {
    _sessionSaveTimer?.cancel();
    _crossfadeTimer?.cancel();

    if (_resumeEnabled) {
      unawaited(_saveSession());
    }

    unawaited(_indexSubscription.cancel());
    unawaited(_stateSubscription.cancel());
    unawaited(_positionSubscription.cancel());
    _audiusService.dispose();
    unawaited(player.dispose());

    super.dispose();
  }
}
