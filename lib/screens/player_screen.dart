import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:just_audio/just_audio.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../models/song.dart';
import '../services/audio_service.dart';
import '../widgets/album_artwork.dart';
import '../widgets/animated_waveform.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    required this.service,
    required this.isFavorite,
    required this.onFavorite,
    required this.onSleepTimer,
    required this.onQueue,
    super.key,
  });

  final MusicPlayerService service;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final VoidCallback onSleepTimer;
  final VoidCallback onQueue;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation;
  late final StreamSubscription<bool> _playbackSubscription;
  late bool _isFavorite;

  AudioPlayer get _player => widget.service.player;
  Song? get _song => widget.service.currentSong;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
    _rotation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    if (_player.playing) _rotation.repeat();
    _playbackSubscription = _player.playingStream.listen((playing) {
      if (playing) {
        _rotation.repeat();
      } else {
        _rotation.stop();
      }
    });
  }

  @override
  void dispose() {
    unawaited(_playbackSubscription.cancel());
    _rotation.dispose();
    super.dispose();
  }

  String _formatTime(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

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

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final albumColor = _albumAccent(_song, accent);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              'NOW PLAYING',
              style: TextStyle(
                color: AppTheme.gold,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            Text(
              'PraiseTunes',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: context.tr('Sleep timer'),
            onPressed: widget.onSleepTimer,
            icon: const Icon(Icons.bedtime_outlined),
          ),
          IconButton(
            tooltip: context.tr('Up next'),
            onPressed: widget.onQueue,
            icon: const Icon(Icons.queue_music_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          Positioned(
            top: -150,
            right: -120,
            child: _AmbientGlow(
              size: 330,
              color: albumColor.withValues(alpha: 0.32),
            ),
          ),
          Positioned(
            bottom: 60,
            left: -180,
            child: _AmbientGlow(
              size: 340,
              color: Color.lerp(
                albumColor,
                Colors.black,
                0.35,
              )!.withValues(alpha: 0.24),
            ),
          ),
          SafeArea(
            child: AnimatedBuilder(
              animation: widget.service,
              builder: (context, _) {
                final song = _song;
                if (song == null) {
                  return const Center(
                    child: Text('Choose a song to start listening.'),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final coverSize = math.min(
                      260.0,
                      math.max(180.0, constraints.maxWidth - 116),
                    );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(0, constraints.maxHeight - 36),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _albumDisplay(song, coverSize),
                            const SizedBox(height: 27),
                            _trackDetails(song),
                            const SizedBox(height: 12),
                            _progressControls(),
                            const SizedBox(height: 10),
                            _playbackControls(),
                            const SizedBox(height: 18),
                            _queueStatus(),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _albumDisplay(Song song, double coverSize) => SizedBox(
    width: coverSize + 76,
    height: coverSize + 76,
    child: Stack(
      alignment: Alignment.center,
      children: [
        StreamBuilder<Duration?>(
          stream: _player.durationStream,
          builder: (context, durationSnapshot) => StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (context, positionSnapshot) {
              final duration = durationSnapshot.data ?? Duration.zero;
              final position = positionSnapshot.data ?? Duration.zero;
              final progress = duration.inMilliseconds > 0
                  ? (position.inMilliseconds / duration.inMilliseconds).clamp(
                      0.0,
                      1.0,
                    )
                  : 0.0;
              return SizedBox(
                width: coverSize + 40,
                height: coverSize + 40,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2.5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                  valueColor: AlwaysStoppedAnimation(AppTheme.primary),
                ),
              );
            },
          ),
        ),
        RotationTransition(
          turns: _rotation,
          child: AlbumArtwork(
            song: song,
            width: coverSize,
            height: coverSize,
            circular: true,
          ),
        ),
        Positioned(
          left: 0,
          child: _roundAction(
            tooltip: context.tr('Volume down'),
            icon: Icons.volume_down_rounded,
            onPressed: () => _adjustVolume(-0.1),
          ),
        ),
        Positioned(
          right: 0,
          child: _roundAction(
            tooltip: context.tr('Volume up'),
            icon: Icons.volume_up_rounded,
            onPressed: () => _adjustVolume(0.1),
          ),
        ),
      ],
    ),
  );

  Widget _roundAction({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppTheme.surface.withValues(alpha: 0.92),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      color: Colors.white70,
    ),
  );

  Future<void> _adjustVolume(double change) async {
    final volume = (_player.volume + change).clamp(0.0, 1.0).toDouble();
    await _player.setVolume(volume);
  }

  Widget _trackDetails(Song song) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.raw(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text.raw(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 14),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: context.tr(_isFavorite ? 'Remove favorite' : 'Add favorite'),
        onPressed: () {
          widget.onFavorite();
          setState(() => _isFavorite = !_isFavorite);
        },
        icon: Icon(
          _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: _isFavorite ? AppTheme.primary : Colors.white60,
          size: 25,
        ),
      ),
    ],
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
              Slider(
                value: value,
                max: max > 0 ? max : 1,
                activeColor: AppTheme.primary,
                inactiveColor: Colors.white12,
                onChanged: max > 0
                    ? (next) =>
                          _player.seek(Duration(milliseconds: next.round()))
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatTime(position),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    StreamBuilder<PlayerState>(
                      stream: _player.playerStateStream,
                      builder: (context, snapshot) => AnimatedWaveform(
                        isPlaying: snapshot.data?.playing ?? false,
                        width: 82,
                        height: 24,
                        barCount: 17,
                        color: AppTheme.primary,
                        highlightColor: AppTheme.gold,
                        barKeyPrefix: 'player-waveform-bar',
                      ),
                    ),
                    Text(
                      _formatTime(duration),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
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
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: context.tr('Previous track'),
        onPressed: widget.service.skipToPrevious,
        icon: const Icon(Icons.skip_previous_rounded),
        iconSize: 34,
        color: Colors.white70,
      ),
      const SizedBox(width: 25),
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
            iconSize: 34,
            style: IconButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(72, 72),
              shape: const CircleBorder(),
              shadowColor: AppTheme.primary.withValues(alpha: 0.5),
              elevation: 10,
            ),
          );
        },
      ),
      const SizedBox(width: 25),
      IconButton(
        tooltip: context.tr('Next track'),
        onPressed: widget.service.skipToNext,
        icon: const Icon(Icons.skip_next_rounded),
        iconSize: 34,
        color: Colors.white70,
      ),
    ],
  );

  Widget _queueStatus() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
    decoration: BoxDecoration(
      color: AppTheme.surface.withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.graphic_eq_rounded, color: AppTheme.gold, size: 18),
        const SizedBox(width: 8),
        Text(
          'Track ${widget.service.currentIndex + 1} of ${widget.service.queue.length}',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(width: 13),
        const Icon(Icons.lock_outline_rounded, color: Colors.white38, size: 15),
        const SizedBox(width: 5),
        const Flexible(
          child: Text(
            'Lock-screen controls ready',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ),
      ],
    ),
  );
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    ),
  );
}
