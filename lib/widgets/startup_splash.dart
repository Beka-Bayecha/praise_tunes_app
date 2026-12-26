import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Fast, modern branded launch overlay rendered with the vector Melos icon.
///
/// Renders immediately on the first frame (no WebView overhead) and dismisses
/// automatically after a brief animation once [canDismiss] is true.
class StartupSplash extends StatefulWidget {
  const StartupSplash({
    this.canDismiss = true,
    this.onDismissed,
    super.key,
  });

  final bool canDismiss;
  final VoidCallback? onDismissed;

  static const iconAsset = 'assets/images/melos-icon.svg';

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFF14152D);
  static const _coral = Color(0xFFFF6B4C);
  static const _cream = Color(0xFFF5F1E6);
  static const _muted = Color(0xFFB4B2A9);

  static const _introDuration = Duration(milliseconds: 520);
  static const _minVisibleDuration = Duration(milliseconds: 700);
  static const _fadeDuration = Duration(milliseconds: 220);

  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _textSlide;

  Timer? _minTimer;
  Timer? _removeTimer;
  bool _readyToDismiss = false;
  bool _isFading = false;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _introDuration);
    _scaleAnim = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _contentOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
    _minTimer = Timer(_minVisibleDuration, _onMinTimeElapsed);
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _removeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StartupSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.canDismiss && _readyToDismiss && !_isFading) {
      _beginFadeOut();
    }
  }

  void _onMinTimeElapsed() {
    if (!mounted) return;
    _readyToDismiss = true;
    if (widget.canDismiss) _beginFadeOut();
  }

  void _beginFadeOut() {
    if (!mounted || _isFading) return;
    setState(() => _isFading = true);
    final noAnim = MediaQuery.disableAnimationsOf(context);
    _removeTimer = Timer(noAnim ? Duration.zero : _fadeDuration, () {
      if (!mounted) return;
      setState(() => _visible = false);
      widget.onDismissed?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    final noAnim = MediaQuery.disableAnimationsOf(context);
    return AnimatedOpacity(
      opacity: _isFading ? 0.0 : 1.0,
      duration: noAnim ? Duration.zero : _fadeDuration,
      curve: Curves.easeOutCubic,
      child: IgnorePointer(
        child: ColoredBox(
          color: _bg,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Subtle ambient coral glow behind the icon
              Center(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _coral.withValues(alpha: 0.22),
                        _coral.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FadeTransition(
                      opacity: _contentOpacity,
                      child: ScaleTransition(
                        scale: _scaleAnim,
                        child: Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            boxShadow: [
                              BoxShadow(
                                color: _coral.withValues(alpha: 0.28),
                                blurRadius: 32,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: SvgPicture.asset(
                            StartupSplash.iconAsset,
                            key: const ValueKey('startup-splash-logo'),
                            width: 112,
                            height: 112,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FadeTransition(
                      opacity: _contentOpacity,
                      child: SlideTransition(
                        position: _textSlide,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Melos',
                              style: TextStyle(
                                color: _cream,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'MUSIC PLAYER',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2.8,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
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
