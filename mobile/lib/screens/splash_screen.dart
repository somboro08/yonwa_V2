import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/yonwa_splash_painter.dart';

/// Splash YONWA plein écran, avec une animation de six secondes.
class SplashScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const SplashScreen({super.key, required this.onComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _imageOpacity;
  late final Animation<double> _imageScale;
  late final Animation<double> _brandOpacity;
  late final Animation<double> _logoOffset;
  late final Animation<double> _wordmarkOffset;
  late final Animation<double> _exitOpacity;
  bool _didComplete = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    );
    _imageOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.12, curve: Curves.easeInOutCubic),
    );
    _imageScale = Tween<double>(begin: 1, end: 1.035).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.12, 0.47, curve: Curves.easeInOutCubic),
      ),
    );
    _brandOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.04, 0.17, curve: Curves.easeOutCubic),
    );
    _logoOffset = Tween<double>(begin: 12, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.12, 0.47, curve: Curves.easeInOutCubic),
      ),
    );
    // Dépassement de 14 px, léger retour de 2 px, puis position finale.
    _wordmarkOffset = TweenSequence<double>([
      TweenSequenceItem<double>(
        tween: ConstantTween<double>(0),
        weight: 220,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: 14.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 14.0, end: -2.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -2.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 20,
      ),
      TweenSequenceItem<double>(
        tween: ConstantTween<double>(0),
        weight: 680,
      ),
    ]).animate(_controller);
    _exitOpacity = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.925, 1, curve: Curves.easeInOutCubic),
      ),
    );

    _controller.forward().whenComplete(_completeSplash);
  }

  void _completeSplash() {
    if (!mounted || _didComplete) return;
    _didComplete = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _controller.dispose();
    // L'application retrouve ses barres système après la sortie du splash.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final imageHeight = size.height * 0.50;
    final logoWidth = size.width * 0.16;
    final logoHeight = logoWidth * 1.20;
    final wordmarkFontSize = size.width * 0.108;
    final boundary = imageHeight;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SizedBox.expand(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Opacity(
            opacity: _exitOpacity.value,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.white),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: imageHeight,
                  child: RepaintBoundary(
                    child: ClipRect(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          FadeTransition(
                            opacity: _imageOpacity,
                            child: Transform.scale(
                              scale: _imageScale.value,
                              alignment: Alignment.center,
                              child: Image.asset(
                                'assets/images/yonwa_cultural_image_dusty.png',
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                          // L'image fournie possède un fondu sombre imprimé dans
                          // ses pixels. Ce masque blanc le remplace par une brume.
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: imageHeight * 0.23,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [0, 0.34, 0.72, 1],
                                  colors: [
                                    Color(0x00FFFFFF),
                                    Color(0xA6FFFFFF),
                                    Color(0xF2FFFFFF),
                                    Colors.white,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: imageHeight * 0.20,
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: YonwaSplashPainter(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: boundary - logoHeight + 1,
                  left: (size.width - logoWidth) / 2,
                  width: logoWidth,
                  height: logoHeight,
                  child: FadeTransition(
                    opacity: _brandOpacity,
                    child: Transform.translate(
                      offset: Offset(0, _logoOffset.value),
                      child: RepaintBoundary(
                        child: Image.asset(
                          'assets/images/yonwa_logo_transparent.png',
                          width: logoWidth,
                          height: logoHeight,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: boundary + 21,
                  left: 0,
                  right: 0,
                  child: FadeTransition(
                    opacity: _brandOpacity,
                    child: Transform.translate(
                      offset: Offset(0, _wordmarkOffset.value),
                      child: Text(
                        'YONWA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: const Color(0xFFD87E18),
                          fontSize: wordmarkFontSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: size.width * 0.008,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
