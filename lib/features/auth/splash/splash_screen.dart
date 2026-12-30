import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../onboarding/onboarding_status.dart';
import '../onboarding/polaroid_onboarding.dart';
import '../signup/signup_screen.dart';

class Splash extends StatefulWidget {
  const Splash({super.key});

  @override
  State<Splash> createState() => _SplashState();
}

enum _Stage { opening, deal, onboarding, wave, trail, signup }

class _SplashState extends State<Splash> with TickerProviderStateMixin {
  static const photoDeal = Duration(milliseconds: 1400);
  static const risingWave = Duration(milliseconds: 1400);
  static const infinityTrail = Duration(milliseconds: 1400);

  late final _introController = AnimationController(
    vsync: this, duration: const Duration(seconds: 3),
  );
  late final _scaleAnimation = _introController.drive(
    CurveTween(curve: Curves.easeOutBack),
  );
  late final _fadeAnimation = _introController.drive(
    CurveTween(curve: Curves.easeIn),
  );
  late final AnimationController _deal;
  late final AnimationController _exit;

  @override
  void initState() {
    super.initState();
    _deal = AnimationController(vsync: this, duration: photoDeal);
    _exit = AnimationController(vsync: this, duration: infinityTrail);
  }

  _Stage _stage = _Stage.opening;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _launch();
  }

  Future<void> _warmUp() async {
    const preview = bool.fromEnvironment('LOSTLOOP_PREVIEW_ONBOARDING');
    final first = (kDebugMode && preview) ||
        await OnboardingStatus.shouldShow();
    if (!mounted) return;
    _first = first;
    final images = first
        ? [PolaroidOnboarding.artwork, PolaroidOnboarding.foundArtwork]
        : ['assets/images/signup-bg.png'];
    await Future.wait(images.map((name) => precacheImage(AssetImage(name), context)));
  }

  bool _first = false;

  Future<void> _launch() async {
    final warmUp = _warmUp();
    if (MediaQuery.disableAnimationsOf(context)) {
      _introController.value = 1;
    } else {
      await _introController.forward();
      if (!mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    await warmUp;
    if (!mounted) return;
    if (_first) {
      setState(() => _stage = _Stage.deal);
      await _play(_deal);
      if (mounted) setState(() => _stage = _Stage.onboarding);
    } else {
      await _enterSignup(false);
    }
  }

  Future<void> _play(AnimationController controller) async {
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
      return;
    }
    await controller.forward();
  }

  Future<void> _enterSignup(bool fromMap) async {
    if (!mounted) return;
    if (fromMap && _stage != _Stage.onboarding) return;
    _exit.duration = fromMap ? risingWave : infinityTrail;
    setState(() => _stage = fromMap ? _Stage.wave : _Stage.trail);
    if (fromMap) OnboardingStatus.complete();
    await _play(_exit);
    if (mounted) setState(() => _stage = _Stage.signup);
  }

  @override
  void dispose() {
    _introController.dispose();
    _deal.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wave = _stage == _Stage.wave;
    final trail = _stage == _Stage.trail;
    final signup = _stage == _Stage.signup;
    final deal = _stage == _Stage.deal;
    final opening = _stage == _Stage.opening;
    final active = _stage == _Stage.onboarding;
    final fadeStart = wave ? .56 : .65;

    return ColoredBox(
      color: wave || signup ? const Color(0xFF143DF4) : Colors.white,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (deal || active || wave)
            IgnorePointer(
              key: const ValueKey('onboarding'),
              ignoring: !active,
              child: PolaroidOnboarding(
                deal: _deal,
                wave: _exit,
                onNext: () => _enterSignup(true),
              ),
            ),
          if (opening || deal || trail)
            FadeTransition(
              key: const ValueKey('opening'),
              opacity: (trail ? _exit : _deal).drive(
                CurveTween(curve: Interval(0, trail ? .32 : .37, curve: Curves.easeInOut)),
              ).drive(Tween<double>(begin: 1, end: 0)),
              child: _opening(),
            ),
          if (trail)
            RepaintBoundary(child: CustomPaint(painter: _InfinityTrail(_exit))),
          if (wave || trail || signup)
            IgnorePointer(
              key: const ValueKey('signup'),
              ignoring: !signup,
              child: ExcludeFocus(
                excluding: !signup,
                child: FadeTransition(
                  opacity: _exit.drive(CurveTween(
                    curve: Interval(fadeStart, .88, curve: Curves.easeInOut),
                  )),
                  child: Signup(entrance: _exit),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _opening() {
    return Scaffold(
      body: Stack(
        children: [

          // Background Image
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(
                    'assets/images/splash_bg.png',
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),

          // Logo and Text Animation
          Center(
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: FittedBox(
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 390,
                    height: 844,
                    child: Column(
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      children: [

                        // Lost Heading
                        Text(
                          'Lost',
                          style: GoogleFonts.nunito(
                            fontStyle: FontStyle.italic,
                            fontSize: 60,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 4,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(
                                  alpha: 0.5,
                                ),
                                blurRadius: 10,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                        ),

                        // LostLoop Logo
                        Transform.translate(
                          offset: Offset(0, -15),
                          child: Row(
                            mainAxisAlignment:
                            MainAxisAlignment.center,
                            children: [

                              Text(
                                "L",
                                style: GoogleFonts.nunito(
                                  fontStyle: FontStyle.italic,
                                  color: const Color(0xff143df4),
                                  fontSize: 80,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 10,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                              ),

                              Image.asset(
                                "assets/images/infinity_logo.png",
                                width: 120,
                                height: 70,
                                fit: BoxFit.cover,
                              ),

                              Text(
                                "p",
                                style: GoogleFonts.nunito(
                                  fontStyle: FontStyle.italic,
                                  color: const Color(0xff143df4),
                                  fontSize: 80,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 10,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Tagline
                        Transform.translate(
                          offset: Offset(0, -18),
                          child: Text(
                            "Lost Items Found Again",
                            style: GoogleFonts.nunito(
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 4,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(
                                    alpha: 0.5,
                                  ),
                                  blurRadius: 5,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfinityTrail extends CustomPainter {
  _InfinityTrail(this.progress) : super(repaint: progress);
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final c = size.center(Offset.zero);
    final unit = size.shortestSide;
    final paint = Paint()..color = const Color(0xFF143DF4);
    final origin = c + Offset(0, unit * .038);
    final path = Path();
    Offset at(double v) {
      final angle = v * (math.pi * 2);
      final stretch = Curves.easeOut.transform(v);
      return origin + Offset(
        unit * (.125 + .254 * stretch) * math.sin(angle),
        unit * (.051 + .166 * stretch) * math.sin(2 * angle),
      );
    }

    final head = (t / .54).clamp(0.0, 1.0).toDouble();
    final tail = math.max(0.0, head - .8);
    final strength = Curves.easeOut.transform((t / .1).clamp(0.0, 1.0).toDouble());
    if (strength == 0) return;
    for (int i = 0; i <= 128; i++) {
      final p = at(tail + (head - tail) * i / 128);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    final samples = path.computeMetrics().toList();
    if (samples.isNotEmpty) {
      final m = samples.first;
      for (int i = 0; i < 48; i++) {
        final segment = m.extractPath(m.length * i / 48, m.length * (i + 1) / 48);
        canvas.drawPath(segment, paint
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = unit * (.003 + .042 * i / 48) * strength
          ..color = const Color(0xFF143DF4).withValues(alpha: (i + 1) / 48));
      }
    }
    final bloom = const Interval(.52, .84, curve: Curves.easeInOut).transform(t);
    final r = unit * .028 * strength + (size.longestSide + unit) * .53 * bloom;
    canvas.drawCircle(at(head), r, paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF143DF4));
  }

  @override
  bool shouldRepaint(_InfinityTrail oldDelegate) => oldDelegate.progress != progress;
}
