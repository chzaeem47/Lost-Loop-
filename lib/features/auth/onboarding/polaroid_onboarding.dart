import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

const _blue = Color(0xFF143DF4);

// First page only. Measurements use a 390-wide canvas and scale with the phone.
class PolaroidStyle {
  static const double buttonSize = 54;

  // Increase to raise the Next button and the page indicators together.
  static const double footerBottom = 40;

  // Move BOTH pictures. Positive Y is down. Leave the wave at the top.
  static const double photosDown = 140;
  static const double photosRight = 0;
  static const double photosScale = 1.13;

  // Independent offsets from the original positions, size and rotation.
  static const Offset lostOffset = Offset.zero;
  static const Offset foundOffset = Offset.zero;
  static const double lostWidth = 154;
  static const double foundWidth = 165;
  static const double lostDegrees = 10;
  static const double foundDegrees = -11;
  static const bool showShadows = true;

  static const Color waveColor = Color(0xFF143DF4);
  static const double waveWidth = 214;
  static const double waveHeight = 440;
  static const bool showStars = true;
  static const Offset largeStar = Offset(322, 95);
  static const Offset smallStar = Offset(347, 115);
  static const double largeStarSize = 70;
  static const double smallStarSize = 16;

  // Independent of photo position. Increase if you need more room below them.
  static const double titleTop = 600;
  static const double sideInset = .078; // Fraction of screen width.
  static const double descriptionGap = 2;
}

class PolaroidOnboarding extends StatefulWidget {
  const PolaroidOnboarding({
    super.key,
    required this.onNext,
    this.deal = const AlwaysStoppedAnimation<double>(1),
    this.wave = const AlwaysStoppedAnimation<double>(0),
  });
  final Animation<double> deal;
  final Animation<double> wave;

  final VoidCallback onNext;
  static const artwork = 'assets/images/loop_lost.png';
  static const foundArtwork = 'assets/images/loop_found.png';
  static const mapArtwork = 'assets/images/nearby_campus.png';
  static const chatArtwork = 'assets/images/chat_privacy.png';

  @override
  State<PolaroidOnboarding> createState() => _PolaroidOnboardingState();
}

