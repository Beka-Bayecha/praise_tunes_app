import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key});

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _introController;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _brandOpacity;
  late final Animation<Offset> _brandOffset;
  late final Animation<double> _taglineOpacity;
  Timer? _dismissTimer;
  bool _isFading = false;
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _logoOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0, 0.32, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.82, end: 1).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0, 0.72, curve: Curves.easeOutBack),
      ),
    );
    _brandOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.18, 0.52, curve: Curves.easeOut),
    );
    _brandOffset = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.16, 0.72, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.4, 0.78, curve: Curves.easeOut),
    );
    _introController.forward();
    _dismissTimer = Timer(const Duration(milliseconds: 2100), () {
      if (mounted) setState(() => _isFading = true);
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations || !_isVisible) {
      return const SizedBox.shrink();
    }

    final logoSize = math.min(
      224.0,
      MediaQuery.sizeOf(context).width * 0.56,
    );

    return AnimatedOpacity(
      opacity: _isFading ? 0 : 1,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      onEnd: () {
        if (_isFading && mounted) setState(() => _isVisible = false);
      },
      child: IgnorePointer(
        child: SizedBox.expand(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF030718), Color(0xFF07194C), Color(0xFF020510)],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: -90,
                  right: -80,
                  child: _ambientGlow(
                    size: 300,
                    color: const Color(0x5500C9FF),
                  ),
                ),
                Positioned(
                  bottom: -120,
                  left: -95,
                  child: _ambientGlow(
                    size: 340,
                    color: const Color(0x444230FF),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FadeTransition(
                      opacity: _logoOpacity,
                      child: ScaleTransition(
                        scale: _logoScale,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(38),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x6600BFFF),
                                blurRadius: 38,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(38),
                            child: Image.asset(
                              'assets/images/praisetunes_app_icon.png',
                              key: const ValueKey('startup-splash-logo'),
                              width: logoSize,
                              height: logoSize,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    FadeTransition(
                      opacity: _brandOpacity,
                      child: SlideTransition(
                        position: _brandOffset,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [
                              Color(0xFFFFFFFF),
                              Color(0xFFA8F5FF),
                              Color(0xFFFFD780),
                            ],
                          ).createShader(bounds),
                          child: const Text(
                            'PraiseTunes',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FadeTransition(
                      opacity: _taglineOpacity,
                      child: const Text(
                        'WORSHIP  •  PRAISE  •  MUSIC',
                        style: TextStyle(
                          color: Color(0xFFC4D9FF),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    AnimatedBuilder(
                      animation: _introController,
                      builder: (context, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: List.generate(5, (index) {
                          final progress =
                              _introController.value * math.pi * 2 +
                              index * 0.85;
                          final height = 7 + (math.sin(progress) + 1) * 7;
                          return Container(
                            width: 3,
                            height: height,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: index == 2
                                  ? const Color(0xFFFFD166)
                                  : const Color(0xFF4DE7FF),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x8800CFFF),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ambientGlow({required double size, required Color color}) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      );
}
