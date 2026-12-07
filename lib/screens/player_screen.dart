import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:just_audio/just_audio.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../models/song.dart';
import '../services/audio_service.dart';
import '../widgets/album_artwork.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    required this.service,
    required this.onFavorite,
    required this.isFavoriteForSong,
    required this.onEqualizer,
    required this.onSleepTimer,
    required this.onQueue,
    super.key,
  });

  final MusicPlayerService service;
  final ValueChanged<Song> onFavorite;
  final bool Function(Song song) isFavoriteForSong;
  final VoidCallback onEqualizer;
  final VoidCallback onSleepTimer;
  final VoidCallback onQueue;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  late bool _isFavorite;
  late double _volume;
  late final AnimationController _artworkRotationController;
  late final StreamSubscription<PlayerState> _playerStateSubscription;
  Timer? _volumeIndicatorTimer;
  bool _showVolumeIndicator = false;
  IconData _volumeIndicatorIcon = Icons.volume_up_rounded;
  bool _isPlaying = false;
  int? _volumePointer;
  double? _lastVolumePointerY;

  AudioPlayer get _player => widget.service.player;
  Song? get _song => widget.service.currentSong;

  @override
  void initState() {
    super.initState();
    final song = _song;
    _isFavorite = song != null && widget.isFavoriteForSong(song);
    _volume = _player.volume.clamp(0.0, 1.0).toDouble();
    _isPlaying = _player.playing;
    _artworkRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      _syncArtworkRotation();
    });
    widget.service.addListener(_refreshFavorite);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncArtworkRotation();
  }

  @override
  void dispose() {
    _volumeIndicatorTimer?.cancel();
    unawaited(_playerStateSubscription.cancel());
    _artworkRotationController.dispose();
    widget.service.removeListener(_refreshFavorite);
    super.dispose();
  }

  void _syncArtworkRotation() {
    final shouldAnimate =
        _isPlaying && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_artworkRotationController.isAnimating) {
      _artworkRotationController.repeat();
    } else if (!shouldAnimate && _artworkRotationController.isAnimating) {
      _artworkRotationController.stop();
    }
  }

  void _refreshFavorite() {
    final song = _song;
    if (!mounted || song == null) return;
    final favorite = widget.isFavoriteForSong(song);
    if (favorite != _isFavorite) setState(() => _isFavorite = favorite);
  }

  String _formatTime(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  ButtonStyle _roundIconStyle({bool selected = false}) => IconButton.styleFrom(
    foregroundColor: selected ? Colors.white : Colors.white70,
    backgroundColor: selected
        ? AppTheme.primary.withValues(alpha: 0.26)
        : Colors.white.withValues(alpha: 0.09),
    side: BorderSide(
      color: selected
          ? AppTheme.primary.withValues(alpha: 0.7)
          : Colors.white.withValues(alpha: 0.16),
    ),
    shape: const CircleBorder(),
    fixedSize: const Size(46, 46),
  );

  Color _albumAccent(Song? song, Color fallback) {
    final value = song?.dominantColor;
    if (value == null || value.isEmpty) return fallback;
    try {
      return Color(int.parse(value.replaceFirst('#', ''), radix: 16))
          .withValues(alpha: 1);
    } on FormatException {
      return fallback;
    }
  }

  void _adjustVolume(double verticalDelta) {
    if (verticalDelta == 0) return;
    final nextVolume = (_volume - verticalDelta / 240)
        .clamp(0.0, 1.0)
        .toDouble();
    final volumeChanged = nextVolume != _volume;
    setState(() {
      if (volumeChanged) _volume = nextVolume;
      _volumeIndicatorIcon = verticalDelta < 0
          ? Icons.volume_up_rounded
          : Icons.volume_down_rounded;
      _showVolumeIndicator = true;
    });
    if (volumeChanged) {
      unawaited(
        _player.setVolume(nextVolume).catchError((Object error) {
          if (mounted) _showVolumeError(error);
        }),
      );
    }
    _volumeIndicatorTimer?.cancel();
    _volumeIndicatorTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _showVolumeIndicator = false);
    });
  }

  void _onVolumePointerDown(PointerDownEvent event) {
    _volumePointer = event.pointer;
    _lastVolumePointerY = event.position.dy;
  }

  void _onVolumePointerMove(PointerMoveEvent event) {
    if (event.pointer != _volumePointer) return;
    final previousY = _lastVolumePointerY;
    _lastVolumePointerY = event.position.dy;
    if (previousY != null) {
      _adjustVolume(event.position.dy - previousY);
    }
  }

  void _onVolumePointerEnd(PointerEvent event) {
    if (event.pointer != _volumePointer) return;
    _volumePointer = null;
    _lastVolumePointerY = null;
  }

  void _showVolumeError(Object error) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Could not change volume: $error')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: widget.service,
        builder: (context, _) {
          final song = _song;
          if (song == null) {
            return const Center(
              child: Text('Choose a song to start listening.'),
            );
          }
          final albumColor = _albumAccent(
            song,
            Theme.of(context).colorScheme.primary,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: Transform.scale(
                      scale: 1.08,
                      child: _backgroundArtwork(
                        song,
                        albumColor,
                        MediaQuery.sizeOf(context),
                      ),
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.48),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.94),
                    ],
                    stops: const [0, 0.28, 0.58, 1],
                  ),
                ),
              ),
              Center(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _showVolumeIndicator ? 1 : 0,
                    duration: const Duration(milliseconds: 120),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _volumeIndicatorIcon,
                            color: Colors.white,
                            size: 34,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(_volume * 100).round().clamp(1, 100)}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final volumeGestureHeight = (constraints.maxHeight - 324)
                        .clamp(100.0, 480.0)
                        .toDouble();
                    final albumArtworkSize = math.min(
                      MediaQuery.sizeOf(context).width * 0.72,
                      volumeGestureHeight * 0.92,
                    );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(0, constraints.maxHeight - 32),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _header(song),
                            Listener(
                              behavior: HitTestBehavior.translucent,
                              onPointerDown: _onVolumePointerDown,
                              onPointerMove: _onVolumePointerMove,
                              onPointerUp: _onVolumePointerEnd,
                              onPointerCancel: _onVolumePointerEnd,
                              child: SizedBox(
                                height: volumeGestureHeight,
                                child: Center(
                                  child: RotationTransition(
                                    turns: _artworkRotationController,
                                    child: AlbumArtwork(
                                      song: song,
                                      width: albumArtworkSize,
                                      height: albumArtworkSize,
                                      circular: true,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Column(
                              children: [
                                _trackDetails(song),
                                const SizedBox(height: 17),
                                _progressControls(),
                                const SizedBox(height: 16),
                                _playbackControls(),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _backgroundArtwork(Song song, Color albumColor, Size screenSize) {
    final artworkSize = math
        .min(screenSize.width * 0.72, screenSize.height * 0.46)
        .toDouble();
    final fallback = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color.lerp(albumColor, Colors.black, 0.18)!,
                Color.lerp(albumColor, Colors.black, 0.72)!,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        Center(
          child: ClipOval(
            child: SizedBox(
              width: artworkSize,
              height: artworkSize,
              child: Image.asset(
                'assets/images/praisetunes_app_icon.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ],
    );
    final artworkUrl = song.artworkUrl;
    if (artworkUrl != null && artworkUrl.isNotEmpty) {
      return Image.network(
        artworkUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    final artworkPath = song.artworkPath;
    if (artworkPath != null && artworkPath.isNotEmpty) {
      return Image.file(
        File(artworkPath),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return fallback;
  }

  Widget _header(Song song) => SizedBox(
    height: 56,
    child: Row(
      children: [
        SizedBox(
          width: 96,
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: context.tr('Close player'),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              style: _roundIconStyle(),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.1),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: const Icon(Icons.music_note_rounded, size: 19),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Playing from',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      song.isSupabaseMusic ? 'Online' : 'My Music',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 96,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: context.tr('Up next'),
                onPressed: widget.onQueue,
                icon: const Icon(Icons.queue_music_rounded),
                style: _roundIconStyle(),
              ),
              PopupMenuButton<String>(
                tooltip: context.tr('More options'),
                onSelected: (value) {
                  if (value == 'sleep') widget.onSleepTimer();
                  if (value == 'equalizer') widget.onEqualizer();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'sleep',
                    child: ListTile(
                      leading: const Icon(Icons.bedtime_outlined),
                      title: Text(context.tr('Sleep timer')),
                      dense: true,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'equalizer',
                    child: ListTile(
                      leading: const Icon(Icons.equalizer_rounded),
                      title: Text(context.tr('Sound studio')),
                      dense: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _trackDetails(Song song) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.42),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.raw(
                song.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  height: 1.12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text.raw(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.tr(_isFavorite ? 'Remove favorite' : 'Add favorite'),
          onPressed: () {
            widget.onFavorite(song);
            setState(() => _isFavorite = !_isFavorite);
          },
          style: _roundIconStyle(selected: _isFavorite),
          icon: Icon(
            _isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: _isFavorite ? AppTheme.primary : Colors.white,
            size: 31,
          ),
        ),
      ],
    ),
  );

  Widget _progressControls() => StreamBuilder<Duration?>(
    stream: _player.durationStream,
    builder: (context, durationSnapshot) {
      final duration = durationSnapshot.data ?? Duration.zero;
      return StreamBuilder<Duration>(
        stream: _player.positionStream,
        builder: (context, positionSnapshot) {
          final position = positionSnapshot.data ?? Duration.zero;
          final max = duration.inMilliseconds.toDouble();
          final value = position.inMilliseconds
              .toDouble()
              .clamp(0.0, max > 0 ? max : 1.0)
              .toDouble();
          return Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white30,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white.withValues(alpha: 0.12),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                ),
                child: Slider(
                  value: value,
                  max: max > 0 ? max : 1,
                  onChanged: max > 0
                      ? (next) =>
                            _player.seek(Duration(milliseconds: next.round()))
                      : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatTime(position),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    Text(
                      _formatTime(duration),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );

  Widget _playbackControls() => Row(
    children: [
      Expanded(
        child: StreamBuilder<bool>(
          stream: _player.shuffleModeEnabledStream,
          builder: (context, snapshot) {
            final enabled = snapshot.data ?? _player.shuffleModeEnabled;
            return IconButton(
              tooltip: context.tr(
                enabled ? 'Turn shuffle off' : 'Turn shuffle on',
              ),
              onPressed: () => unawaited(widget.service.toggleShuffle()),
              icon: const Icon(Icons.shuffle_rounded),
              style: _roundIconStyle(selected: enabled),
            );
          },
        ),
      ),
      Expanded(
        child: IconButton(
          tooltip: context.tr('Previous track'),
          onPressed: widget.service.skipToPrevious,
          icon: const Icon(Icons.skip_previous_rounded),
          iconSize: 32,
          style: _roundIconStyle(),
        ),
      ),
      StreamBuilder<PlayerState>(
        stream: _player.playerStateStream,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? false;
          return IconButton.filled(
            tooltip: context.tr(playing ? 'Pause' : 'Play'),
            onPressed: widget.service.togglePlayback,
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
            iconSize: 42,
            style: IconButton.styleFrom(
              foregroundColor: AppTheme.background,
              backgroundColor: Colors.white,
              fixedSize: const Size(78, 78),
              shape: const CircleBorder(),
              elevation: 12,
              shadowColor: Colors.white.withValues(alpha: 0.4),
            ),
          );
        },
      ),
      Expanded(
        child: IconButton(
          tooltip: context.tr('Next track'),
          onPressed: widget.service.skipToNext,
          icon: const Icon(Icons.skip_next_rounded),
          iconSize: 32,
          style: _roundIconStyle(),
        ),
      ),
      Expanded(
        child: StreamBuilder<LoopMode>(
          stream: _player.loopModeStream,
          builder: (context, snapshot) {
            final mode = snapshot.data ?? _player.loopMode;
            final tooltip = switch (mode) {
              LoopMode.off => 'Repeat off',
              LoopMode.one => 'Repeat one',
              LoopMode.all => 'Repeat all',
            };
            return IconButton(
              tooltip: context.tr(tooltip),
              onPressed: () => unawaited(widget.service.cycleRepeatMode()),
              icon: Icon(
                mode == LoopMode.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
              ),
              style: _roundIconStyle(selected: mode != LoopMode.off),
            );
          },
        ),
      ),
    ],
  );
}
