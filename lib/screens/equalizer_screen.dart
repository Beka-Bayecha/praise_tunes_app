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
              : AppTheme.textPrimary.withValues(alpha: 0.2)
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
    required this.highlight,
    required this.enabled,
  });

  final List<double> frequencies;
  final List<double> gains;
  final double minDecibels;
  final double maxDecibels;
  final Color accent;
  final Color highlight;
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
      ..color = AppTheme.textPrimary.withValues(alpha: 0.09)
      ..strokeWidth = 1;
    final zeroPaint = Paint()
      ..color = AppTheme.textPrimary.withValues(alpha: 0.24)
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

    final lineColor = enabled ? accent : AppTheme.textMuted;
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
        ..color = lineColor.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawPath(
      response,
      Paint()
        ..shader = LinearGradient(
          colors: [lineColor, highlight, lineColor],
          stops: const [0, 0.52, 1],
        ).createShader(plot)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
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
        oldDelegate.highlight != highlight ||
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

class _ToneDialPainter extends CustomPainter {
  const _ToneDialPainter({
    required this.progress,
    required this.accent,
    required this.highlight,
  });

  final double progress;
  final Color accent;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    const startAngle = math.pi * 0.75;
    const sweepAngle = math.pi * 1.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 7;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..color = AppTheme.textPrimary.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, trackPaint);
    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle * progress,
      false,
      Paint()
        ..shader = LinearGradient(colors: [accent, highlight])
            .createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    final knobAngle = startAngle + sweepAngle * progress;
    final knob = Offset(
      center.dx + radius * math.cos(knobAngle),
      center.dy + radius * math.sin(knobAngle),
    );
    canvas.drawCircle(
      knob,
      7,
      Paint()
        ..color = accent.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(knob, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ToneDialPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.highlight != highlight;
}

enum _ToneRange { bass, mids, treble }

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

  List<int> _toneBands(_ToneRange range) {
    if (widget.parameters.bands.isEmpty) return const [];
    final matching = <int>[];
    for (var index = 0; index < widget.parameters.bands.length; index++) {
      final frequency = widget.parameters.bands[index].centerFrequency;
      final matches = switch (range) {
        _ToneRange.bass => frequency <= 250,
        _ToneRange.mids => frequency > 250 && frequency < 4000,
        _ToneRange.treble => frequency >= 4000,
      };
      if (matches) matching.add(index);
    }
    if (matching.isNotEmpty) return matching;
    return [
      switch (range) {
        _ToneRange.bass => 0,
        _ToneRange.mids => widget.parameters.bands.length ~/ 2,
        _ToneRange.treble => widget.parameters.bands.length - 1,
      },
    ];
  }

  double _toneGain(_ToneRange range) {
    final indices = _toneBands(range);
    if (indices.isEmpty) return 0;
    return indices.map((index) => gains[index]).reduce((a, b) => a + b) /
        indices.length;
  }

  Future<void> _changeTone(_ToneRange range, double value) async {
    final indices = _toneBands(range);
    if (indices.isEmpty) return;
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
      await _saveEqualizerSettings();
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

  Future<void> _saveEqualizerSettings() async {
    try {
      await widget.service.saveEqualizerSettings(preset: selectedPreset);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not save equalizer settings: $error')),
        );
    }
  }

  Widget _toneControl({
    required String label,
    required IconData icon,
    required Color accent,
    required Color gold,
    required _ToneRange range,
    required double width,
  }) {
    final minimum = widget.parameters.minDecibels;
    final maximum = widget.parameters.maxDecibels;
    final value = _toneGain(range).clamp(minimum, maximum).toDouble();
    final progress = (value - minimum) / (maximum - minimum);
    return Semantics(
      slider: true,
      label: label,
      value: '${value.toStringAsFixed(1)} dB',
      onIncrease: isEnabled
          ? () => _changeTone(
              range,
              (value + 1).clamp(minimum, maximum).toDouble(),
            )
          : null,
      onDecrease: isEnabled
          ? () => _changeTone(
              range,
              (value - 1).clamp(minimum, maximum).toDouble(),
            )
          : null,
      child: GestureDetector(
        onVerticalDragUpdate: isEnabled
            ? (details) {
                final nextValue =
                    value - details.delta.dy * (maximum - minimum) / 110;
                _changeTone(
                  range,
                  nextValue.clamp(minimum, maximum).toDouble(),
                );
              }
            : null,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(76),
                      painter: _ToneDialPainter(
                        progress: progress,
                        accent: accent,
                        highlight: gold,
                      ),
                    ),
                    Icon(
                      icon,
                      color: AppTheme.textPrimary.withValues(alpha: 0.9),
                      size: 25,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)} dB',
                style: TextStyle(
                  color: gold,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Drag to adjust',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 9),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    gains = widget.parameters.bands.map((band) => band.gain).toList();
    isEnabled =
        widget.service.equalizerAvailable && widget.service.equalizer.enabled;
    final savedPreset = widget.service.equalizerPreset;
    if (savedPreset == 'Custom' || presets.containsKey(savedPreset)) {
      selectedPreset = savedPreset;
    }
  }

  String frequencyLabel(double frequency) {
    if (frequency >= 1000) {
      return '${(frequency / 1000).toStringAsFixed(frequency >= 10000 ? 0 : 1)} kHz';
    }
    return '${frequency.round()} Hz';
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
    required double width,
    required Color accent,
    required Color gold,
  }) {
    final range = widget.parameters.maxDecibels - widget.parameters.minDecibels;
    final zeroPosition = (-widget.parameters.minDecibels / range)
        .clamp(0.0, 1.0)
        .toDouble();
    return Container(
      width: width,
      height: 174,
      padding: const EdgeInsets.fromLTRB(3, 7, 3, 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.1),
            Colors.black.withValues(alpha: 0.32),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Column(
        children: [
          Text(
            '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(1)} dB',
            style: TextStyle(
              color: gold,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: SizedBox(
              width: 40,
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
                            inactiveColor: AppTheme.textPrimary.withValues(
                              alpha: 0.12,
                            ),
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
            frequencyLabel(band.centerFrequency),
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _frequencyMixerPanel({
    required Color surface,
    required Color accent,
    required Color gold,
  }) {
    final bands = widget.parameters.bands;
    return Column(
      children: [
        Row(
          children: [
            Icon(Icons.equalizer_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Frequency mixer',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: isEnabled && widget.service.equalizerAvailable
                  ? () => applyPreset('Flat')
                  : null,
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text('Reset'),
              style: TextButton.styleFrom(foregroundColor: accent),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(color: accent.withValues(alpha: 0.08), blurRadius: 16),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const gap = 7.0;
              final idealWidth = bands.isEmpty
                  ? constraints.maxWidth
                  : (constraints.maxWidth - gap * (bands.length - 1)) /
                        bands.length;
              final bandWidth = bands.length <= 6
                  ? idealWidth.clamp(48.0, 66.0).toDouble()
                  : 58.0;
              final rowWidth = math
                  .max(
                    constraints.maxWidth,
                    bands.length * bandWidth +
                        gap * math.max(0, bands.length - 1),
                  )
                  .toDouble();
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: rowWidth,
                  child: Row(
                    mainAxisAlignment: bands.length <= 6
                        ? MainAxisAlignment.spaceBetween
                        : MainAxisAlignment.start,
                    children: List.generate(bands.length, (index) {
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
                        width: bandWidth,
                        accent: accent,
                        gold: gold,
                      );
                    }),
                  ),
                ),
              );
            },
          ),
        ),
      ],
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
      await _saveEqualizerSettings();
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
      await _saveEqualizerSettings();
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
      await _saveEqualizerSettings();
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
        title: const Text(
          'Equalizer & Effects',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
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
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orangeAccent),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This device cannot apply Android equalizer effects. Music playback is unaffected.',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.18),
                      surface.withValues(alpha: 0.92),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.12),
                      blurRadius: 22,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.graphic_eq_rounded, color: accent, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Frequency response',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        StreamBuilder<PlayerState>(
                          stream: widget.service.player.playerStateStream,
                          builder: (context, snapshot) => AnimatedWaveform(
                            isPlaying:
                                (snapshot.data?.playing ??
                                    widget.service.player.playing) &&
                                isEnabled,
                            width: 44,
                            height: 24,
                            barCount: 7,
                            color: accent,
                            highlightColor: gold,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          isEnabled ? 'ON' : 'OFF',
                          style: TextStyle(
                            color: isEnabled ? gold : AppTheme.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 112,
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
                          highlight: gold,
                          enabled: isEnabled,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _frequencyMixerPanel(
                surface: surface,
                accent: accent,
                gold: gold,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.equalizer_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Presets',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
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
                      border: Border.all(color: accent.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit_rounded, color: accent, size: 13),
                        const SizedBox(width: 5),
                        Text(
                          context.tr(selectedPreset),
                          style: TextStyle(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 24) / 4;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: presets.keys.map((name) {
                      final selected = selectedPreset == name;
                      return SizedBox(
                        width: cardWidth,
                        height: 66,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap:
                                isEnabled && widget.service.equalizerAvailable
                                ? () => applyPreset(name)
                                : null,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: selected
                                    ? LinearGradient(
                                        colors: [
                                          accent.withValues(alpha: 0.9),
                                          gold.withValues(alpha: 0.8),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : LinearGradient(
                                        colors: [
                                          surface,
                                          accent.withValues(alpha: 0.1),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.8)
                                      : accent.withValues(alpha: 0.28),
                                ),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.3),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _presetIcon(name),
                                    size: 18,
                                    color: selected ? Colors.white : gold,
                                  ),
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Text(
                                      context.tr(name),
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: selected
                                            ? Colors.white
                                            : AppTheme.textPrimary,
                                        fontSize: 9,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Icon(Icons.tune_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Tone shaping',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    'DRAG DIALS',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 9,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.08),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final dialWidth = (constraints.maxWidth - 16) / 3;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _toneControl(
                          label: 'Bass',
                          icon: Icons.music_note_rounded,
                          range: _ToneRange.bass,
                          width: dialWidth,
                          accent: accent,
                          gold: gold,
                        ),
                        _toneControl(
                          label: 'Mids',
                          icon: Icons.graphic_eq_rounded,
                          range: _ToneRange.mids,
                          width: dialWidth,
                          accent: accent,
                          gold: gold,
                        ),
                        _toneControl(
                          label: 'Treble',
                          icon: Icons.music_note_rounded,
                          range: _ToneRange.treble,
                          width: dialWidth,
                          accent: accent,
                          gold: gold,
                        ),
                      ],
                    );
                  },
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
                        style: TextStyle(
                          color: AppTheme.textSecondary,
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
