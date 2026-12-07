import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key});

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash> {
  static const _backgroundColor = Color(0xFF14142B);
  static const _svgAsset = 'assets/images/melos-splash-animated.svg';

  late final WebViewController? _controller;
  Timer? _dismissTimer;
  bool _isFading = false;
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    if (WebViewPlatform.instance == null) {
      _controller = null;
      return;
    }

    final controller = WebViewController();
    _controller = controller;
    unawaited(_configureWebView(controller));
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  Future<void> _configureWebView(WebViewController controller) async {
    try {
      await controller.setJavaScriptMode(JavaScriptMode.disabled);
      await controller.setBackgroundColor(_backgroundColor);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _scheduleDismiss(),
          onWebResourceError: (error) => _reportLoadError(
            StateError('Unable to load animated splash: ${error.description}'),
            StackTrace.current,
          ),
        ),
      );
      final svg = await rootBundle.loadString(_svgAsset);
      await controller.loadHtmlString(_htmlForSvg(svg));
    } catch (error, stackTrace) {
      _reportLoadError(error, stackTrace);
    }
  }

  String _htmlForSvg(String svg) =>
      '''
<!doctype html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
  <style>
    html, body {
      width: 100%;
      height: 100%;
      margin: 0;
      overflow: hidden;
      background: #14142B;
    }
    svg {
      display: block;
      width: 100%;
      height: 100%;
    }
  </style>
</head>
<body>
$svg
</body>
</html>
''';

  void _reportLoadError(Object error, StackTrace stackTrace) {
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
    _dismissTimer = Timer(const Duration(milliseconds: 2400), _beginFadeOut);
  }

  void _beginFadeOut() {
    if (mounted) setState(() => _isFading = true);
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
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      onEnd: () {
        if (_isFading && mounted) setState(() => _isVisible = false);
      },
      child: IgnorePointer(
        child: SizedBox.expand(
          child: ColoredBox(
            color: _backgroundColor,
            child: WebViewWidget(
              key: const ValueKey('startup-svg-webview'),
              controller: controller,
            ),
          ),
        ),
      ),
    );
  }
}
