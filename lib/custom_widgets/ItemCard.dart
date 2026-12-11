import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ItemCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String location;
  final String date;
  final String imagePath;
  final String? status;
  final bool isLost;
  final bool isSaved;
  final VoidCallback? onTap;
  final VoidCallback? onSaveTap;
  final VoidCallback? onMessageTap;

  const ItemCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.location,
    required this.date,
    required this.imagePath,
    this.status,
    this.isLost = false,
    this.isSaved = false,
    this.onTap,
    this.onSaveTap,
    this.onMessageTap,
  });

  bool get _isNetworkImage =>
      imagePath.startsWith('http://') ||
          imagePath.startsWith('https://');

  static const Color blue = Color(0xFF143DF4);
  static const Color navy = Color(0xFF07076C);
  static const Color muted = Color(0xFF708099);

  @override
  Widget build(BuildContext context) {
    final String badgeText = status ?? (isLost ? "Missing" : "Found");
    final bool missing = isLost ||
        badgeText.toLowerCase().contains('missing') ||
        badgeText.toLowerCase().contains('lost');
    final Color badgeColor = missing ? const Color(0xFFE53E3E) : blue;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 126,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFE8EEF8),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: blue.withValues(alpha: 0.10),
              blurRadius: 14,
              spreadRadius: 1,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.8),
              blurRadius: 6,
              offset: const Offset(-2, -2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // LEFT IMAGE: Touches Top, Left, and Bottom of Card with Straight Right Line
              SizedBox(
                width: 112,
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    bottomLeft: Radius.circular(24),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        right: BorderSide(
                          color: Color(0xFFE8EEF8),
                          width: 1,
                        ),
                      ),
                    ),
                    child: _isNetworkImage
                        ? Image.network(
                            imagePath,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => _buildImageError(),
                          )
                        : Image.asset(
                            imagePath,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => _buildImageError(),
                          ),
                  ),
                ),
              ),

              // RIGHT DETAILS CONTENT
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Row 1: Status Badge + Bookmark Icon
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: missing
                                  ? const Color(0xFFFFEEEE)
                                  : const Color(0xFFE8EFFF),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: badgeColor.withValues(alpha: 0.15),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  missing
                                      ? Icons.error_rounded
                                      : Icons.check_circle_rounded,
                                  size: 12,
                                  color: badgeColor,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  badgeText,
                                  style: GoogleFonts.tinos(
                                    color: badgeColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          GestureDetector(
                            onTap: onSaveTap,
                            child: Container(
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFF0F5FF),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: blue,
                                size: 14,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Title
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.tinos(
                          color: navy,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontStyle: FontStyle.italic,
                        ),
                      ),

                      // Subtitle / Description
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.tinos(
                          color: muted,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),

                      // Location
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.location_on_rounded,
                              size: 12.5,
                              color: blue,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.tinos(
                                color: muted,
                                fontSize: 10,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Row 5: Date + Message Pill Button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                size: 12,
                                color: blue,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                date,
                                style: GoogleFonts.tinos(
                                  color: muted,
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: onMessageTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F5FF),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: blue,
                                  width: 1.1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 10,
                                    color: blue,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    "Message",
                                    style: GoogleFonts.tinos(
                                      color: blue,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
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
      color: const Color(0xFFF1F5FF),
      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF94A3B8),
          size: 26,
        ),
      ),
    );
  }
}
