import 'package:material_ui/material_ui.dart' hide Text;
import 'package:just_audio/just_audio.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';
import '../services/audio_service.dart';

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
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 8),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: gold),
              const SizedBox(width: 10),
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
              Text(
                '${value.toStringAsFixed(1)} dB',
                style: TextStyle(color: gold),
              ),
            ],
          ),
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
        title: const Text(
          'PraiseTunes Studio',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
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
                  onChanged: widget.service.equalizerAvailable
                      ? toggleEqualizer
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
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
                  colors: [accent.withValues(alpha: 0.3), surface],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.graphic_eq, color: gold, size: 28),
                      SizedBox(width: 10),
                      Text(
                        'SOUND EXPERIENCE',
                        style: TextStyle(
                          color: gold,
                          letterSpacing: 2,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Shape your sound.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Tune every frequency to your listening style.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'SOUND PRESETS',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                letterSpacing: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 9,
              runSpacing: 10,
              children: presets.keys.map((name) {
                final selected = selectedPreset == name;

                return ChoiceChip(
                  label: Text(name),
                  selected: selected,
                  onSelected: isEnabled && widget.service.equalizerAvailable
                      ? (_) => applyPreset(name)
                      : null,
                  selectedColor: accent,
                  backgroundColor: surface,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                  side: BorderSide(color: selected ? accent : Colors.white12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 28),
            _toneControl(
              label: 'Bass',
              description: 'Add warmth and depth to the low end',
              icon: Icons.speaker_group_outlined,
              bass: true,
              surface: surface,
              gold: gold,
              accent: accent,
            ),
            const SizedBox(height: 12),
            _toneControl(
              label: 'Treble',
              description: 'Bring clarity and sparkle to vocals',
              icon: Icons.graphic_eq,
              bass: false,
              surface: surface,
              gold: gold,
              accent: accent,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'FREQUENCY MIXER',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        context.tr(selectedPreset).toUpperCase(),
                        style: TextStyle(
                          color: gold,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Column(
                    children: List.generate(bands.length, (index) {
                      final band = bands[index];
                      final gain = gains[index]
                          .clamp(
                            widget.parameters.minDecibels,
                            widget.parameters.maxDecibels,
                          )
                          .toDouble();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    frequencyLabel(band.centerFrequency),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${band.lowerFrequency.round()}–${band.upperFrequency.round()} Hz',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${gain.toStringAsFixed(1)} dB',
                                  style: TextStyle(
                                    color: gold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: gain,
                              min: widget.parameters.minDecibels,
                              max: widget.parameters.maxDecibels,
                              activeColor: accent,
                              inactiveColor: Colors.white12,
                              onChanged: isEnabled
                                  ? (value) => changeGain(index, value)
                                  : null,
                            ),
                          ],
                        ),
                      );
                    }),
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
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Reset'),
                        style: TextButton.styleFrom(foregroundColor: gold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.headphones, color: gold),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tip: Try Worship or Vocal Clarity for a richer gospel listening experience.',
                      style: TextStyle(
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
    );
  }
}
