
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum ListingFilter { all, lost, found }

class ListingFilterBar extends StatelessWidget {
  final ListingFilter selected;
  final ValueChanged<ListingFilter> onChanged;
  final double height;

  const ListingFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.height = 42,
  });

  static const Color _navy = Color(0xFF10143D);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);

    return Container(
      height: height,
      padding: const EdgeInsets.all(2),

      // ==================================
      // MAIN OUTER CONTAINER
      // ==================================

      decoration: BoxDecoration(
        borderRadius: radius,

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [
            Color(0xFFF8FAFF),
            Color(0xFFEAF3FE),
            Color(0xFFD4E4FC),
            Color(0xFFCADDFB),
          ],

          stops: [
            0.0,
            0.35,
            0.75,
            1.0,
          ],
        ),

        border: Border.all(
          color: const Color(0xEFFFFFFF),
          width: 1.3,
        ),

        boxShadow: const [
          BoxShadow(
            color: Color(0x5082A9E8),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),

          BoxShadow(
            color: Color(0xB0FFFFFF),
            blurRadius: 5,
            offset: Offset(-2, -2),
          ),
        ],
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          _buildOption(
            ListingFilter.all,
            'All',
            Icons.grid_view_rounded,
          ),

          _buildOption(
            ListingFilter.lost,
            'Lost',
            Icons.search_rounded,
          ),

          _buildOption(
            ListingFilter.found,
            'Found',
            Icons.check_circle_outline_rounded,
          ),
        ],
      ),
    );
  }

  // ==================================
  // INDIVIDUAL FILTER OPTION
  // ==================================

  Widget _buildOption(
      ListingFilter value,
      String label,
      IconData icon,
      ) {
    final bool isSelected = selected == value;

    final Color contentColor =
    isSelected ? Colors.white : _navy;

    final radius = BorderRadius.circular(height / 2);

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,

        // Only ONE decorated container
        // for each selected option.

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,

          decoration: BoxDecoration(
            borderRadius: radius,

            // ==========================
            // SELECTED GLOSSY GRADIENT
            // ==========================

            gradient: isSelected
                ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,

              colors: [
                Color(0xFF2374F6),
                Color(0xFF5493F8),
                Color(0xFF095ADC),
                Color(0xFF80AEFA),
              ],

              stops: [
                0.0,
                0.35,
                0.75,
                1.0,
              ],
            )
                : null,

            // Single outer ring

            border: Border.all(
              color: isSelected
                  ? const Color(0xEFFFFFFF)
                  : Colors.transparent,

              width: 1.2,
            ),

            boxShadow: isSelected
                ? const [
              BoxShadow(
                color: Color(0x554A9EFF),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),

              BoxShadow(
                color: Color(0x70FFFFFF),
                blurRadius: 4,
                offset: Offset(-1, -1),
              ),
            ]
                : null,
          ),

          child: Material(
            color: Colors.transparent,
            borderRadius: radius,

            child: InkWell(
              borderRadius: radius,

              onTap: () {
                if (!isSelected) {
                  onChanged(value);
                }
              },

              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                  ),

                  child: FittedBox(
                    fit: BoxFit.scaleDown,

                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment:
                      MainAxisAlignment.center,

                      children: [

                        // FILTER ICON

                        Icon(
                          icon,
                          size: 21,
                          color: contentColor,
                        ),

                        const SizedBox(width: 8),

                        // FILTER LABEL

                        Text(
                          label,
                          maxLines: 1,
                          softWrap: false,

                          style: GoogleFonts.ibmPlexSans(
                            color: contentColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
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
    );
  }
}
