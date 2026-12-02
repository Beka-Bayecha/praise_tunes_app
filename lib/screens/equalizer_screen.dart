import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:just_audio/just_audio.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../services/audio_service.dart';
import '../widgets/animated_waveform.dart';

class EqualizerScreen extends StatefulWidget {
  final MusicPlayerService service;
  final AndroidEqualizerParameters parameters;

  const EqualizerScreen({
    super.key,
    required this.service,
    required this.parameters,
  });

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _MixerScalePainter extends CustomPainter {
  const _MixerScalePainter({required this.zeroPosition, required this.accent});

  final double zeroPosition;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    const topInset = 9.0;
    const bottomInset = 9.0;
    for (var index = 0; index <= 10; index++) {
      final y = topInset + (size.height - topInset - bottomInset) * index / 10;
      final isZero = (index / 10 - zeroPosition).abs() < 0.055;
      canvas.drawLine(
        Offset(isZero ? 2 : 5, y),
        Offset(isZero ? size.width - 2 : 10, y),
        Paint()
          ..color = isZero
              ? accent.withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.2)
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MixerScalePainter oldDelegate) =>
      oldDelegate.zeroPosition != zeroPosition || oldDelegate.accent != accent;
}

class _FrequencyResponsePainter extends CustomPainter {
  const _FrequencyResponsePainter({
    required this.frequencies,
    required this.gains,
    required this.minDecibels,
    required this.maxDecibels,
    required this.accent,
    required this.enabled,
  });

  final List<double> frequencies;
  final List<double> gains;
  final double minDecibels;
  final double maxDecibels;
  final Color accent;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    if (frequencies.isEmpty || gains.length != frequencies.length) return;

    const inset = 5.0;
    final plot = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    final range = maxDecibels - minDecibels;
    if (range <= 0) return;
    final zeroGain = 0.0.clamp(minDecibels, maxDecibels).toDouble();
    final zeroY = plot.bottom - (zeroGain - minDecibels) / range * plot.height;
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 1;
    final zeroPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..strokeWidth = 1;

    for (var index = 0; index <= 4; index++) {
      final y = plot.top + plot.height * index / 4;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        (y - zeroY).abs() < 1 ? zeroPaint : gridPaint,
      );
    }

    final order = List<int>.generate(frequencies.length, (index) => index)
      ..sort(
        (first, second) => frequencies[first].compareTo(frequencies[second]),
      );
    final minimumFrequency = math.max(1.0, frequencies[order.first]);
    final maximumFrequency = math.max(
      minimumFrequency,
      frequencies[order.last],
    );
    final minimumLog = math.log(minimumFrequency);
    final logRange = math.log(maximumFrequency) - minimumLog;
    final points = <Offset>[];
    for (final index in order) {
      final frequency = math.max(1.0, frequencies[index]);
      final xRatio = logRange == 0
          ? 0.5
          : (math.log(frequency) - minimumLog) / logRange;
      final gain = gains[index].clamp(minDecibels, maxDecibels).toDouble();
      points.add(
        Offset(
          plot.left + xRatio * plot.width,
          plot.bottom - (gain - minDecibels) / range * plot.height,
        ),
      );
    }

    for (final point in points) {
      canvas.drawLine(
        Offset(point.dx, plot.top),
        Offset(point.dx, plot.bottom),
        gridPaint,
      );
    }

