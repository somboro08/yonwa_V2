import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onComplete;
  const SplashScreen({super.key, required this.onComplete});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _logoSlide, _wordSlide;
  late final Animation<double> _logoFade, _wordFade;
  bool _didComplete = false;
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
    _logoSlide = Tween<Offset>(begin: const Offset(0, 0.85), end: Offset.zero).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.04, 0.48, curve: Curves.easeOutCubic)));
    _logoFade = CurvedAnimation(parent: _controller, curve: const Interval(0.04, 0.32, curve: Curves.easeOut));
    _wordSlide = Tween<Offset>(begin: const Offset(0, 0.75), end: Offset.zero).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.34, 0.82, curve: Curves.easeOutCubic)));
    _wordFade = CurvedAnimation(parent: _controller, curve: const Interval(0.34, 0.62, curve: Curves.easeOut));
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
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: Center(child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
      SlideTransition(position: _logoSlide, child: FadeTransition(opacity: _logoFade, child: Container(
        width: 48, height: 48, padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(color: const Color(0xFFFFF4E4), shape: BoxShape.circle, border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.16))),
        child: Image.asset('assets/images/yonwa_logo_transparent.png', fit: BoxFit.contain),
      ))),
      const SizedBox(width: 11),
      SlideTransition(position: _wordSlide, child: FadeTransition(opacity: _wordFade, child: const Text('YONWA', style: TextStyle(color: Color(0xFF111827), fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: 1.5)))),
    ])),
  );
}
