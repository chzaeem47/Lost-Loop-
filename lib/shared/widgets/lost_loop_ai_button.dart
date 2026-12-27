import 'package:semes_project/shared/loop_touch.dart';

import 'package:flutter/material.dart';

/// LostLoop's circular Frost button for the AI assistant.
class LostLoopAiButton extends StatefulWidget {
  const LostLoopAiButton({super.key, required this.onPressed, this.size = 56})
    : assert(size >= 48 && size < double.infinity);

  final VoidCallback onPressed;
  final double size;

  @override
  State<LostLoopAiButton> createState() => _LostLoopAiButtonState();
}

class _LostLoopAiButtonState extends State<LostLoopAiButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.size;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Tooltip(
      message: 'LostLoop AI',
      child: Semantics(
        button: true,
        child: SizedBox.square(
          dimension: d,
          child: AnimatedScale(
            scale: _pressed && !reduceMotion ? .94 : 1,
            duration: reduceMotion
                ? Duration.zero
                : Duration(milliseconds: _pressed ? 85 : 175),
            curve: Curves.easeOutCubic,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0x452977F8),
                    blurRadius: d * .22,
                    offset: Offset(0, d * .11),
                    spreadRadius: -d * .035,
                  ),
                  BoxShadow(
                    color: const Color(0x21277AFB),
                    blurRadius: d * .07,
                    offset: Offset(0, d * .035),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF469DFF),
                        Color(0xFF143DF4),
                        Color(0xFF052DDA),
                        Color(0xFF061979),
                      ],
                      stops: [0.0, 0.32, 0.57, 1.0],
                    ),
                  ),
                  child: PressInk(
                    customBorder: const CircleBorder(),

                    cue: Cue.ai,
                    onTap: widget.onPressed,
                    onHighlightChanged: (pressed) {
                      if (mounted && _pressed != pressed) {
                        setState(() => _pressed = pressed);
                      }
                    },
                    splashColor: const Color(0x22143DF4),
                    highlightColor: const Color(0x12143DF4),
                    focusColor: const Color(0x29143DF4),
                    child: CustomPaint(
                      painter: const _FrostDetails(),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            left: d * .152,
                            width: d * .676,
                            top: d * .331,
                            height: d * .41,
                            child: const _LostLoopMark(),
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
    );
  }
}

class _LostLoopMark extends StatelessWidget {
  const _LostLoopMark();

  @override
  Widget build(BuildContext context) {
    // Use the original silhouette in #143DF4 and suppress the PNG's faint
    // drop shadow so the logo stays sharp on a very light background.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0,
        0,
        0,
        0,
        255,
        0,
        0,
        0,
        0,
        255,
        0,
        0,
        0,
        0,
        255,
        0,
        0,
        0,
        1.75,
        -191.25,
      ]),
      child: Image.asset(
        'assets/images/infinity_logo.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Icon(Icons.all_inclusive_rounded, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _FrostDetails extends CustomPainter {
  const _FrostDetails();

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    final bounds = Offset.zero & size;
    final glow = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.59, -.74),
        radius: .44,
        colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
      ).createShader(bounds);
    canvas.drawCircle(bounds.center, d / 2, glow);

    // A short reflection follows the upper-left curve of the glass.
    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = d * .035
      ..color = const Color(0xEEFFFFFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * .018);
    canvas.drawArc(bounds.deflate(d * .066), 3.70, .98, false, highlight);

    final paint = Paint()..color = Colors.white;
    final spark = Path()
      ..moveTo(0, -1)
      ..cubicTo(.22, -.26, .26, -.22, 1, 0)
      ..cubicTo(.26, .22, .22, .26, 0, 1)
      ..cubicTo(-.22, .26, -.26, .22, -1, 0)
      ..cubicTo(-.26, -.22, -.22, -.26, 0, -1)
      ..close();
    void drawSpark(double x, double y, double radius) {
      canvas.save();
      canvas.translate(d * x, d * y);
      canvas.scale(d * radius);
      canvas.drawPath(spark, paint);
      canvas.restore();
    }

    drawSpark(.705, .205, .066);
    drawSpark(.802, .272, .047);
  }

  @override
  bool shouldRepaint(_FrostDetails oldDelegate) => false;
}
