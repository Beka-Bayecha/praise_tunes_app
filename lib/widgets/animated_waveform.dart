import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class AnimatedWaveform extends StatefulWidget {
  const AnimatedWaveform({
    this.isPlaying = true,
    this.width = 76,
    this.height = 30,
    this.barCount = 17,
    this.color,
    this.highlightColor,
    this.visualizerKey,
    this.barKeyPrefix = 'waveform-bar',
    super.key,
  });

  final bool isPlaying;
  final double width;
  final double height;
  final int barCount;
  final Color? color;
  final Color? highlightColor;
  final Key? visualizerKey;
  final String barKeyPrefix;

  @override
  State<AnimatedWaveform> createState() => _AnimatedWaveformState();
}

class _AnimatedWaveformState extends State<AnimatedWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isPlaying) _controller.repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AnimatedWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate =
        widget.isPlaying && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final highlightColor =
        widget.highlightColor ?? Theme.of(context).colorScheme.secondary;
    return SizedBox(
      key: widget.visualizerKey,
      width: widget.width,
      height: widget.height,
      child: Semantics(
        label: 'Animated sound waveform',
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(widget.barCount, (index) {
              final wave = math
                  .sin(_controller.value * math.pi * 2 + index * 0.72)
                  .abs();
              return Container(
                key: ValueKey('${widget.barKeyPrefix}-$index'),
                width: math
                    .max(2.0, widget.width / (widget.barCount * 2.2))
                    .toDouble(),
                height: 4 + wave * (widget.height - 4),
                decoration: BoxDecoration(
                  color: index % 4 == 0 ? highlightColor : color,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
