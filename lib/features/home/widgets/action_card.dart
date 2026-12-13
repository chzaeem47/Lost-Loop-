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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Glossy Bubbly 3D Glassmorphic Circle
          Container(
            width: 66,
            height: 66,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // Glossy White Outer Glass Ring Border
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  Color(0xFFBBE0FF),
                  Colors.white,
                ],
              ),
              boxShadow: [
                // Floating Blue Outer Glow Shadow
                BoxShadow(
                  color: const Color(0xFF143DF4).withValues(alpha: 0.38),
                  blurRadius: 5,
                  spreadRadius: 1,
                  offset: const Offset(0, 3),
                ),
                // Soft Top Highlight
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.8),
                  blurRadius: 3,
                  offset: const Offset(0, -1),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // Inflated 3D Blue Bubble Radial Gradient
                gradient: const RadialGradient(
                  center: Alignment(-0.4, -0.5),
                  radius: 1.25,
                  colors: [
                    Color(0xFF71A2FF), // Bright top-left light reflect
                    Color(0xFF376CFF), // Vibrant mid blue
                    Color(0xFF143DF4), // Primary blue
                    Color(0xFF071D9B), // Deep navy shade bottom-right
                  ],
                  stops: [0.0, 0.35, 0.72, 1.0],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: _buildInnerIcon(),
              ),
            ),
          ),

          const SizedBox(height: 6),

          // Label text below
          Text(
            label,
            style: GoogleFonts.tinos(
              color: const Color(0xFF07076C),
              fontSize: 14,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInnerIcon() {
    if (customIcon != null) {
      return customIcon!;
    }
    if (imageAsset != null && imageAsset!.isNotEmpty) {
      return Image.asset(
        imageAsset!,
        width:47,
        height:47,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Icon(
          icon ?? Icons.category_rounded,
          color: Colors.white,
          size: 40,
        ),
      );
    }
    return Icon(
      icon ?? Icons.category_rounded,
      color: Colors.white,
      size: 40,
    );
  }
}

