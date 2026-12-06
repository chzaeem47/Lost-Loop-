import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ItemCard extends StatelessWidget {
  final String title;
  final String color;
  final String location;
  final String date;
  final String imagePath;
  final String? status; // "Missing", "Found", "Lost", etc.
  final bool isLost; // true = Missing (Red tag), false = Found (Blue tag)
  final VoidCallback? onTap;
  final double? width;
  final double? height;

  const ItemCard({
    super.key,
    required this.title,
    required this.color,
    required this.location,
    required this.date,
    required this.imagePath,
    this.status,
    this.isLost = true,
    this.onTap,
    this.width,
    this.height,
  });

  bool get _isNetworkImage =>
      imagePath.startsWith('http://') || imagePath.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    // Status text & colors
    final String badgeText = status ?? (isLost ? "Missing" : "Found");
    final bool isMissingTag = isLost ||
        badgeText.toLowerCase().contains('missing') ||
        badgeText.toLowerCase().contains('lost');

    final Color badgeBg = isMissingTag
        ? const Color(0xFFFEF2F2) // Light Red background for Missing
        : const Color(0xFFEFF6FF); // Light Blue background for Found

    final Color badgeBorder = isMissingTag
        ? const Color(0xFFFECACA) // Red border
        : const Color(0xFFBFDBFE); // Blue border

    final Color badgeTextColor = isMissingTag
        ? const Color(0xFFDC2626) // Deep Red text
        : const Color(0xFF143DF4); // Primary Blue text

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFE8EEF8),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF07076C).withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(7.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Image with rounded corners
              Expanded(
                flex: 58,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: SizedBox(
                    width: double.infinity,
                    height: double.infinity,
                    child: _isNetworkImage
                        ? Image.network(
                            imagePath,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildImageError(),
                          )
                        : Image.asset(
                            imagePath,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildImageError(),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 6),

              // Details Section
              Expanded(
                flex: 42,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      // Title + Status Badge Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.tinos(
                                color: const Color(0xFF07076C),
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: badgeBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              badgeText,
                              style: GoogleFonts.tinos(
                                color: badgeTextColor,
                                fontSize: 9,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Color Subtitle
                      Text(
                        color,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.tinos(
                          color: const Color(0xFF708099),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 6),

                      // Location Row
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 11.5,
                            color: Color(0xFF708099),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.tinos(
                                color: const Color(0xFF708099),
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 2),

                      // Date Row
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 10.5,
                            color: Color(0xFF708099),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              date,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.tinos(
                                color: const Color(0xFF708099),
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageError() {
    return Container(
      color: const Color(0xFFF1F5F9),
      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF94A3B8),
          size: 24,
        ),
      ),
    );
  }
}
