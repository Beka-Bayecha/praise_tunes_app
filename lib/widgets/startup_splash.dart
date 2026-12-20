import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Full-screen splash that shows the Melos icon on a dark background.
///
/// The icon appears on the very first frame (no WebView, no animation delay).
/// After 4 seconds it fades out and [onDismissed] is called.
class StartupSplash extends StatefulWidget {
  const StartupSplash({
    this.canDismiss = true,
    this.onDismissed,
    super.key,
  });

  final bool canDismiss;
  final VoidCallback? onDismissed;

  /// No-op stubs kept so call-sites in main.dart compile unchanged.
  static Future<void> preloadSvg() async {}
  static Future<Object?> prepare() async => null;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  static const _bg           = Color(0xFF14142B);
  static const _showDuration = Duration(seconds: 4);
  static const _fadeDuration = Duration(milliseconds: 300);
  static const _removeDelay  = Duration(milliseconds: 320);

  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  Timer? _showTimer;
  Timer? _removeTimer;
  bool   _done    = false;
  bool   _visible = true;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: _fadeDuration);
    _fadeAnim = Tween(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut),
    );
    _showTimer = Timer(_showDuration, _onShowComplete);
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _removeTimer?.cancel();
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
    _fadeCtrl.forward().then((_) {
      if (!mounted) return;
      final noAnim = MediaQuery.disableAnimationsOf(context);
      _removeTimer = Timer(noAnim ? Duration.zero : _removeDelay, () {
        if (!mounted) return;
        setState(() => _visible = false);
        widget.onDismissed?.call();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _fadeAnim,
      builder: (context, _) => Opacity(
        opacity: _fadeAnim.value,
        child: IgnorePointer(
          child: ColoredBox(
            color: _bg,
            child: SizedBox.expand(
              child: Center(
                child: Image.asset(
                  'assets/images/melos_app_icon.png',
                  width: 160,
                  height: 160,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
