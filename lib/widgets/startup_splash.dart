import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class StartupSplash extends StatefulWidget {
  const StartupSplash({
    this.canDismiss = true,
    this.onDismissed,
    this.prebuiltController,
    super.key,
  });

  final bool canDismiss;
  final VoidCallback? onDismissed;

  /// An already-configured [WebViewController] built before [runApp] so the
  /// SVG starts loading before the first Flutter frame.  When provided the
  /// widget skips its own controller setup and listens for the page-finished
  /// event that the pre-builder already registered.
  final WebViewController? prebuiltController;

  static const _svgAsset = 'assets/images/melos-splash-animated.svg';
  static String? _cachedSvg;
  static Future<String>? _svgLoadFuture;

  // ── Pre-build state shared between [prepare] and the widget ────────────────

  /// Set to true by [prepare] when [onPageFinished] fires on the pre-built
  /// controller, so the widget can skip the cover immediately on first build.
  static bool _prebuiltPageReady = false;

  /// Completer resolved by [prepare] when the page finishes loading; the
  /// widget awaits it only if the page hasn't loaded yet when it mounts.
  static Completer<void>? _prebuiltReadyCompleter;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Loads the SVG asset into memory.  Call once in [main] before [runApp].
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

  /// Creates and configures a [WebViewController], loads the SVG HTML, and
  /// returns it so it can be passed into this widget via [prebuiltController].
  ///
  /// Call after [preloadSvg] in [main] but before [runApp].  The WebView
  /// begins rendering while Flutter's engine is still starting up, so by the
  /// time the first frame is painted the page is already (or almost) ready.
  static Future<WebViewController?> prepare() async {
    if (WebViewPlatform.instance == null) return null;

    _prebuiltReadyCompleter = Completer<void>();

    final controller = WebViewController();
    await Future.wait<void>([
      // JS must be enabled so CSS @keyframe animations run inside the SVG.
      controller.setJavaScriptMode(JavaScriptMode.unrestricted),
      controller.setBackgroundColor(const Color(0xFF14142B)),
      controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _prebuiltPageReady = true;
            if (!(_prebuiltReadyCompleter?.isCompleted ?? true)) {
              _prebuiltReadyCompleter!.complete();
            }
          },
          onWebResourceError: (_) {
            // Let the widget's fallback timer handle this.
            if (!(_prebuiltReadyCompleter?.isCompleted ?? true)) {
              _prebuiltReadyCompleter!.completeError(
                StateError('WebView resource error during pre-build'),
              );
            }
          },
        ),
      ),
    ]);

    final svg = await preloadSvg();
    await controller.loadHtmlString(_buildHtml(svg));
    return controller;
  }

  /// Builds the HTML page that hosts the animated SVG.
  ///
  /// All animated elements start with [animation-play-state:paused] so the
  /// clock does not tick while the WebView warms up behind the cover.
  /// Flutter calls [runSplashAnimation] via JS once the cover is removed,
  /// which resets every animation to t=0 and unpauses them — guaranteeing the
  /// user always sees the full sequence from the beginning.
  static String _buildHtml(String svg) => '''<!doctype html>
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
    }
    /* Pause all animated elements on load — Flutter unpauses them via JS
       the moment the cover lifts, so the user always sees the full sequence. */
    .m, .n, .w {
      animation-play-state: paused;
    }
    @media (prefers-reduced-motion: reduce) {
      .m, .n, .w { animation: none !important; }
    }
  </style>
</head>
<body>
<div class="svg-container">
$svg
</div>
<script>
// Called by Flutter (via runJavaScript) once the cover is lifted.
function runSplashAnimation() {
  var els = document.querySelectorAll('.m, .n, .w');
  els.forEach(function(el) {
    // Reset by cloning the node — this restarts the animation from t=0.
    var clone = el.cloneNode(true);
    el.parentNode.replaceChild(clone, el);
  });
  // A second pass to un-pause in case cloneNode preserves computed style.
  document.querySelectorAll('.m, .n, .w').forEach(function(el) {
    el.style.animationPlayState = 'running';
  });
}
</script>
</body>
</html>
''';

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

    final prebuilt = widget.prebuiltController;

    if (prebuilt != null) {
      // ── Fast path: controller already prepared before runApp ──────────────
      _controller = prebuilt;

      if (StartupSplash._prebuiltPageReady) {
        // Page finished loading before the widget even mounted — skip cover
        // and kick off the animation immediately on the first frame.
        _isPageReady = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _controller?.runJavaScript('runSplashAnimation()').ignore();
          _scheduleDismiss();
        });
      } else {
        // Page is still loading; wait for the pre-built completer.
        _fallbackTimer = Timer(_fallbackTimeout, _handleFallbackTimeout);
        final completer = StartupSplash._prebuiltReadyCompleter;
        if (completer != null) {
          completer.future.then(
            (_) => _handlePageFinished(),
            onError: (Object _, StackTrace __) => _handleFallbackTimeout(),
          );
        }
        // Also attach a navigation delegate so onPageFinished fires into this
        // widget if the completer path is missed for any reason.
        prebuilt.setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) => _handlePageFinished(),
            onWebResourceError: (error) => _reportLoadError(
              StateError(
                'Unable to load animated splash: ${error.description}',
              ),
              StackTrace.current,
            ),
          ),
        );
      }
      return;
    }

    // ── Slow path: no pre-built controller (e.g., WebView not available) ───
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

  // ── Slow-path WebView setup ────────────────────────────────────────────────

  Future<void> _configureWebView(WebViewController controller) async {
    try {
      final svgFuture = StartupSplash.preloadSvg();
      await Future.wait<void>([
        controller.setJavaScriptMode(JavaScriptMode.unrestricted),
        controller.setBackgroundColor(_backgroundColor),
        controller.setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) => _handlePageFinished(),
            onWebResourceError: (error) => _reportLoadError(
              StateError(
                'Unable to load animated splash: ${error.description}',
              ),
              StackTrace.current,
            ),
          ),
        ),
      ]);
      final svg = await svgFuture;
      if (!mounted) return;
      await controller.loadHtmlString(StartupSplash._buildHtml(svg));
    } catch (error, stackTrace) {
      _reportLoadError(error, stackTrace);
    }
  }

  // ── Event handlers ─────────────────────────────────────────────────────────

  void _handlePageFinished() {
    if (!mounted) return;
    _fallbackTimer?.cancel();
    // Fire the JS that resets and unpauses all CSS animations from t=0.
    // This runs before the cover is removed so the animation clock starts
    // exactly when the user first sees the SVG.
    _controller?.runJavaScript('runSplashAnimation()').ignore();
    if (!_isPageReady) {
      setState(() => _isPageReady = true);
    }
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

  // ── Build ──────────────────────────────────────────────────────────────────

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
                // Cover shown while WebView warms up — prevents white flash.
                // Hidden as soon as onPageFinished fires.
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