    final lineColor = enabled ? accent : Colors.white54;
    final response = Path()..moveTo(points.first.dx, points.first.dy);
    final area = Path()
      ..moveTo(points.first.dx, zeroY)
      ..lineTo(points.first.dx, points.first.dy);
    for (var index = 0; index < points.length - 1; index++) {
      final current = points[index];
      final next = points[index + 1];
      final midpoint = Offset(
        (current.dx + next.dx) / 2,
        (current.dy + next.dy) / 2,
      );
      response.quadraticBezierTo(
        current.dx,
        current.dy,
        midpoint.dx,
        midpoint.dy,
      );
      area.quadraticBezierTo(current.dx, current.dy, midpoint.dx, midpoint.dy);
    }
    response.lineTo(points.last.dx, points.last.dy);
    area
      ..lineTo(points.last.dx, points.last.dy)
      ..lineTo(points.last.dx, zeroY)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: enabled ? 0.3 : 0.12),
            lineColor.withValues(alpha: 0.015),
          ],
        ).createShader(plot),
    );
    canvas.drawPath(
      response,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final point in points) {
      canvas.drawCircle(point, 3.5, Paint()..color = lineColor);
      canvas.drawCircle(
        point,
        1.4,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FrequencyResponsePainter oldDelegate) {
    if (oldDelegate.minDecibels != minDecibels ||
        oldDelegate.maxDecibels != maxDecibels ||
        oldDelegate.accent != accent ||
        oldDelegate.enabled != enabled ||
        oldDelegate.frequencies.length != frequencies.length ||
        oldDelegate.gains.length != gains.length) {
      return true;
    }
    for (var index = 0; index < gains.length; index++) {
      if (oldDelegate.frequencies[index] != frequencies[index] ||
          oldDelegate.gains[index] != gains[index]) {
        return true;
      }
    }
    return false;
  }
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  late List<double> gains;
  bool isEnabled = true;
  String selectedPreset = 'Custom';

  final Map<String, List<double>> presets = {
    'Flat': [0, 0, 0, 0, 0],
    'Worship': [3, 2, 0, 2, 3],
    'Gospel Live': [4, 2, 0, 3, 4],
    'Bass Boost': [6, 4, 1, 0, 0],
    'Vocal Clarity': [-2, 0, 3, 5, 3],
    'Acoustic': [2, 3, 2, 1, 2],
    'Studio': [2, 1, -1, 1, 2],
  };

  List<int> _toneBands(bool bass) {
    final matching = <int>[];
    for (var index = 0; index < widget.parameters.bands.length; index++) {
      final frequency = widget.parameters.bands[index].centerFrequency;
      if (bass ? frequency <= 250 : frequency >= 4000) matching.add(index);
    }
    if (matching.isNotEmpty) return matching;
    return [bass ? 0 : widget.parameters.bands.length - 1];
  }

  double _toneGain(bool bass) {
    final indices = _toneBands(bass);
    return indices.map((index) => gains[index]).reduce((a, b) => a + b) /
        indices.length;
  }

  Future<void> _changeTone(bool bass, double value) async {
    final indices = _toneBands(bass);
    final previous = {for (final index in indices) index: gains[index]};
    setState(() {
      for (final index in indices) {
        gains[index] = value;
      }
      selectedPreset = 'Custom';
    });
    try {
      for (final index in indices) {
        await widget.service.setEqualizerBandGain(
          widget.parameters.bands[index],
          value,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        for (final index in indices) {
          if (gains[index] == value) gains[index] = previous[index]!;
        }
      });
      _showAudioError(error);
    }
  }

  void _showAudioError(Object error) {
    final unavailable = !widget.service.equalizerAvailable;
    if (unavailable && isEnabled) {
      setState(() => isEnabled = false);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            unavailable
                ? 'Equalizer is not supported by this device. Controls are disabled.'
                : 'Could not update sound: $error',
          ),
        ),
      );
  }

  Widget _toneControl({
    required String label,
    required String description,
    required IconData icon,
    required bool bass,
    required Color surface,
    required Color gold,
    required Color accent,
  }) {
    final value = _toneGain(bass)
        .clamp(widget.parameters.minDecibels, widget.parameters.maxDecibels)
        .toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.10), surface],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      description,
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${value.toStringAsFixed(1)} dB',
                  style: TextStyle(
                    color: gold,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Slider(
            value: value,
            min: widget.parameters.minDecibels,
            max: widget.parameters.maxDecibels,
            activeColor: accent,
            onChanged: isEnabled ? (gain) => _changeTone(bass, gain) : null,
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    gains = widget.parameters.bands.map((band) => band.gain).toList();
    isEnabled =
        widget.service.equalizerAvailable && widget.service.equalizer.enabled;
  }

  String frequencyLabel(double frequency) {
    if (frequency >= 1000) {
      return '${(frequency / 1000).toStringAsFixed(frequency >= 10000 ? 0 : 1)}k';
    }
    return '${frequency.round()}';
  }

  IconData _presetIcon(String name) => switch (name) {
    'Worship' => Icons.self_improvement_rounded,
    'Gospel Live' => Icons.graphic_eq_rounded,
    'Bass Boost' => Icons.speaker_group_outlined,
    'Vocal Clarity' => Icons.mic_rounded,
    'Acoustic' => Icons.music_note_rounded,
    'Studio' => Icons.headphones_rounded,
    _ => Icons.tune_rounded,
  };

  Widget _frequencyBandControl({
    required int index,
    required AndroidEqualizerBand band,
    required double gain,
    required Color accent,
    required Color gold,
  }) {
    final range = widget.parameters.maxDecibels - widget.parameters.minDecibels;
    final zeroPosition = (widget.parameters.maxDecibels / range)
        .clamp(0.0, 1.0)
        .toDouble();
    return Container(
      width: 66,
      height: 166,
      padding: const EdgeInsets.fromLTRB(5, 6, 5, 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          Text(
            frequencyLabel(band.centerFrequency),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: SizedBox(
              width: 48,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _MixerScalePainter(
                        zeroPosition: zeroPosition,
                        accent: accent,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: SizedBox(
                        width: 128,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                              elevation: 3,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 11,
                            ),
                          ),
                          child: Slider(
                            value: gain,
                            min: widget.parameters.minDecibels,
                            max: widget.parameters.maxDecibels,
                            activeColor: accent,
                            inactiveColor: Colors.white12,
                            onChanged: isEnabled
                                ? (value) => changeGain(index, value)
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(1)} dB',
            style: TextStyle(
              color: gold,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> applyPreset(String name) async {
    final values = presets[name]!;
    final bands = widget.parameters.bands;
    final previous = List<double>.of(gains);
    final updated = <double>[];

    for (int i = 0; i < bands.length; i++) {
      final position = bands.length == 1
          ? 0.0
          : i * (values.length - 1) / (bands.length - 1);

      final lower = position.floor();
      final upper = position.ceil();
      final fraction = position - lower;

      final gain = values[lower] + (values[upper] - values[lower]) * fraction;

      updated.add(
        gain
            .clamp(widget.parameters.minDecibels, widget.parameters.maxDecibels)
            .toDouble(),
      );
    }

    setState(() {
      gains = updated;
      selectedPreset = name;
    });
    try {
      for (var index = 0; index < bands.length; index++) {
        await widget.service.setEqualizerBandGain(bands[index], updated[index]);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        gains = previous;
        selectedPreset = 'Custom';
      });
      _showAudioError(error);
    }
  }

  Future<void> changeGain(int index, double value) async {
    final previous = gains[index];
    setState(() {
      gains[index] = value;
      selectedPreset = 'Custom';
    });
    try {
      await widget.service.setEqualizerBandGain(
        widget.parameters.bands[index],
        value,
      );
    } catch (error) {
      if (!mounted) return;
      if (gains[index] == value) setState(() => gains[index] = previous);
      _showAudioError(error);
    }
  }

  Future<void> toggleEqualizer(bool value) async {
    final previous = isEnabled;
    setState(() => isEnabled = value);
    try {
      await widget.service.setEqualizerEnabled(value);
    } catch (error) {
      if (!mounted) return;
      setState(() => isEnabled = previous);
      _showAudioError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final background = AppTheme.background;
    final surface = AppTheme.surface;
    final accent = AppTheme.primary;
    final gold = AppTheme.gold;

    final bands = widget.parameters.bands;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        toolbarHeight: 68,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, Color.lerp(accent, Colors.black, 0.45)!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.graphic_eq_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sound Studio',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'PERSONAL EQ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 9,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Container(
              padding: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Text(
                    isEnabled ? 'ON' : 'OFF',
                    style: TextStyle(
                      color: isEnabled ? gold : Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Switch.adaptive(
                    value: isEnabled,
                    activeThumbColor: gold,
                    activeTrackColor: accent,
                    onChanged: widget.service.equalizerAvailable
                        ? toggleEqualizer
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              background,
              Color.lerp(background, accent, 0.055)!,
              background,
            ],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!widget.service.equalizerAvailable)
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.orangeAccent.withValues(alpha: 0.28),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orangeAccent),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This device cannot apply Android equalizer effects. Music playback is unaffected.',
                          style: TextStyle(color: Colors.white70, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.24),
                      surface,
                      Color.lerp(surface, background, 0.4)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent.withValues(alpha: 0.24)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.graphic_eq_rounded,
                                color: gold,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isEnabled ? 'SOUND IS LIVE' : 'SOUND IS FLAT',
                                style: TextStyle(
                                  color: gold,
                                  letterSpacing: 1.4,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Shape your sound.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'A richer mix, made for the way you listen.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    StreamBuilder<PlayerState>(
                      stream: widget.service.player.playerStateStream,
                      builder: (context, snapshot) => AnimatedWaveform(
                        isPlaying:
                            (snapshot.data?.playing ??
                                widget.service.player.playing) &&
                            isEnabled,
                        width: 62,
                        height: 62,
                        barCount: 7,
                        color: accent,
                        highlightColor: gold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'SOUND PRESETS',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${presets.length} listening styles',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 9,
                runSpacing: 10,
                children: presets.keys.map((name) {
                  final selected = selectedPreset == name;

                  return ChoiceChip(
                    avatar: Icon(
                      _presetIcon(name),
                      size: 16,
                      color: selected ? Colors.white : accent,
                    ),
                    label: Text(name),
                    selected: selected,
                    onSelected: isEnabled && widget.service.equalizerAvailable
                        ? (_) => applyPreset(name)
                        : null,
                    selectedColor: accent,
                    backgroundColor: surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: selected
                          ? accent
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 26),
              _toneControl(
                label: 'Bass',
                description: 'Warmth and depth in the low end',
                icon: Icons.speaker_group_outlined,
                bass: true,
                surface: surface,
                gold: gold,
                accent: accent,
              ),
              const SizedBox(height: 12),
              _toneControl(
                label: 'Treble',
                description: 'Clarity and sparkle in the highs',
                icon: Icons.graphic_eq_rounded,
                bass: false,
                surface: surface,
                gold: gold,
                accent: accent,
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 19, 18, 15),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'FREQUENCY MIXER',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Fine-tune each band',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.48),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            context.tr(selectedPreset).toUpperCase(),
                            style: TextStyle(
                              color: accent,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 104,
                      child: CustomPaint(
                        painter: _FrequencyResponsePainter(
                          frequencies: bands
                              .map((band) => band.centerFrequency)
                              .toList(),
                          gains: gains
                              .map(
                                (gain) => gain
                                    .clamp(
                                      widget.parameters.minDecibels,
                                      widget.parameters.maxDecibels,
                                    )
                                    .toDouble(),
                              )
                              .toList(),
                          minDecibels: widget.parameters.minDecibels,
                          maxDecibels: widget.parameters.maxDecibels,
                          accent: accent,
                          enabled: isEnabled,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 174,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: bands.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final band = bands[index];
                          final gain = gains[index]
                              .clamp(
                                widget.parameters.minDecibels,
                                widget.parameters.maxDecibels,
                              )
                              .toDouble();
                          return _frequencyBandControl(
                            index: index,
                            band: band,
                            gain: gain,
                            accent: accent,
                            gold: gold,
                          );
                        },
                      ),
                    ),
                    const Divider(color: Colors.white12, height: 25),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Reset sound',
                          style: TextStyle(color: Colors.white70),
                        ),
                        TextButton.icon(
                          onPressed:
                              isEnabled && widget.service.equalizerAvailable
                              ? () => applyPreset('Flat')
                              : null,
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: const Text('Reset to flat'),
                          style: TextButton.styleFrom(foregroundColor: accent),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withValues(alpha: 0.12)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.headphones_rounded, color: gold),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tip: Try Worship or Vocal Clarity for a richer gospel mix.',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
