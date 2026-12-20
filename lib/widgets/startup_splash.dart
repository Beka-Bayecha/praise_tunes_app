import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen splash rendered entirely on the Flutter raster thread.
///
/// Uses [flutter_svg] to paint the logo on frame 1 — no WebView, no warm-up
/// gap, no blank screen.
///
/// flutter_svg does not run CSS @keyframe animations; it renders the SVG in
/// its final (fully-visible) state immediately.  The three entry animations
/// (M draw-in, dot drop, word slide) are reproduced in Flutter so the user
/// sees the same sequence as the original design.
///
/// Schedule:
///   0.20 s  — M path fades / draws in       (1.0 s, easeInOut)
///   1.10 s  — orange dot drops with bounce  (0.7 s, easeOut)
///   1.60 s  — "Melos" word slides in        (0.6 s, easeOut)
///   4.00 s  — fade out                      (0.25 s)
class StartupSplash extends StatefulWidget {
  const StartupSplash({
    this.canDismiss = true,
    this.onDismissed,
    this.prebuiltController, // kept for API compat — WebView removed
    super.key,
  });

  final bool canDismiss;
  final VoidCallback? onDismissed;
  final Object? prebuiltController; // ignored

  static const _svgAsset = 'assets/images/melos-splash-animated.svg';

  /// Pre-warms the SVG into the flutter_svg cache before [runApp].
  static Future<void> preloadSvg() async {
    try {
      final data  = await rootBundle.load(_svgAsset);
      final loader = SvgBytesLoader(data.buffer.asUint8List());
      await svg.cache.putIfAbsent(
        loader.cacheKey(null),
        () => loader.loadBytes(null),
      );
    } catch (_) {
      // Non-fatal — the asset will be loaded on first build instead.
    }
  }

