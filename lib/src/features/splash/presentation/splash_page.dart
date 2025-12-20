import 'dart:async';
import 'package:flutter/material.dart';
import 'package:krushida/src/features/auth/presentation/login_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPalette {
  static const Color darkForest = Color(0xFF183A2D);
  static const Color primaryGreen = Color(0xFF2E7D32);
  static const Color softCrop = Color(0xFF5FA777);

  static const Color cardBackground = Color(0xFFF7F7F2);
  static const Color titleWhite = Color(0xFFFFFFFF);
  static const Color taglineGold = Color(0xFFE6B566);
  static const Color subtleMint = Color(0xFFDDEFE0);
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  // Smooth but not too fast
  static const _animationDuration = Duration(milliseconds: 2300);
  static const _postAnimationDelay = Duration(milliseconds: 300);

  late final AnimationController _controller;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _contentFade;
  late final Animation<Offset> _taglineSlide;
  late final Animation<double> _bottomFade;

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: _animationDuration,
    );

    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOutQuad),
    );

    _logoScale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.40, curve: Curves.easeOutCubic),
    );

    _contentFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.85, curve: Curves.easeIn),
    );

    _taglineSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.35, 0.95, curve: Curves.easeOutQuad),
      ),
    );

    _bottomFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1.0, curve: Curves.easeIn),
    );

    _controller.forward();

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_hasNavigated) {
        _hasNavigated = true;
        Future.delayed(_postAnimationDelay, _goToLogin);
      }
    });
  }

  void _goToLogin() {
    if (!mounted) return;

    // 👇 Smooth fade transition to LoginPage
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return const LoginPage();
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double logoSize = (size.shortestSide * 0.26).clamp(90.0, 135.0);

    return Scaffold(
      backgroundColor: _SplashPalette.darkForest,
      body: SizedBox.expand(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _SplashPalette.darkForest,
                _SplashPalette.primaryGreen,
                _SplashPalette.softCrop,
              ],
              stops: [0.0, 0.5, 1.0],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // LOGO CARD
                  FadeTransition(
                    opacity: _logoFade,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.9,
                        end: 1.0,
                      ).animate(_logoScale),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _SplashPalette.cardBackground,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.16),
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/branding/krushida_logo.png',
                          height: logoSize,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // APP NAME
                  FadeTransition(
                    opacity: _contentFade,
                    child: const Text(
                      'कृषिदा',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: _SplashPalette.titleWhite,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // TAGLINE
                  SlideTransition(
                    position: _taglineSlide,
                    child: FadeTransition(
                      opacity: _contentFade,
                      child: const Text(
                        'शेतीसाठी सर्व काही – कृषिदा सोबत',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: _SplashPalette.taglineGold,
                          height: 1.4,
                          letterSpacing: 0.35,
                        ),
                      ),
                    ),
                  ),

                  const Spacer(flex: 3),

                  // LOADER + FOOTER
                  FadeTransition(
                    opacity: _bottomFade,
                    child: Column(
                      children: [
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _SplashPalette.subtleMint,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'कृषकांसाठी • कृषकांसोबत 🌱',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: _SplashPalette.subtleMint.withOpacity(0.9),
                            letterSpacing: 0.55,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
