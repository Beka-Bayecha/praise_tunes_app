import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class StartupSplash extends StatefulWidget {
  const StartupSplash({this.canDismiss = true, this.onDismissed, super.key});

  final bool canDismiss;
  final VoidCallback? onDismissed;

  static const _svgAsset = 'assets/images/melos-splash-animated.svg';
  static String? _cachedSvg;
  static Future<String>? _svgLoadFuture;

  /// Preloads the animated splash SVG asset so the WebView loads it without
  /// waiting on asset I/O after the first frame.
  static Future<String> preloadSvg() {
    final cached = _cachedSvg;
    if (cached != null) return Future.value(cached);
    return _svgLoadFuture ??= rootBundle.loadString(_svgAsset).then(
      (svg) {
        _cachedSvg = svg;
        return svg;
      },
      onError: (Object error, StackTrace stackTrace) {
        _svgLoadFuture = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash> {
  static const _backgroundColor = Color(0xFF14142B);
  static const _displayDuration = Duration(seconds: 4);
  static const _fadeDuration = Duration(milliseconds: 250);
  static const _removalDelay = Duration(milliseconds: 270);
  static const _fallbackTimeout = Duration(seconds: 8);

  late final WebViewController? _controller;
  Timer? _dismissTimer;
  Timer? _fadeTimer;
  Timer? _fallbackTimer;
  bool _isPageReady = false;
  bool _animationFinished = false;
  bool _isFading = false;
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    if (WebViewPlatform.instance == null) {
      _controller = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _completeAnimation();
      });
      return;
    }

    final controller = WebViewController();
    _controller = controller;
    _fallbackTimer = Timer(_fallbackTimeout, _handleFallbackTimeout);
    unawaited(_configureWebView(controller));
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _fadeTimer?.cancel();
    _fallbackTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StartupSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.canDismiss && _animationFinished && !_isFading) {
      _beginFadeOut();
    }
  }

  Future<void> _configureWebView(WebViewController controller) async {
    try {
      final svgFuture = StartupSplash.preloadSvg();
      // JavaScript must be enabled so CSS @keyframe animations inside the
      // SVG run on both Android WebView and WKWebView (iOS).
      await Future.wait<void>([
        controller.setJavaScriptMode(JavaScriptMode.unrestricted),
        controller.setBackgroundColor(_backgroundColor),
        controller.setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) => _handlePageFinished(),
            onWebResourceError: (error) => _reportLoadError(
              StateError('Unable to load animated splash: ${error.description}'),
              StackTrace.current,
            ),
          ),
        ),
      ]);
      final svg = await svgFuture;
      if (!mounted) return;
      await controller.loadHtmlString(_htmlForSvg(svg));
    } catch (error, stackTrace) {
      _reportLoadError(error, stackTrace);
    }
  }

  String _htmlForSvg(String svg) =>
      '''<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
  <style>
    * { box-sizing: border-box; }
    html, body {
      width: 100%;
      height: 100%;
      margin: 0;
      padding: 0;
      overflow: hidden;
      overscroll-behavior: none;
      -webkit-user-select: none;
      user-select: none;
      background: #14142B;
    }
    .svg-container {
      display: flex;
      align-items: center;
      justify-content: center;
      width: 100%;
      height: 100%;
    }
    svg {
      display: block;
      width: 100%;
      height: 100%;
      /* Ensure CSS keyframe animations are running (not paused by browser) */
      animation-play-state: running;
      will-change: transform, opacity;
    }
    /* Respect system reduced-motion preference */
    @media (prefers-reduced-motion: reduce) {
      svg * { animation: none !important; }
    }
  </style>
</head>
<body>
<div class="svg-container">
$svg
</div>
</body>
</html>
''';

  void _handlePageFinished() {
    if (!mounted) return;
    _fallbackTimer?.cancel();
    if (!_isPageReady) {
      setState(() => _isPageReady = true);
    }
    // Start the exact 4-second visibility timer once the SVG page is visible.
    _scheduleDismiss();
  }

  void _handleFallbackTimeout() {
    if (!mounted || _dismissTimer != null) return;
    _completeAnimation();
  }

  void _reportLoadError(Object error, StackTrace stackTrace) {
    _fallbackTimer?.cancel();
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'Melos startup splash',
      ),
    );
    _scheduleDismiss();
  }

  void _scheduleDismiss() {
    if (!mounted || _dismissTimer != null) return;
    _dismissTimer = Timer(_displayDuration, _completeAnimation);
  }

  void _completeAnimation() {
    if (!mounted || _animationFinished) return;
    _fallbackTimer?.cancel();
    if (widget.canDismiss) {
      setState(() {
        _animationFinished = true;
        _isFading = true;
      });
      _scheduleRemoval();
    } else {
      setState(() => _animationFinished = true);
    }
  }

  void _beginFadeOut() {
    if (!mounted || _isFading) return;
    setState(() => _isFading = true);
    _scheduleRemoval();
  }

  void _scheduleRemoval() {
    if (_fadeTimer != null) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    _fadeTimer = Timer(
      disableAnimations ? Duration.zero : _removalDelay,
      () {
        if (!mounted) return;
        setState(() => _isVisible = false);
        widget.onDismissed?.call();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_isVisible || controller == null) {
      return const SizedBox.shrink();
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedOpacity(
      opacity: _isFading ? 0 : 1,
      duration: disableAnimations ? Duration.zero : _fadeDuration,
      curve: Curves.easeOutCubic,
      child: IgnorePointer(
        child: SizedBox.expand(
          child: ColoredBox(
            color: _backgroundColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                WebViewWidget(
                  key: const ValueKey('startup-svg-webview'),
                  controller: controller,
                ),
                if (!_isPageReady)
                  const ColoredBox(
                    key: ValueKey('startup-splash-cover'),
                    color: _backgroundColor,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