  /// No-op — kept so [main.dart] compiles unchanged.
  static Future<Object?> prepare() async => null;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

// ─────────────────────────────────────────────────────────────────────────────

class _StartupSplashState extends State<StartupSplash>
    with TickerProviderStateMixin {
  static const _bg = Color(0xFF14142B);

  // Timing mirrors the original CSS exactly.
  static const _mDelay    = Duration(milliseconds: 200);
  static const _mDur      = Duration(milliseconds: 1000);
  static const _nDelay    = Duration(milliseconds: 1100);
  static const _nDur      = Duration(milliseconds: 700);
  static const _wDelay    = Duration(milliseconds: 1600);
  static const _wDur      = Duration(milliseconds: 600);
  static const _showDur   = Duration(seconds: 4);
  static const _fadeDur   = Duration(milliseconds: 250);
  static const _removeDelay = Duration(milliseconds: 270);

  // Three entry controllers + one exit controller.
  late final AnimationController _mCtrl;
  late final AnimationController _nCtrl;
  late final AnimationController _wCtrl;
  late final AnimationController _fadeCtrl;

  // M: fades in
  late final Animation<double> _mOpacity;

  // Dot: fades in + drops from above with overshoot
  late final Animation<double> _nOpacity;
  late final Animation<double> _nDy; // fraction of drop distance

  // Word: fades in + slides from left
  late final Animation<double> _wOpacity;
  late final Animation<double> _wDx; // fraction of slide distance

  Timer? _showTimer;
  Timer? _removeTimer;
  bool _done    = false;
  bool _visible = true;

  @override
  void initState() {
    super.initState();

    _mCtrl    = AnimationController(vsync: this, duration: _mDur);
    _nCtrl    = AnimationController(vsync: this, duration: _nDur);
    _wCtrl    = AnimationController(vsync: this, duration: _wDur);
    _fadeCtrl = AnimationController(vsync: this, duration: _fadeDur);

    // M opacity: 0→1 in first 5% of the 1 s run, then stays 1.
    _mOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 5),
      TweenSequenceItem(tween: ConstantTween(1.0),           weight: 95),
    ]).animate(_mCtrl);

    // Dot opacity: 0→1 in first 55% of 0.7 s, then stays 1.
    _nOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 55),
      TweenSequenceItem(tween: ConstantTween(1.0),           weight: 45),
    ]).animate(_nCtrl);

    // Dot vertical position (normalised):
    //   0% → -1.0 (fully above), 55% → 0.0, 75% → −0.167 (overshoot), 100% → 0.0
    _nDy = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: -1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -0.167)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.167, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
    ]).animate(_nCtrl);

    // Word: opacity 0→1, horizontal offset -1.0→0.0.
    _wOpacity = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _wCtrl, curve: Curves.easeOut),
    );
    _wDx = Tween(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _wCtrl, curve: Curves.easeOut),
    );

    // Kick off the staggered sequence.
    Future.delayed(_mDelay, () { if (mounted) _mCtrl.forward(); });
    Future.delayed(_nDelay, () { if (mounted) _nCtrl.forward(); });
    Future.delayed(_wDelay, () { if (mounted) _wCtrl.forward(); });
    _showTimer = Timer(_showDur, _onShowComplete);
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _removeTimer?.cancel();
    _mCtrl.dispose();
    _nCtrl.dispose();
    _wCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StartupSplash old) {
    super.didUpdateWidget(old);
    if (widget.canDismiss && _done && _fadeCtrl.isDismissed) {
      _startFade();
    }
  }

  void _onShowComplete() {
    if (!mounted || _done) return;
    _done = true;
    if (widget.canDismiss) _startFade();
  }

  void _startFade() {
    if (!mounted || !_fadeCtrl.isDismissed) return;
    _fadeCtrl.forward().then((_) => _scheduleRemove());
  }

  void _scheduleRemove() {
    if (_removeTimer != null || !mounted) return;
    final noAnim = MediaQuery.disableAnimationsOf(context);
    _removeTimer = Timer(noAnim ? Duration.zero : _removeDelay, () {
      if (!mounted) return;
      setState(() => _visible = false);
      widget.onDismissed?.call();
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    // SVG viewBox: 600 × 1067
    // The dot is at SVG-y ≈ 568 (424 + 12.1 + 737×0.179).
    // Its CSS drop is 420 SVG units.
    // The word slide is 18 SVG units to the left.
    const svgW = 600.0;
    const svgH = 1067.0;
    const dotDropSvg  = 420.0;
    const wordSlideSvg = 18.0;

    return AnimatedBuilder(
      animation: Listenable.merge([_mCtrl, _nCtrl, _wCtrl, _fadeCtrl]),
      builder: (context, _) => Opacity(
        opacity: (1.0 - _fadeCtrl.value).clamp(0.0, 1.0),
        child: IgnorePointer(
          child: ColoredBox(
            color: _bg,
            child: LayoutBuilder(
              builder: (context, box) {
                final scale     = box.maxWidth / svgW;
                final drawH     = svgH * scale;
                final dotDrop   = dotDropSvg * scale;
                final wordSlide = wordSlideSvg * scale;

                // The SVG is centered vertically if screen is taller than drawH.
                final vOffset = ((box.maxHeight - drawH) / 2).clamp(0.0, double.infinity);

                return SizedBox.expand(
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // ── Dark background (always visible, frame 1) ──────────
                      const Positioned.fill(child: ColoredBox(color: _bg)),

                      // ── Static SVG positioned centred ─────────────────────
                      // flutter_svg renders all paths in their final state.
                      // We control visibility of the three animated parts by
                      // placing opaque covers on top and fading them away.
                      Positioned(
                        left: 0,
                        top: vOffset,
                        width: box.maxWidth,
                        height: drawH,
                        child: SvgPicture.asset(
                          StartupSplash._svgAsset,
                          width: box.maxWidth,
                          height: drawH,
                          fit: BoxFit.fill,
                        ),
                      ),

                      // ── Cover 1: hides the M path, fades away as it draws in
                      Positioned(
                        left: 0,
                        top: vOffset,
                        width: box.maxWidth,
                        height: drawH,
                        child: Opacity(
                          opacity: (1.0 - _mOpacity.value).clamp(0.0, 1.0),
                          child: const ColoredBox(color: _bg),
                        ),
                      ),

                      // ── Cover 2: hides the dot, slides it in from above ────
                      // We render the SVG again (which includes the dot at its
                      // natural position) and translate it.  A bg-colored rect
                      // behind clips any part that goes above the splash area.
                      Positioned(
                        left: 0,
                        top: vOffset + _nDy.value * dotDrop,
                        width: box.maxWidth,
                        height: drawH,
                        child: Opacity(
                          opacity: _nOpacity.value.clamp(0.0, 1.0),
                          child: SvgPicture.asset(
                            StartupSplash._svgAsset,
                            width: box.maxWidth,
                            height: drawH,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),

                      // ── Cover 3: hides the word, slides it in from the left ─
                      Positioned(
                        left: _wDx.value * wordSlide,
                        top: vOffset,
                        width: box.maxWidth,
                        height: drawH,
                        child: Opacity(
                          opacity: _wOpacity.value.clamp(0.0, 1.0),
                          child: SvgPicture.asset(
                            StartupSplash._svgAsset,
                            width: box.maxWidth,
                            height: drawH,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