class _PolaroidOnboardingState extends State<PolaroidOnboarding> {
  final _controller = PageController();
  int _page = 0;
  bool _loadingArtwork = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadingArtwork) {
      _loadingArtwork = true;
      precacheImage(const AssetImage(PolaroidOnboarding.foundArtwork), context);
      precacheImage(const AssetImage(PolaroidOnboarding.chatArtwork), context);
    }
  }

  void _goTo(int page) {
    if (!_controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.wave.value == 0 && _page > 0) _goTo(_page - 1);
      },
      child: PageView(
        controller: _controller,
        onPageChanged: (value) {
          setState(() => _page = value);
          if (value == 1) {
            precacheImage(const AssetImage(PolaroidOnboarding.mapArtwork), context);
          } else if (value == 2) {
            precacheImage(const AssetImage('assets/images/signup-bg.png'), context);
          }
        },
        children: [
          _IntroPage(deal: widget.deal, visible: _page == 0, chat: false, onNext: () => _goTo(1)),
          _IntroPage(visible: _page == 1, chat: true, onNext: () => _goTo(2)),
          _WaveLift(
            progress: widget.wave,
            child: _NearbyPage(wave: widget.wave, visible: _page == 2, onNext: widget.onNext),
          ),
        ],
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  final bool visible;
  final Animation<double> deal;
  const _IntroPage({this.deal = const AlwaysStoppedAnimation<double>(1), required this.visible, required this.chat, required this.onNext});

  final bool chat;

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: chat
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: chat ? _blue : Colors.white,
        body: CustomPaint(
          painter: chat ? null : _WavePainter(),
          child: SafeArea(
            top: chat,
            child: LayoutBuilder(builder: (context, area) {
              final w = area.maxWidth.clamp(0.0, 540.0).toDouble();
              final inset = w * (chat ? .078 : PolaroidStyle.sideInset);
              final artSize = (area.maxHeight * .56).clamp(w * .68, w).toDouble();
              final headline = GoogleFonts.timmana(
                fontSize: (w * .12).clamp(26.0, 45.0).toDouble(),
                fontWeight: FontWeight.w800,
                letterSpacing: chat ? 1 : .4,
                height: chat ? 1.08 : .95,
              );
              final copy = Padding(
                padding: EdgeInsets.fromLTRB(inset, chat ? 12 : 6, inset, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Scale both lines as one block on narrow screens.
                    FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chat ? 'YOUR CONVERSATIONS' : 'TWO PHOTOS',
                            style: headline.copyWith(
                              color: chat ? Colors.white : const Color(0xFF080E31),
                            ),
                          ),
                          Text(
                            chat ? 'YOUR PRIVACY' : 'ONE PERFECT MATCH',
                            style: headline.copyWith(
                              color: chat ? const Color(0xFFC8E9FF) : _blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: chat ? 5 : PolaroidStyle.descriptionGap),
                    Text(
                      chat
                          ? 'Message or call in LostLoop to arrange a pickup without sharing your phone number'
                          : 'Let AI generate your listing details discover potential matches and bring you closer to recovering your belongings',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: (w * .045).clamp(16.0, 21.0).toDouble(),
                        color: chat ? Colors.white : Colors.grey.shade700,
                        height: 1.36,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              );
              return Center(
                child: SizedBox(
                  width: w,
                  height: area.maxHeight,
                  child: Column(
                    children: [
                      Expanded(
                        child: chat
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: w,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.only(
                                          top: (area.maxHeight * .07).clamp(16.0, 75.0).toDouble(),
                                        ),
                                        child: Center(
                                          child: Image.asset(
                                            PolaroidOnboarding.chatArtwork,
                                            width: artSize,
                                            height: artSize,
                                            fit: BoxFit.contain,
                                            semanticLabel: 'In-app messages and calls',
                                            filterQuality: FilterQuality.high,
                                          ),
                                        ),
                                      ),
                                      copy,
                                    ],
                                  ),
                                ),
                              )
                            : LayoutBuilder(builder: (context, available) {
                                // Give the text its full width. Fit the photos
                                // into the space left after measuring the copy.
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(
                                      child: SizedBox(
                                        width: w,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.topCenter,
                                          child: _Prints(width: w, deal: deal),
                                        ),
                                      ),
                                    ),
                                    // Only limit text height on very short screens
                                    // or with unusually large system text.
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: available.maxHeight * .65,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: FadeTransition(
                                          opacity: deal.drive(CurveTween(
                                            curve: const Interval(.48, .94, curve: Curves.easeOut),
                                          )),
                                          child: SlideTransition(
                                            position: deal.drive(CurveTween(
                                              curve: const Interval(.48, .96, curve: Curves.easeOutCubic),
                                            )).drive(Tween<Offset>(
                                              begin: const Offset(0, .38), end: Offset.zero,
                                            )),
                                            child: SizedBox(width: w, child: copy),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                      ),
                      FadeTransition(
                        opacity: deal.drive(CurveTween(curve: const Interval(.72, 1))),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(inset, 8, inset, PolaroidStyle.footerBottom),
                          child: Row(
                            children: [
                              const SizedBox(width: 15),
                              _GlassPager(page: chat ? 1 : 0, visible: visible),
                              const Spacer(),
                              _JellyNext(chat: chat, onNext: onNext),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class NearbyStyle {
  static const double mapScale = 1.0;
  static const double mapDown = 0;
  static const double waveHeight = 54;
  static const double titleGap = 16;
  static const double sideInset = .078;
}

class _NearbyPage extends StatelessWidget {
  final Animation<double> wave;
  const _NearbyPage({required this.wave, required this.visible, required this.onNext});
  final bool visible;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: _blue,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _blue,
        body: LayoutBuilder(builder: (context, area) {
          final padding = MediaQuery.paddingOf(context);
          final w = math.min(540.0, area.maxWidth - padding.horizontal);
          final inset = w * NearbyStyle.sideInset;
          final small = area.maxHeight - padding.vertical < 540;
          final waveHeight = math.min(NearbyStyle.waveHeight, area.maxHeight * .075);
          final title = GoogleFonts.timmana(
            fontSize: (w * .12).clamp(26.0, 45.0).toDouble(),
            fontWeight: FontWeight.w800,
            height: 1.04,
            letterSpacing: 1.2,
            color: Colors.white,
          );
          return Column(
            children: [
              Expanded(
                flex: small ? 5 : 6,
                child: ColoredBox(
                  color: Colors.white,
                  child: SizedBox.expand(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        padding.left, padding.top, padding.right, 0,
                      ),
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Transform.translate(
                            offset: const Offset(0, NearbyStyle.mapDown),
                            child: Transform.scale(
                              scale: NearbyStyle.mapScale,
                              child: Image.asset(
                                PolaroidOnboarding.mapArtwork,
                                width: w,
                                height: w,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                semanticLabel: 'Campus map with a blue location pin',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: waveHeight,
                width: double.infinity,
                child: CustomPaint(painter: _NearbyWave(wave)),
              ),
              Expanded(
                flex: small ? 5 : 3,
                child: FadeTransition(
                  opacity: wave.drive(CurveTween(curve: const Interval(0, .33)))
                      .drive(Tween<double>(begin: 1, end: 0)),
                  child: Padding(
                    padding: EdgeInsets.only(left: padding.left, right: padding.right),
                    child: Center(
                      child: SizedBox(
                        width: w,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            inset, small ? 0 : NearbyStyle.titleGap, inset, 4,
                          ),
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: w - 2 * inset,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text("FIND WHAT's LOST", style: title),
                                        Text('RIGHT AROUND YOU', style: title.copyWith(
                                          color: const Color(0xFFC8E9FF),
                                        )),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Explore lost and found items within a 1 km radius and reconnect with your belongings faster',
                                    style: GoogleFonts.ibmPlexSans(
                                      fontSize: (w * .045).clamp(16.0, 21.0).toDouble(),
                                      color: Colors.white,
                                      fontStyle: FontStyle.italic,
                                      height: 1.36,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              FadeTransition(
                opacity: wave.drive(CurveTween(curve: const Interval(0, .33)))
                    .drive(Tween<double>(begin: 1, end: 0)),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: w,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        inset, 8, inset, small ? 12 : PolaroidStyle.footerBottom,
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 15),
                          _GlassPager(page: 2, visible: visible),
                          const Spacer(),
                          _JellyNext(chat: true, last: true, onNext: onNext),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _NearbyWave extends CustomPainter {
  _NearbyWave(this.progress) : super(repaint: progress);
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final roll = math.sin(progress.value * math.pi * 2);
    final path = Path()
      ..moveTo(0, -1)
      ..lineTo(0, h * .72)
      ..cubicTo(w * (.19 + .14 * roll), h * (-.85 + 1.55 * roll), w * .7, h * (2.12 - 1.35 * roll), w, 0)
      ..lineTo(w, -1)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_NearbyWave oldDelegate) => oldDelegate.progress != progress;
}

class _GlassPager extends StatelessWidget {
  const _GlassPager({required this.page, required this.visible});

  final int page;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final animate = visible && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Page ${page + 1} of 3',
      child: TweenAnimationBuilder<double>(
        key: ValueKey(visible),
        tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
        curve: Curves.elasticOut,
        duration: animate ? const Duration(milliseconds: 540) : Duration.zero,
        builder: (context, t, child) {
          final activeWidth = 32.0 - (1 - t) * 9;
          final dotWidth = (50.0 - activeWidth) / 2;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Transform.scale(
                    scaleY: 1 + (1 - t) * .16,
                    child: CustomPaint(
                      size: Size(i == page ? activeWidth : dotWidth, 9),
                      painter: _GlassMarker(
                        ice: page != 0,
                        active: i == page,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _GlassMarker extends CustomPainter {
  const _GlassMarker({required this.ice, required this.active});
  final bool ice;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final pill = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    final fill = ice
        ? (active
            ? const [Colors.white, Color(0xFFE3F5FF), Color(0xFF99BFFF), Colors.white]
            : const [Color(0xCCFFFFFF), Color(0x55C7E7FF), Color(0x7781ABFA), Color(0xBBDDFFFF)])
        : (active
            ? const [Color(0xFF7BBFFF), _blue, Color(0xFF0620BC), Color(0xFF64BFFF)]
            : const [Color(0xFFDCEEFF), Color(0xFF9DC4FF), Color(0xFF7598F8), Color(0xFFDDF6FF)]);
    canvas.drawRRect(
      pill.shift(const Offset(0, 1.5)),
      Paint()
        ..color = ice ? const Color(0x66001998) : const Color(0x48143DF4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7),
    );
    canvas.drawRRect(pill, Paint()..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: fill,
      stops: const [0, .44, .77, 1],
    ).createShader(rect));
    canvas.drawRRect(
      pill.deflate(.36),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .72
        ..color = ice ? const Color(0xBDFFFFFF) : const Color(0xAA94CCFF),
    );
    final gloss = Rect.fromLTWH(1.8, 1.1, size.width - 3.6, 3.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(gloss, const Radius.circular(4)),
      Paint()..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xF5FFFFFF), Color(0x00FFFFFF)],
      ).createShader(gloss),
    );
  }

  @override
  bool shouldRepaint(_GlassMarker old) => old.ice != ice || old.active != active;
}

class _JellyNext extends StatefulWidget {
  const _JellyNext({required this.chat, required this.onNext, this.last = false});
  final bool last;

  final bool chat;
  final VoidCallback onNext;

  @override
  State<_JellyNext> createState() => _JellyNextState();
}

class _JellyNextState extends State<_JellyNext>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController.unbounded(vsync: this);
  }

  void _handlePress(bool down) {
    if (!mounted) return;
    if (down == _pressed) return;
    _pressed = down;
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 0;
    } else if (down) {
      _motion.animateTo(1,
          duration: const Duration(milliseconds: 92), curve: Curves.easeOut);
    } else {
      // A brief rebound, even for taps shorter than the compression time.
      _motion.value = math.max(.48, _motion.value);
      _motion.animateTo(0,
          duration: const Duration(milliseconds: 390),
          curve: Curves.elasticOut);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ice = widget.chat;
    final d = PolaroidStyle.buttonSize;
    return SizedBox.square(
      dimension: d,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _motion,
              builder: (_, face) => Transform.scale(
                scaleX: 1 + .055 * _motion.value,
                scaleY: 1 - .14 * _motion.value,
                child: face,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: ice ? const Color(0x60001990) : const Color(0x48143DF4),
                      blurRadius: 13,
                      offset: const Offset(0, 6),
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: CustomPaint(
                      painter: _BubbleGlass(ice),
                      child: Center(
                        child: Icon(
                          Icons.arrow_forward_ios_outlined,
                          size: d * .46,
                          color: ice ? const Color(0xFF0C32C9) : Colors.white,
                          shadows: [
                            Shadow(
                              color: ice ? Colors.white : const Color(0x85051B85),
                              offset: const Offset(0, 1),
                              blurRadius: 3,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Keep the touch target and keyboard focus stable while the glass moves.
          Tooltip(
            message: widget.last ? 'Continue to sign up' : 'Next page',
            child: Semantics(
              button: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onNext,
                  onHighlightChanged: _handlePress,
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  focusColor: ice ? const Color(0x33143DF4) : Colors.white24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubbleGlass extends CustomPainter {
  const _BubbleGlass(this.ice);
  final bool ice;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    final bounds = Offset.zero & size;
    final center = bounds.center;
    final radius = d / 2;
    final body = RadialGradient(
      center: const Alignment(-.15, -.38),
      radius: .72,
      colors: ice
          ? const [Color(0xFAFFFFFF), Color(0xE3EBF7FF),
              Color(0xAFB5D7FF), Color(0xF3F7FFFF)]
          : const [Color(0xD45589FF), Color(0xF0143DF4),
              Color(0xEA0826D7), Color(0xEE6CCFFF)],
      stops: const [0, .52, .82, 1],
    );
    canvas.drawCircle(center, radius, Paint()..shader = body.createShader(bounds));

    // Broad, curved reflection fading into the glass.
    final cap = Rect.fromLTWH(d * .13, d * .055, d * .74, d * .42);
    canvas.drawOval(cap, Paint()..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xCFFFFFFF), Color(0x38FFFFFF), Color(0x00FFFFFF)],
    ).createShader(cap));

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = d * .028
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, Color(0x45E7FAFF), Color(0xD9DDFAFF)],
      ).createShader(bounds);
    canvas.drawCircle(center, radius - edge.strokeWidth / 2, edge);
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = d * .043
      ..color = const Color(0xDDFFFFFF);
    canvas.drawArc(bounds.deflate(d * .092), 3.82, .59, false, shine);
    shine
      ..strokeWidth = d * .031
      ..color = const Color(0xA9D5FFFF);
    canvas.drawArc(bounds.deflate(d * .078), .58, .86, false, shine);
  }

  @override
  bool shouldRepaint(_BubbleGlass oldDelegate) => oldDelegate.ice != ice;
}

class _Prints extends StatelessWidget {
  const _Prints({required this.width, required this.deal});
  final Animation<double> deal;
  final double width;

  @override
  Widget build(BuildContext context) {
    final unit = width / 390;
    double bottom = 0;
    Widget photo(bool lost) {
      final offset = lost ? PolaroidStyle.lostOffset : PolaroidStyle.foundOffset;
      final center = lost ? const Offset(139, 178) : const Offset(244, 283);
      const anchor = Offset(195, 232);
      final point = anchor + (center - anchor) * PolaroidStyle.photosScale +
          const Offset(PolaroidStyle.photosRight, PolaroidStyle.photosDown) + offset;
      final angle = (lost ? PolaroidStyle.lostDegrees : PolaroidStyle.foundDegrees)
          * math.pi / 180;
      final paperWidth = (lost ? PolaroidStyle.lostWidth : PolaroidStyle.foundWidth)
          * PolaroidStyle.photosScale;
      final paperHeight = paperWidth * (lost ? 1.295 : 1.256);
      final halfHeight = (paperWidth * math.sin(angle).abs() +
          paperHeight * math.cos(angle).abs()) / 2;
      bottom = math.max(bottom, point.dy + halfHeight);
      // The PNGs have transparent margins. Align the shadow to the paper.
      final imageWidth = paperWidth / (lost ? .765 : .855);
      return Positioned(
        left: (point.dx - paperWidth / 2) * unit,
        top: (point.dy - paperHeight / 2) * unit,
        width: paperWidth * unit,
        height: paperHeight * unit,
        child: _DealPrint(
          progress: deal,
          unit: unit,
          lost: lost,
          child: Transform.rotate(
            angle: angle,
            child: Stack(clipBehavior: Clip.none, children: [
              if (PolaroidStyle.showShadows)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x35201408),
                          offset: Offset(2 * unit, 7 * unit),
                          blurRadius: 10 * unit,
                          spreadRadius: -2 * unit,
                        ),
                      ],
                    ),
                  ),
                ),
              Positioned(
                left: -imageWidth * (lost ? .109 : .072) * unit,
                top: -imageWidth * (lost ? .148 : .066) * unit,
                width: imageWidth * unit,
                child: Image.asset(
                  lost ? PolaroidOnboarding.artwork : PolaroidOnboarding.foundArtwork,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                ),
              ),
            ]),
          ),
        ),
      );
    }

    final layers = [photo(false), photo(true)];
    return Semantics(
      label: 'Lost and found photos of the same blue cap',
      child: SizedBox(
        width: width,
        height: math.max(PolaroidStyle.titleTop, bottom + 18) * unit,
        child: Stack(clipBehavior: Clip.none, children: layers),
      ),
    );
  }
}

// The wave is behind the content and never gets photo padding.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, 540.0) / 390;
    canvas.save();
    canvas.translate(size.width - 390 * scale, 0);
    canvas.scale(scale);
    final w = PolaroidStyle.waveWidth;
    final h = PolaroidStyle.waveHeight;
    final shape = Path()
      ..moveTo(391, -1)
      ..lineTo(390 - w * .93, -1)
      ..cubicTo(390 - w * 1.11, h * .22, 390 - w * .91,
          h * .33, 390 - w * .56, h * .42)
      ..cubicTo(390 - w * .01, h * .55, 390 - w * .34,
          h * .82, 391, h)
      ..close();
    canvas.drawPath(shape, Paint()..color = PolaroidStyle.waveColor);
    if (PolaroidStyle.showStars) {
      _sparkle(canvas, PolaroidStyle.largeStar, PolaroidStyle.largeStarSize);
      _sparkle(canvas, PolaroidStyle.smallStar, PolaroidStyle.smallStarSize);
    }
    canvas.restore();
  }

  void _sparkle(Canvas canvas, Offset center, double diameter) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(diameter / 100);
    final star = Path()..moveTo(-7, -43);
    for (int i = 0; i < 4; i++) {
      Offset point(double x, double y) {
        switch (i) {
          case 1: return Offset(-y, x);
          case 2: return Offset(-x, -y);
          case 3: return Offset(y, -x);
          default: return Offset(x, y);
        }
      }
      final a = point(-6, -52);
      final b = point(6, -52);
      final tip = point(7, -43);
      final end = point(43, -7);
      star.cubicTo(a.dx, a.dy, b.dx, b.dy, tip.dx, tip.dy);
      final c = point(12, -18);
      final d = point(18, -12);
      star.cubicTo(c.dx, c.dy, d.dx, d.dy, end.dx, end.dy);
    }
    star.close();
    const bounds = Rect.fromLTWH(-50, -50, 100, 100);
    canvas.drawPath(star, Paint()..shader = const RadialGradient(
      center: Alignment(.12, .15),
      radius: .56,
      colors: [Color(0xFFF8FAFF), Color(0xFFCBD6FA), Colors.white],
      stops: [0, .7, 1],
    ).createShader(bounds));
    canvas.drawPath(star, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xCCFFFFFF));
    canvas.drawPath(Path()..moveTo(-33, -4)..quadraticBezierTo(-9, -7, -5, -32),
        Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round
          ..strokeWidth = 3..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => true;
}

// Animate a real print inside the existing responsive layout.
class _DealPrint extends StatelessWidget {
  const _DealPrint({required this.progress, required this.lost,
      required this.unit, required this.child});
  final Animation<double> progress;
  final bool lost;
  final double unit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      child: RepaintBoundary(child: child),
      builder: (context, print) {
        final t = Interval(lost ? .22 : .10, lost ? .88 : .76,
            curve: Curves.easeOutCubic).transform(progress.value);
        final remaining = 1 - t;
        final side = lost ? -1.0 : 1.0;
        return Transform.translate(
          offset: Offset(side * 390 * unit * remaining,
              side * 570 * unit * remaining - 16 * unit * math.sin(t * math.pi)),
          child: Transform.rotate(
            angle: -side * .53 * remaining,
            child: Transform.scale(scale: 1 + .24 * remaining, child: print),
          ),
        );
      },
    );
  }
}

class _WaveLift extends StatelessWidget {
  const _WaveLift({required this.progress, required this.child});
  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _blue,
      child: SlideTransition(
        position: progress.drive(CurveTween(
          curve: const Interval(.04, .79, curve: Curves.easeInOutCubic),
        )).drive(Tween<Offset>(begin: Offset.zero, end: const Offset(0, -.85))),
        child: child,
      ),
    );
  }
}
