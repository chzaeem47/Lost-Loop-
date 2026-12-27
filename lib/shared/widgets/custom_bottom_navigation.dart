import 'package:semes_project/shared/loop_touch.dart';
import 'package:flutter/material.dart';

class CustomBottomNavigation extends StatelessWidget {
  final int selectedIndex;
  final int unreadChats;
  final ValueChanged<int>? onTabSelected;
  final VoidCallback? onAddPressed;

  const CustomBottomNavigation({
    super.key,
    this.selectedIndex = 0,
    this.unreadChats = 0,
    this.onTabSelected,
    this.onAddPressed,
  });

  // Original reference dimensions
  static const double _referenceWidth = 572;
  static const double _referenceHeight = 148;

  static const Color _iconColor = Color(0xFF131925);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,

      minimum: const EdgeInsets.only(bottom: 4),

      child: LayoutBuilder(
        builder: (context, constraints) {
          final double scale = constraints.maxWidth / _referenceWidth;

          return SizedBox(
            width: double.infinity,
            height: _referenceHeight * scale,

            // Uniform scaling prevents oval-shaped circles.
            child: FittedBox(
              fit: BoxFit.contain,

              child: SizedBox(
                width: _referenceWidth,
                height: _referenceHeight,

                child: Stack(
                  clipBehavior: Clip.none,

                  children: [
                    // ============================
                    // MAIN NAVIGATION BACKGROUND
                    // ============================
                    const Positioned.fill(
                      child: CustomPaint(
                        painter: _NavigationBackgroundPainter(),
                      ),
                    ),

                    // ============================
                    // HOME
                    // ============================
                    _buildTab(
                      index: 0,
                      centerX: 68,
                      icon: _NavigationIcon.home,
                      label: 'Home',
                    ),

                    // ============================
                    // SEARCH
                    // ============================
                    _buildTab(
                      index: 1,
                      centerX: 178,
                      icon: _NavigationIcon.search,
                      label: 'Search',
                    ),

                    // ============================
                    // MESSAGES
                    // ============================
                    _buildTab(
                      index: 2,
                      centerX: 400,
                      icon: _NavigationIcon.messages,
                      label: 'Messages',
                    ),

                    // ============================
                    if (unreadChats > 0)
                      Positioned(
                        top: 50,
                        left: 410,
                        child: IgnorePointer(
                          child: Semantics(
                            label: '$unreadChats unread chats',
                            child: Container(
                              alignment: Alignment.center,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xffE02645),
                                borderRadius: BorderRadius.circular(25),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.3,
                                ),
                              ),
                              child: Text(
                                unreadChats > 99 ? '99+' : '$unreadChats',
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // PROFILE
                    // ============================
                    _buildTab(
                      index: 4,
                      centerX: 508,
                      icon: _NavigationIcon.profile,
                      label: 'Profile',
                    ),

                    // ============================
                    // ELEVATED CENTER ADD BUTTON
                    // ============================
                    Positioned(top: 6, left: 240, child: _buildAddButton()),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==============================================
  // REGULAR NAVIGATION TAB
  // ==============================================

  Widget _buildTab({
    required int index,
    required double centerX,
    required _NavigationIcon icon,
    required String label,
  }) {
    final bool isSelected = selectedIndex == index;

    return Positioned(
      left: centerX - 50,
      top: 39,

      width: 100,
      height: 95,

      child: Tooltip(
        message: label,

        child: Semantics(
          button: true,
          selected: isSelected,

          child: Material(
            color: Colors.transparent,

            child: PressInk(
              cue: Cue.nav,
              onTap: onTabSelected == null
                  ? null
                  : () => onTabSelected?.call(index),

              borderRadius: BorderRadius.circular(50),

              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,

              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,

                  // Reference selected-button dimensions
                  width: 80,
                  height: 70,

                  alignment: Alignment.center,

                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),

                    gradient: isSelected
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xFF4A8AFB),
                              Color(0xFF235FFF),
                              Color(0xFF1452F4),
                              Color(0xFF2380F9),
                            ],
                            stops: [0.0, 0.30, 0.70, 1.0],
                          )
                        : null,

                    border: isSelected
                        ? Border.all(color: const Color(0xFF83C4FF), width: 1.5)
                        : null,

                    boxShadow: isSelected
                        ? const [
                            BoxShadow(
                              color: Color(0x604A9EFF),
                              blurRadius: 10,
                              spreadRadius: 1,
                              offset: Offset(0, 4),
                            ),
                          ]
                        : const [],
                  ),

                  child: CustomPaint(
                    size: const Size(40, 40),

                    painter: _NavigationIconPainter(
                      icon: icon,
                      color: isSelected ? Colors.white : _iconColor,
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

  // ==============================================
  // CENTER ADD BUTTON
  // ==============================================

  Widget _buildAddButton() {
    return Tooltip(
      message: 'Add Item',

      child: Semantics(
        button: true,

        child: Container(
          // Outer circular frame
          width: 94,
          height: 94,

          padding: const EdgeInsets.all(7),

          decoration: const BoxDecoration(
            shape: BoxShape.circle,

            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,

              colors: [Color(0xFFF8FCFF), Color(0xFFE5F2FF), Color(0xFFBDDDFE)],
            ),

            boxShadow: [
              BoxShadow(
                color: Color(0x506CAAF4),
                blurRadius: 14,
                spreadRadius: 1,
                offset: Offset(0, 7),
              ),

              BoxShadow(
                color: Color(0xAAFFFFFF),
                blurRadius: 8,
                offset: Offset(-2, -3),
              ),
            ],
          ),

          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,

              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomCenter,

                colors: [
                  Color(0xFF4A8AFB),
                  Color(0xFF235FFF),
                  Color(0xFF1452F4),
                  Color(0xFF2380F9),
                ],

                stops: [0.0, 0.30, 0.70, 1.0],
              ),

              border: Border.all(color: const Color(0xFF83C4FF), width: 1.5),

              boxShadow: const [
                BoxShadow(
                  color: Color(0x604A9EFF),
                  blurRadius: 10,
                  spreadRadius: 1,
                  offset: Offset(0, 4),
                ),
              ],
            ),

            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,

              child: PressInk(
                customBorder: const CircleBorder(),

                cue: Cue.primary,
                onTap: onTabSelected == null && onAddPressed == null
                    ? null
                    : () {
                        if (onAddPressed != null) {
                          onAddPressed!();
                        } else {
                          onTabSelected?.call(3);
                        }
                      },

                splashColor: const Color(0x30FFFFFF),

                child: const Center(
                  child: CustomPaint(
                    size: Size(40, 40),

                    painter: _NavigationIconPainter(
                      icon: _NavigationIcon.add,
                      color: Colors.white,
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

// ==============================================
// CUSTOM NAVIGATION BACKGROUND
// ==============================================

class _NavigationBackgroundPainter extends CustomPainter {
  const _NavigationBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 572, size.height / 148);

    // Rounded floating pill with raised center shoulders.
    final Path background = Path()
      ..moveTo(58, 39)
      ..lineTo(222, 39)
      // Left shoulder around the central button
      ..cubicTo(240, 39, 239, 18, 260, 10)
      // Raised center
      ..quadraticBezierTo(287, -1, 314, 10)
      // Right shoulder around the central button
      ..cubicTo(335, 18, 334, 39, 352, 39)
      ..lineTo(518, 39)
      // Right rounded edge
      ..cubicTo(545, 39, 566, 60, 566, 86.5)
      ..cubicTo(566, 113, 545, 134, 518, 134)
      // Bottom edge
      ..lineTo(58, 134)
      // Left rounded edge
      ..cubicTo(31, 134, 10, 113, 10, 86.5)
      ..cubicTo(10, 60, 31, 39, 58, 39)
      ..close();

    // ==========================================
    // MAIN SOFT BLUE SHADOW
    // ==========================================

    final Paint shadowPaint = Paint()
      ..color = const Color(0x7082A9E8)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    canvas.drawPath(background.shift(const Offset(0, 8)), shadowPaint);

    // ==========================================
    // SECONDARY DEPTH SHADOW
    // ==========================================

    final Paint depthShadow = Paint()
      ..color = const Color(0x4081A9EC)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    canvas.drawPath(background.shift(const Offset(0, 3)), depthShadow);

    // ==========================================
    // ICY BLUE BACKGROUND GRADIENT
    // ==========================================

    final Paint backgroundPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,

        colors: [Color(0xFFF5FAFF), Color(0xFFF0F6FF), Color(0xFFE9F0FD)],

        stops: [0.0, 0.45, 1.0],
      ).createShader(const Rect.fromLTWH(0, 0, 572, 134));

    canvas.drawPath(background, backgroundPaint);

    // ==========================================
    // SOFT WHITE OUTER HIGHLIGHT
    // ==========================================

    final Paint borderPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,

        colors: [Color(0xFFFFFFFF), Color(0xCFFFFFFF), Color(0x60FFFFFF)],
      ).createShader(const Rect.fromLTWH(0, 0, 572, 134));

    canvas.drawPath(background, borderPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NavigationBackgroundPainter oldDelegate) =>
      false;
}

// ==============================================
// NAVIGATION ICON TYPES
// ==============================================

enum _NavigationIcon { home, search, add, messages, profile }

// ==============================================
// CUSTOM OUTLINE ICONS
// ==============================================

class _NavigationIconPainter extends CustomPainter {
  final _NavigationIcon icon;
  final Color color;

  const _NavigationIconPainter({required this.icon, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 40, size.height / 40);

    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    switch (icon) {
      // ========================================
      // HOME OUTLINE
      // ========================================

      case _NavigationIcon.home:
        final Path roof = Path()
          ..moveTo(3, 19)
          ..lineTo(20, 4)
          ..lineTo(37, 19);

        final Path house = Path()
          ..moveTo(7, 16)
          ..lineTo(7, 35)
          ..lineTo(16, 35)
          ..lineTo(16, 23)
          ..lineTo(24, 23)
          ..lineTo(24, 35)
          ..lineTo(33, 35)
          ..lineTo(33, 16);

        canvas.drawPath(roof, paint);
        canvas.drawPath(house, paint);

        break;

      // ========================================
      // SEARCH OUTLINE
      // ========================================

      case _NavigationIcon.search:
        canvas.drawCircle(const Offset(16, 16), 12, paint);

        canvas.drawLine(const Offset(25, 25), const Offset(35, 35), paint);

        break;

      // ========================================
      // ADD / PLUS
      // ========================================

      case _NavigationIcon.add:
        paint.strokeWidth = 3.8;

        canvas.drawLine(const Offset(5, 20), const Offset(35, 20), paint);

        canvas.drawLine(const Offset(20, 5), const Offset(20, 35), paint);

        break;

      // ========================================
      // MESSAGES OUTLINE
      // ========================================

      case _NavigationIcon.messages:
        final Path message = Path()
          ..moveTo(10, 5)
          ..lineTo(30, 5)
          ..quadraticBezierTo(36, 5, 36, 11)
          ..lineTo(36, 24)
          ..quadraticBezierTo(36, 29, 30, 29)
          ..lineTo(17, 29)
          ..lineTo(5, 37)
          ..lineTo(5, 11)
          ..quadraticBezierTo(5, 5, 10, 5)
          ..close();

        canvas.drawPath(message, paint);

        break;

      // ========================================
      // PROFILE OUTLINE
      // ========================================

      case _NavigationIcon.profile:
        canvas.drawCircle(const Offset(20, 10), 7.5, paint);

        final Path body = Path()
          ..moveTo(6, 34)
          ..lineTo(6, 29)
          ..cubicTo(6, 23, 12, 21, 20, 21)
          ..cubicTo(28, 21, 34, 23, 34, 29)
          ..lineTo(34, 34)
          ..quadraticBezierTo(34, 37, 31, 37)
          ..lineTo(9, 37)
          ..quadraticBezierTo(6, 37, 6, 34)
          ..close();

        canvas.drawPath(body, paint);

        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NavigationIconPainter oldDelegate) {
    return oldDelegate.icon != icon || oldDelegate.color != color;
  }
}
