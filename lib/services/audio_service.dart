import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart' as audio;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/song.dart';

class MusicPlayerService extends audio.BaseAudioHandler
    with audio.QueueHandler, audio.SeekHandler, ChangeNotifier {
  static const _crossfadeKey = 'praisetunes_crossfade_enabled';
  static const _autoplayKey = 'praisetunes_autoplay_enabled';
  static const _resumeKey = 'praisetunes_resume_enabled';
  static const _sessionKey = 'praisetunes_last_playback_session';
  static const _recentlyPlayedKey = 'praisetunes_recently_played_song_ids';
  static const _equalizerSettingsKey = 'praisetunes_equalizer_settings';
  static const _transitionDuration = Duration(seconds: 2);
  static const _maximumRecentlyPlayed = 20;

  MusicPlayerService() {
    _settingsReady = _loadPlaybackSettings();

    _indexSubscription = player.currentIndexStream.listen((index) {
      if (_queueMutationInProgress) return;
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
    _durationSubscription = player.durationStream.listen((_) {
      _publishNotificationState();
    });
    _errorSubscription = player.errorStream.listen(_reportPlaybackError);
    _shuffleSubscription = player.shuffleModeEnabledStream.listen((_) {
      _publishNotificationState();
    });
    _repeatSubscription = player.loopModeStream.listen((_) {
      _publishNotificationState();
    });
  }

  late final Future<void> _settingsReady;

  final AndroidEqualizer equalizer = AndroidEqualizer();

  late final AudioPlayer player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
  );

  final List<Song> songQueue = [];

  late final StreamSubscription<int?> _indexSubscription;
  late final StreamSubscription<PlayerState> _stateSubscription;
  late final StreamSubscription<Duration> _positionSubscription;
  late final StreamSubscription<Duration?> _durationSubscription;
  late final StreamSubscription<PlayerException> _errorSubscription;
  late final StreamSubscription<bool> _shuffleSubscription;
  late final StreamSubscription<LoopMode> _repeatSubscription;

  Timer? _crossfadeTimer;
  Timer? _sessionSaveTimer;
  DateTime? _crossfadeStartedAt;
  int? _crossfadeIndex;
  int _playbackRequestGeneration = 0;
  int _pendingPlaybackLoads = 0;
  String? _lastTrackedSongId;
  Future<void> _equalizerSettingsSaveQueue = Future<void>.value();
  Future<void> _recentlyPlayedSaveQueue = Future<void>.value();

  double _volumeBeforeCrossfade = 1;
  Future<void> _volumeUpdate = Future<void>.value();

  bool _crossfadeEnabled = false;
  bool _autoplayEnabled = true;
  bool _resumeEnabled = true;
  bool _disposed = false;
  bool _queuePreparationInProgress = false;
  bool _queueMutationInProgress = false;
  String? _playbackError;
  String equalizerPreset = 'Custom';
  bool hasSavedEqualizerSettings = false;
  final List<String> recentlyPlayedIds = [];
  List<audio.MediaItem> _publishedQueue = const [];
  audio.MediaItem? _publishedMediaItem;

  int currentIndex = 0;
  bool equalizerAvailable = true;

  String? takePlaybackError() {
    final error = _playbackError;
    _playbackError = null;
    return error;
  }

  Song? get currentSong => songQueue.isEmpty || currentIndex >= songQueue.length
      ? null
      : songQueue[currentIndex];

  @override
  void notifyListeners() {
    if (_disposed || _queueMutationInProgress) return;
    _publishNotificationState();
    super.notifyListeners();
  }

  void _publishNotificationState() {
    if (_disposed || _queueMutationInProgress) return;
    final items = songQueue.map(_mediaItemForSong).toList();
    if (!listEquals(items, _publishedQueue)) {
      _publishedQueue = items;
      queue.add(items);
    }

    final current = currentSong;
    if (current == null) {
      _lastTrackedSongId = null;
      if (_publishedMediaItem != null) {
        _publishedMediaItem = null;
        mediaItem.add(null);
      }
    } else {
      if (_lastTrackedSongId != current.id) {
        _lastTrackedSongId = current.id;
        unawaited(_recordRecentlyPlayed(current));
      }
      final item = _mediaItemForSong(current, duration: player.duration);
      if (item != _publishedMediaItem) {
        _publishedMediaItem = item;
        mediaItem.add(item);
      }
    }

    final shuffleControl = audio.MediaControl.custom(
      androidIcon: 'drawable/ic_notification_shuffle',
      label: 'Shuffle',
      name: 'toggleShuffle',
    );
    final playControl = player.playing
        ? audio.MediaControl.pause
        : audio.MediaControl.play;
    final repeatControl = audio.MediaControl.custom(
      androidIcon: 'drawable/ic_notification_repeat',
      label: switch (player.loopMode) {
        LoopMode.off => 'Repeat off',
        LoopMode.one => 'Repeat one',
        LoopMode.all => 'Repeat all',
      },
      name: 'cycleRepeatMode',
    );
    final controls = [
      shuffleControl,
      if (songQueue.length > 1) audio.MediaControl.skipToPrevious,
      playControl,
      if (songQueue.length > 1) audio.MediaControl.skipToNext,
      repeatControl,
    ];

    playbackState.add(
      audio.PlaybackState(
        controls: controls,
        androidCompactActionIndices: [
          controls.indexOf(shuffleControl),
          controls.indexOf(playControl),
          controls.indexOf(repeatControl),
        ],
        systemActions: {
          audio.MediaAction.seek,
          audio.MediaAction.seekForward,
          audio.MediaAction.seekBackward,
        },
        processingState: switch (player.processingState) {
          ProcessingState.idle => audio.AudioProcessingState.idle,
          ProcessingState.loading => audio.AudioProcessingState.loading,
          ProcessingState.buffering => audio.AudioProcessingState.buffering,
          ProcessingState.ready => audio.AudioProcessingState.ready,
          ProcessingState.completed => audio.AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        updateTime: DateTime.now(),
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        repeatMode: switch (player.loopMode) {
          LoopMode.off => audio.AudioServiceRepeatMode.none,
          LoopMode.one => audio.AudioServiceRepeatMode.one,
          LoopMode.all => audio.AudioServiceRepeatMode.all,
        },
        shuffleMode: player.shuffleModeEnabled
            ? audio.AudioServiceShuffleMode.all
            : audio.AudioServiceShuffleMode.none,
        queueIndex: songQueue.isEmpty ? null : currentIndex,
      ),
    );
  }

  audio.MediaItem _mediaItemForSong(Song song, {Duration? duration}) =>
      audio.MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album ?? song.category,
        duration: duration,
        artUri: _artworkUri(song),
      );

  Uri? _artworkUri(Song song) {
    final artworkUrl = song.artworkUrl;
    if (artworkUrl != null && artworkUrl.isNotEmpty) {
      return Uri.tryParse(artworkUrl);
    }
    final artworkPath = song.artworkPath;
    if (artworkPath == null || artworkPath.isEmpty) return null;
    if (artworkPath.startsWith('content://') ||
        artworkPath.startsWith('file://')) {
      return Uri.tryParse(artworkPath);
    }
    return Uri.file(artworkPath);
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> stop() async {
    _stopCrossfade();
    await player.stop();
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToQueueItem(int index) => playAt(index);

  @override
  Future<void> setRepeatMode(audio.AudioServiceRepeatMode repeatMode) async {
    await player.setLoopMode(switch (repeatMode) {
      audio.AudioServiceRepeatMode.none => LoopMode.off,
      audio.AudioServiceRepeatMode.one => LoopMode.one,
      audio.AudioServiceRepeatMode.all ||
      audio.AudioServiceRepeatMode.group => LoopMode.all,
    });
    _publishNotificationState();
  }

  @override
  Future<void> setShuffleMode(audio.AudioServiceShuffleMode shuffleMode) async {
    await player.setShuffleModeEnabled(
      shuffleMode != audio.AudioServiceShuffleMode.none,
    );
    _publishNotificationState();
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    switch (name) {
      case 'toggleShuffle':
        await toggleShuffle();
      case 'cycleRepeatMode':
        await cycleRepeatMode();
    }
  }

  static Future<void> clearSavedPlaybackSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
  }

  Future<AndroidEqualizerParameters> getEqualizerParameters() async {
    await _settingsReady;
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

  Future<void> saveEqualizerSettings({required String preset}) {
    Future<void> writeSettings() async {
      await _settingsReady;
      final preferences = await SharedPreferences.getInstance();
      final parameters = await equalizer.parameters;
      final settings = jsonEncode({
        'enabled': equalizer.enabled,
        'preset': preset,
        'gains': parameters.bands.map((band) => band.gain).toList(),
      });
      if (!await preferences.setString(_equalizerSettingsKey, settings)) {
        throw StateError('Equalizer settings could not be saved.');
      }
      equalizerPreset = preset;
      hasSavedEqualizerSettings = true;
    }

    final save = _equalizerSettingsSaveQueue.then(
      (_) => writeSettings(),
      onError: (Object _, StackTrace _) => writeSettings(),
    );
    _equalizerSettingsSaveQueue = save;
    return save;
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
    recentlyPlayedIds.addAll(
      (preferences.getStringList(_recentlyPlayedKey) ?? const [])
          .where((id) => id.isNotEmpty)
          .toSet()
          .take(_maximumRecentlyPlayed),
    );

    await player.setLoopMode(_autoplayEnabled ? LoopMode.all : LoopMode.off);
    await _restoreEqualizerSettings(preferences);
    notifyListeners();
  }

  Future<void> _recordRecentlyPlayed(Song song) {
    final save = _recentlyPlayedSaveQueue.then(
      (_) => _persistRecentlyPlayed(song),
    );
    _recentlyPlayedSaveQueue = save;
    return save;
  }

  Future<void> _persistRecentlyPlayed(Song song) async {
    try {
      await _settingsReady;
      if (recentlyPlayedIds.firstOrNull == song.id) return;

      recentlyPlayedIds
        ..remove(song.id)
        ..insert(0, song.id);
      if (recentlyPlayedIds.length > _maximumRecentlyPlayed) {
        recentlyPlayedIds.removeRange(
          _maximumRecentlyPlayed,
          recentlyPlayedIds.length,
        );
      }

      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setStringList(
        _recentlyPlayedKey,
        recentlyPlayedIds,
      )) {
        throw StateError('Recently played songs could not be saved.');
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Could not save recently played songs: $error');
    }
  }

  Future<void> _restoreEqualizerSettings(SharedPreferences preferences) async {
    final encoded = preferences.getString(_equalizerSettingsKey);
    if (encoded == null) return;

    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) {
        throw const FormatException('Saved equalizer settings are invalid.');
      }

      final rawGains = decoded['gains'];
      if (rawGains is List) {
        final savedGains = rawGains.map((value) {
          final gain = double.tryParse(value.toString());
          if (gain == null || !gain.isFinite) {
            throw const FormatException('Saved equalizer gains are invalid.');
          }
          return gain;
        }).toList();
        final parameters = await equalizer.parameters;
        for (var index = 0; index < parameters.bands.length; index++) {
          if (savedGains.isEmpty) break;
          final position = parameters.bands.length == 1
              ? 0.0
              : index * (savedGains.length - 1) / (parameters.bands.length - 1);
          final lower = position.floor();
          final upper = position.ceil();
          final fraction = position - lower;
          final gain =
              savedGains[lower] +
              (savedGains[upper] - savedGains[lower]) * fraction;
          await parameters.bands[index].setGain(
            gain
                .clamp(parameters.minDecibels, parameters.maxDecibels)
                .toDouble(),
          );
        }
      } else {
        throw const FormatException('Saved equalizer gains are invalid.');
      }

      final enabled = decoded['enabled'];
      if (enabled is bool) await equalizer.setEnabled(enabled);
      final preset = decoded['preset'];
      equalizerPreset = preset is String ? preset : 'Custom';
      hasSavedEqualizerSettings = true;
    } on PlatformException catch (error) {
      _markEqualizerUnavailable(error);
      debugPrint('Could not restore equalizer settings: $error');
    } catch (error) {
      debugPrint('Could not restore equalizer settings: $error');
    }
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

  Future<void> toggleShuffle() async {
    await player.setShuffleModeEnabled(!player.shuffleModeEnabled);
    _publishNotificationState();
  }

  Future<void> cycleRepeatMode() async {
    final nextMode = switch (player.loopMode) {
      LoopMode.off => LoopMode.one,
      LoopMode.one => LoopMode.all,
      LoopMode.all => LoopMode.off,
    };
    await player.setLoopMode(nextMode);
    _publishNotificationState();
  }

  bool _isPlayable(Song song) {
    return song.isLocal || song.isSupabaseMusic;
  }

  Future<bool> restoreLastSession(List<Song> library) async {
    await _settingsReady;

    if (!_resumeEnabled || songQueue.isNotEmpty || _pendingPlaybackLoads > 0) {
      return false;
    }
    final requestGeneration = _playbackRequestGeneration;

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

    final selectedSong = restoredQueue[index];
    final source = await _audioSource(selectedSong);

    if (requestGeneration != _playbackRequestGeneration ||
        songQueue.isNotEmpty ||
        _pendingPlaybackLoads > 0) {
      return false;
    }

    try {
      await player.setAudioSources(
        [source],
        initialIndex: 0,
        initialPosition: position,
      );
    } on PlayerInterruptedException {
      return false;
    }

    if (requestGeneration != _playbackRequestGeneration ||
        songQueue.isNotEmpty ||
        _pendingPlaybackLoads > 0) {
      return false;
    }

    songQueue
      ..clear()
      ..add(selectedSong);
    currentIndex = 0;
    notifyListeners();

    if (decoded['wasPlaying'] == true) {
      unawaited(_startPlayback());
    }
    unawaited(
      _prepareRemainingQueue(
        restoredQueue,
        selectedIndex: index,
        requestGeneration: requestGeneration,
      ),
    );

    return true;
  }

  Future<void> playSongs(List<Song> songs, Song selected) async {
    final requestGeneration = ++_playbackRequestGeneration;
    _pendingPlaybackLoads++;
    try {
      await _settingsReady;
      _stopCrossfade();

      final playableSongs = songs.where(_isPlayable).toList();

      final selectedIndex = playableSongs.indexWhere(
        (song) => song.id == selected.id,
      );

      if (selectedIndex < 0) {
        throw StateError('This song does not have a playable audio source.');
      }

      final selectedSource = await _audioSource(selected);
      if (requestGeneration != _playbackRequestGeneration) return;

      try {
        await player.setAudioSources([selectedSource]);
      } on PlayerInterruptedException {
        if (requestGeneration != _playbackRequestGeneration) return;
        rethrow;
      }
      if (requestGeneration != _playbackRequestGeneration) return;

      songQueue
        ..clear()
        ..add(selected);

      currentIndex = 0;

      unawaited(_startPlayback());
      _scheduleSessionSave();
      notifyListeners();
      unawaited(
        _prepareRemainingQueue(
          playableSongs,
          selectedIndex: selectedIndex,
          requestGeneration: requestGeneration,
        ),
      );
    } finally {
      _pendingPlaybackLoads--;
    }
  }

  Future<void> _prepareRemainingQueue(
    List<Song> songs, {
    required int selectedIndex,
    required int requestGeneration,
  }) async {
    if (songs.length <= 1) return;
    _queuePreparationInProgress = true;
    try {
      final prepared = await Future.wait(
        songs.asMap().entries.map((entry) async {
          if (entry.key == selectedIndex) return null;
          final song = entry.value;
          try {
            return (song: song, source: await _audioSource(song));
          } on Exception catch (error) {
            debugPrint(
              'Could not prepare "${song.title}" for the playback queue: '
              '$error',
            );
            return null;
          }
        }),
      );
      if (_disposed || requestGeneration != _playbackRequestGeneration) return;

      final previous = prepared
          .take(selectedIndex)
          .whereType<({Song song, AudioSource source})>()
          .toList();
      final following = prepared
          .skip(selectedIndex + 1)
          .whereType<({Song song, AudioSource source})>()
          .toList();

      _queueMutationInProgress = true;
      try {
        if (following.isNotEmpty) {
          await player.addAudioSources(
            following.map((entry) => entry.source).toList(),
          );
          songQueue.addAll(following.map((entry) => entry.song));
        }

        if (previous.isNotEmpty) {
          await player.insertAudioSources(
            0,
            previous.map((entry) => entry.source).toList(),
          );
          songQueue.insertAll(0, previous.map((entry) => entry.song));
          currentIndex = player.currentIndex ?? currentIndex + previous.length;
        }
      } finally {
        _queueMutationInProgress = false;
      }

      if (following.isNotEmpty || previous.isNotEmpty) {
        _scheduleSessionSave();
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Could not finish preparing the playback queue: $error');
    } finally {
      if (requestGeneration == _playbackRequestGeneration) {
        _queuePreparationInProgress = false;
        notifyListeners();
      }
    }
  }

  Future<void> enqueue(Song song) async {
    await _settingsReady;

    if (!_isPlayable(song)) {
      throw StateError('This song does not have a playable audio source.');
    }

    if (songQueue.any((item) => item.id == song.id)) return;

    if (songQueue.isEmpty) {
      await playSongs([song], song);
      return;
    }

    _playbackRequestGeneration++;
    _queuePreparationInProgress = false;
    final source = await _audioSource(song);

    await player.addAudioSource(source);

    songQueue.add(song);
    _scheduleSessionSave();
    notifyListeners();
  }

  bool isQueued(Song song) => songQueue.any((item) => item.id == song.id);

  Future<void> playNext(Song song) async {
    await _settingsReady;

    if (!_isPlayable(song)) {
      throw StateError('This song does not have a playable audio source.');
    }

    if (songQueue.isEmpty) {
      await playSongs([song], song);
      return;
    }

    _playbackRequestGeneration++;
    _queuePreparationInProgress = false;
    _stopCrossfade();
    final existingIndex = songQueue.indexWhere((item) => item.id == song.id);
    if (existingIndex == currentIndex) return;

    final source = await _audioSource(song);
    var insertIndex = currentIndex + 1;
    if (existingIndex >= 0) {
      await player.removeAudioSourceAt(existingIndex);
      songQueue.removeAt(existingIndex);
      if (existingIndex < currentIndex) currentIndex--;
      insertIndex = currentIndex + 1;
    }

    await player.insertAudioSource(insertIndex, source);
    songQueue.insert(insertIndex, song);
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

  @override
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
    if (index < 0 || index >= songQueue.length) return;

    _playbackRequestGeneration++;
    _queuePreparationInProgress = false;
    _stopCrossfade();

    await player.seek(Duration.zero, index: index);
    unawaited(_startPlayback());
  }

  @override
  Future<void> skipToNext() async {
    _stopCrossfade();

    if (_queuePreparationInProgress &&
        currentIndex + 1 >= player.audioSources.length) {
      return;
    }

    if (currentIndex + 1 < songQueue.length || _autoplayEnabled) {
      await player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    _stopCrossfade();

    if (currentIndex > 0) {
      await player.seekToPrevious();
    } else {
      await player.seek(Duration.zero);
    }
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= songQueue.length) return;

    _playbackRequestGeneration++;
    _queuePreparationInProgress = false;
    _stopCrossfade();

    if (songQueue.length > 1) {
      await player.removeAudioSourceAt(index);
      songQueue.removeAt(index);
      currentIndex = player.currentIndex ?? 0;
    } else {
      await player.stop();
      songQueue.clear();
      currentIndex = 0;
    }

    _scheduleSessionSave();
    notifyListeners();
  }

  Future<void> moveInQueue(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= songQueue.length ||
        newIndex < 0 ||
        newIndex >= songQueue.length) {
      return;
    }

    _playbackRequestGeneration++;
    _queuePreparationInProgress = false;
    _stopCrossfade();

    await player.moveAudioSource(oldIndex, newIndex);

    final song = songQueue.removeAt(oldIndex);
    songQueue.insert(newIndex, song);

    currentIndex = player.currentIndex ?? currentIndex;

    _scheduleSessionSave();
    notifyListeners();
  }

  void _handlePosition(Duration position) {
    if (_disposed) return;
    _scheduleSessionSave();
    _publishNotificationState();

    if (!_crossfadeEnabled ||
        !player.playing ||
        songQueue.length < 2 ||
        _crossfadeTimer != null) {
      return;
    }

    final duration = player.duration;

    if (duration == null ||
        duration - position > _transitionDuration ||
        position == Duration.zero ||
        (currentIndex == songQueue.length - 1 && !_autoplayEnabled)) {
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
    if (!_resumeEnabled || songQueue.isEmpty || _sessionSaveTimer != null) {
      return;
    }

    _sessionSaveTimer = Timer(const Duration(seconds: 2), () {
      _sessionSaveTimer = null;
      unawaited(_saveSession());
    });
  }

  Future<void> _saveSession() async {
    if (!_resumeEnabled || songQueue.isEmpty) return;

    final session = jsonEncode({
      'songIds': songQueue.map((song) => song.id).toList(),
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
      _reportPlaybackError(error);
    } on PlayerInterruptedException {
      // Replaced playback is expected when changing tracks quickly.
    }
  }

  void _reportPlaybackError(PlayerException error) {
    final message = 'Playback failed (${error.code}): ${error.message}';
    if (_playbackError == message) return;

    _playbackError = message;
    debugPrint(message);
    notifyListeners();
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
    } else {
      throw StateError('This song has no playable audio source.');
    }

    return AudioSource.uri(
      uri,
      tag: audio.MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album ?? song.category,
        artUri: _artworkUri(song),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionSaveTimer?.cancel();
    _crossfadeTimer?.cancel();

    if (_resumeEnabled) {
      unawaited(_saveSession());
    }

    unawaited(_indexSubscription.cancel());
    unawaited(_stateSubscription.cancel());
    unawaited(_positionSubscription.cancel());
    unawaited(_durationSubscription.cancel());
    unawaited(_errorSubscription.cancel());
    unawaited(_shuffleSubscription.cancel());
    unawaited(_repeatSubscription.cancel());
    unawaited(player.dispose());
    unawaited(queue.close());
    unawaited(mediaItem.close());
    unawaited(playbackState.close());

    super.dispose();
  }
}
