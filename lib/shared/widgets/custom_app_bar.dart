
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppbarWidget extends StatelessWidget
    implements PreferredSizeWidget {

  final double screenWidth;
  final VoidCallback? onNotificationPressed;
  final VoidCallback? onProfilePressed;
  final bool hasNotification;

  // Optional color behind the rounded lower edge. Only Messages supplies it.
  // All existing callers retain the original icy-blue background.
  final Gradient? lowerBackdropGradient;

  const AppbarWidget({
    super.key,
    this.screenWidth = 390,
    this.onNotificationPressed,
    this.onProfilePressed,
    this.hasNotification = true,
    this.lowerBackdropGradient,
  });

  // Original reference image: 640 × 132
  @override
  Size get preferredSize =>
      Size.fromHeight(screenWidth * 132 / 640);

  static const Color brandBlue = Color(0xFF143DF4);
  static const Color brandDark = Color(0xFF10143D);
  static const Color background = Color(0xFFE4EEFD);

  @override
  Widget build(BuildContext context) {

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),

      child: Material(
        color: background,

        child: SafeArea(
          bottom: false,

          child: SizedBox(
            width: double.infinity,
            height: preferredSize.height,

            child: Stack(
              fit: StackFit.expand,
              children: [
                if (lowerBackdropGradient != null)
                  Positioned(
                    top: preferredSize.height * 0.35,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: lowerBackdropGradient),
                    ),
                  ),
                FittedBox(
                  fit: BoxFit.contain,
                  alignment: Alignment.topCenter,

                  child: SizedBox(
                    width: 640,
                    height: 132,

                    child: Stack(
                      clipBehavior: Clip.none,

                      children: [

                        // ==========================
                        // MAIN APPBAR BACKGROUND
                        // ==========================

                        Positioned(
                          top: 0,
                          left: 0,
                          right: 5,
                          height: 109,

                          child: Container(
                            decoration: const BoxDecoration(

                              borderRadius: BorderRadius.only(
                                bottomLeft: Radius.elliptical(
                                  72, 88,
                                ),
                                bottomRight: Radius.elliptical(
                                  72, 88,
                                ),
                              ),

                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,

                                colors: [
                                  Color(0xFFD4E4FC),
                                  Color(0xFFD6E7FC),
                                  Color(0xFFE4F0FC),
                                  Color(0xFFF2FAFE),
                                ],

                                stops: [0.0, 0.25, 0.60, 1.0,],
                              ),

                              boxShadow: [

                                // Main soft blue shadow
                                BoxShadow(
                                  color: Color(0x6682A9E8),
                                  blurRadius: 15,
                                  spreadRadius: -2,
                                  offset: Offset(0, 8),
                                ),

                                // Shadow directly below edge
                                BoxShadow(
                                  color: Color(0x4081A9EC),
                                  blurRadius: 4,
                                  offset: Offset(0, 3),
                                ),

                                // Subtle ambient shadow
                                BoxShadow(
                                  color: Color(0x18A0C4FF),
                                  blurRadius: 23,
                                  offset: Offset(0, 5),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ==========================
                        // LOSTLOOP BRAND LOGO
                        // ==========================

                        Positioned(
                          left: 55,
                          top: 31,
                          width: 216,
                          height: 55,

                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,

                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment:
                              CrossAxisAlignment.center,

                              children: [

                                Text(
                                  'Lost L',
                                  style: GoogleFonts.ibmPlexSans(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 41,
                                    fontWeight: FontWeight.w700,
                                    color: brandDark,
                                    letterSpacing: -0.5,
                                    height: 1,
                                  ),
                                ),

                                // Existing infinity logo
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 3,
                                    right: 1,
                                  ),

                                  child: ShaderMask(
                                    blendMode: BlendMode.srcIn,

                                    shaderCallback: (bounds) {
                                      return const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,

                                        colors: [
                                          Color(0xFF2878FF),
                                          Color(0xFF115CF5),
                                          Color(0xFF143DF4),
                                        ],
                                      ).createShader(bounds);
                                    },

                                    child: Image.asset(
                                      'assets/images/infinity_logo.png',
                                      width: 63,
                                      height: 53,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),

                                Text(
                                  'p',
                                  style: GoogleFonts.ibmPlexSans(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 41,
                                    fontWeight: FontWeight.w700,
                                    color: brandDark,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ==========================
                        // NOTIFICATION BUTTON
                        // ==========================

                        Positioned(
                          top: 26,
                          left: 430,

                          child: Stack(
                            clipBehavior: Clip.none,

                            children: [

                              _SoftCircleButton(
                                onTap: onNotificationPressed,
                                tooltip: 'Notifications',

                                child: const CustomPaint(
                                  size: Size(40, 40),
                                  painter: _BellIconPainter(),
                                ),
                              ),

                              // Blue notification indicator
                              if (hasNotification)
                                Positioned(
                                  top: 0,
                                  right: 6,

                                  child: Container(
                                    width: 13,
                                    height: 13,

                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: brandBlue,

                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0x30143DF4),
                                          blurRadius: 5,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // ==========================
                        // PROFILE BUTTON
                        // ==========================

                        Positioned(
                          top: 26,
                          left: 520,

                          child: StreamBuilder<User?>(
                            stream: FirebaseAuth.instance.userChanges(),
                            initialData:
                            FirebaseAuth.instance.currentUser,

                            builder: (context, snapshot) {

                              final String? photoUrl =
                                  snapshot.data?.photoURL;

                              return _SoftCircleButton(
                                onTap: onProfilePressed,
                                tooltip: 'Profile',

                                child: photoUrl != null &&
                                    photoUrl.isNotEmpty

                                    ? ClipOval(
                                  child: Image.network(
                                    photoUrl,
                                    width: 58,
                                    height: 58,
                                    fit: BoxFit.cover,

                                    errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                        ) {
                                      return const CustomPaint(
                                        size: Size(40, 40),
                                        painter:
                                        _ProfileIconPainter(),
                                      );
                                    },
                                  ),
                                )

                                    : const CustomPaint(
                                  size: Size(40, 40),
                                  painter: _ProfileIconPainter(),
                                ),
                              );
                            },
                          ),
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
    );
  }
}

// ==============================================
// REUSABLE SOFT CIRCULAR BUTTON
// ==============================================

class _SoftCircleButton extends StatelessWidget {

  final Widget child;
  final VoidCallback? onTap;
  final String tooltip;

  const _SoftCircleButton({
    required this.child,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {

    return Tooltip(
      message: tooltip,

      child: Container(
        width: 70,
        height: 70,

        decoration: const BoxDecoration(
          shape: BoxShape.circle,

          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,

            colors: [
              Color(0xFFF5FAFF),
              Color(0xFFEAF3FE),
              Color(0xFFDFEBFC),
            ],

            stops: [
              0.0,
              0.48,
              1.0,
            ],
          ),

          border: Border.fromBorderSide(
            BorderSide(
              color: Color(0x50FFFFFF),
              width: 1,
            ),
          ),

          boxShadow: [

            // Soft lower shadow
            BoxShadow(
              color: Color(0x50A7BFE1),
              blurRadius: 11,
              spreadRadius: -1,
              offset: Offset(3, 6),
            ),

            // Top-left lighting
            BoxShadow(
              color: Color(0x80FFFFFF),
              blurRadius: 9,
              spreadRadius: -2,
              offset: Offset(-3, -3),
            ),

            // Ambient shadow
            BoxShadow(
              color: Color(0x1690B4EA),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),

        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,

          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            splashColor: const Color(0x15143DF4),
            highlightColor: const Color(0x10143DF4),

            child: Center(
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ==============================================
// CUSTOM NOTIFICATION BELL ICON
// ==============================================

class _BellIconPainter extends CustomPainter {

  const _BellIconPainter();

  @override
  void paint(Canvas canvas, Size size) {

    canvas.save();

    canvas.scale(
      size.width / 40,
      size.height / 40,
    );

    final paint = Paint()
      ..color = const Color(0xFF141B37)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final bell = Path()

      ..moveTo(7, 29)

      ..cubicTo(
        7, 26,
        12, 25,
        12, 15,
      )

      ..cubicTo(
        12, 9,
        15, 5,
        20, 5,
      )

      ..cubicTo(
        25, 5,
        28, 9,
        28, 15,
      )

      ..cubicTo(
        28, 25,
        33, 26,
        33, 29,
      )

      ..lineTo(7, 29)
      ..close();

    canvas.drawPath(bell, paint);

    // Bell top
    canvas.drawLine(
      const Offset(20, 2),
      const Offset(20, 5),
      paint,
    );

    // Bell clapper
    final clapper = Path()
      ..moveTo(16, 33)
      ..quadraticBezierTo(
        20, 39,
        24, 33,
      );

    canvas.drawPath(clapper, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant _BellIconPainter oldDelegate,
      ) => false;
}

// ==============================================
// CUSTOM PROFILE OUTLINE ICON
// ==============================================

class _ProfileIconPainter extends CustomPainter {

  const _ProfileIconPainter();

  @override
  void paint(Canvas canvas, Size size) {

    canvas.save();

    canvas.scale(
      size.width / 40,
      size.height / 40,
    );

    final paint = Paint()
      ..color = const Color(0xFF171B79)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Head
    canvas.drawCircle(
      const Offset(20, 11),
      7.5,
      paint,
    );

    // Shoulders and body
    final body = Path()

      ..moveTo(7, 35)
      ..lineTo(7, 30)

      ..cubicTo(
        7, 23,
        13, 22,
        20, 22,
      )

      ..cubicTo(
        27, 22,
        33, 23,
        33, 30,
      )

      ..lineTo(33, 35)

      ..quadraticBezierTo(
        33, 37,
        31, 37,
      )

      ..lineTo(9, 37)

      ..quadraticBezierTo(
        7, 37,
        7, 35,
      )

      ..close();

    canvas.drawPath(body, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant _ProfileIconPainter oldDelegate,
      ) => false;
}

