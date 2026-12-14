
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ActionCard extends StatelessWidget {
  final String label;
  final IconData? icon;
  final String? imageAsset;
  final Widget? customIcon;
  final VoidCallback? onTap;

  const ActionCard({
    super.key,
    required this.label,
    this.icon,
    this.imageAsset,
    this.customIcon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,

      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [

          // ==================================
          // OUTER SOFT CIRCULAR RING
          // ==================================

          Container(
            width: 66,
            height: 66,

            padding: const EdgeInsets.all(1),

            decoration: BoxDecoration(
              shape: BoxShape.circle,

              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,

                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFEAF3FE),
                  Color(0xFFD4E4FC),
                  Color(0xFFB7CEF5),
                ],

                stops: [
                  0.0,
                  0.35,
                  0.70,
                  1.0,
                ],
              ),

              border: Border.all(
                color: const Color(0xDFFFFFFF),
                width: 1,
              ),

              boxShadow: const [

                // Main soft blue depth
                BoxShadow(
                  color: Color(0x6082A9E8),
                  blurRadius: 8,
                  spreadRadius: 0,
                  offset: Offset(0, 4),
                ),

                // Upper white highlight
                BoxShadow(
                  color: Color(0xB0FFFFFF),
                  blurRadius: 6,
                  offset: Offset(-2, -2),
                ),

                // Subtle ambient shadow
                BoxShadow(
                  color: Color(0x2082A9E8),
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
            ),

            // ==================================
            // INNER GLOSSY BLUE CIRCLE
            // ==================================

            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,

                // Same gradient as bottom navigation
                // and search button

                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,

                  colors: [
                    Color(0xFF4A8AFB),
                    Color(0xFF235FFF),
                    Color(0xFF1452F4),
                    Color(0xFF2380F9),
                  ],

                  stops: [
                    0.0,
                    0.30,
                    0.70,
                    1.0,
                  ],
                ),

                border: Border.all(
                  color: const Color(0xFF83C4FF),
                  width: 1.2,
                ),

                boxShadow: const [

                  BoxShadow(
                    color: Color(0x404A9EFF),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),

              child: Stack(
                alignment: Alignment.center,

                children: [

                  // ============================
                  // SOFT GLOSSY REFLECTION
                  // ============================

                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,

                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.center,

                            colors: [
                              Colors.white.withValues(
                                alpha: 0.20,
                              ),

                              Colors.white.withValues(
                                alpha: 0.0,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ============================
                  // ORIGINAL INNER IMAGE / ICON
                  // ============================

                  Center(
                    child: _buildInnerIcon(),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 6),

          // ==================================
          // CATEGORY LABEL
          // ==================================

          Text(
            label,
            maxLines: 1,
            softWrap: false,

            style: GoogleFonts.ibmPlexSans(
              color: const Color(0xFF10143D),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ORIGINAL IMAGE AND ICON FUNCTIONALITY
  // ==========================================

  Widget _buildInnerIcon() {

    if (customIcon != null) {
      return customIcon!;
    }

    if (imageAsset != null &&
        imageAsset!.isNotEmpty) {

      return Image.asset(
        imageAsset!,

        width: 47,
        height: 47,

        fit: BoxFit.contain,

        errorBuilder: (context, error, stackTrace) {
          return Icon(
            icon ?? Icons.category_rounded,
            color: Colors.white,
            size: 40,
          );
        },
      );
    }

    return Icon(
      icon ?? Icons.category_rounded,
      color: Colors.white,
      size: 40,
    );
  }
}
