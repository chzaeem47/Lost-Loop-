import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CustomSearchBar extends StatelessWidget {
  final VoidCallback? onTap;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  const CustomSearchBar({super.key, this.onTap, this.controller, this.onChanged, this.onSubmitted});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double parentWidth = constraints.maxWidth;
        final double searchWidth = parentWidth < 350 ? (parentWidth * 0.90) : 330.0;

        return SizedBox(
          height: 50,
          width: searchWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // TextField: uses the available search width
              Positioned.fill(
                child: Center(
                  child: Container(
                      height: 92,
                      width: searchWidth,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(60),
                        border: Border.all(
                          color: const Color(0xFFB5B5B5),
                          width: 2.5,
                        ),
                      ),
                      child:
                      Container(
                        height: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40),

                          // Soft raised surface
                          color: const Color(0xFFF2F5FF),

                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF143DF4).withValues(alpha: 0.13),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                            BoxShadow(
                              color: const Color(0xFFD5DFFF).withValues(alpha: 0.8),
                              blurRadius: 8,
                              offset: const Offset(2, 3),
                            ),
                          ],
                        ),

                        child: TextField(
                          controller: controller,
                          onChanged: onChanged,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (value) {
                            FocusScope.of(context).unfocus();
                            onSubmitted?.call(value);
                          },
                          readOnly: onTap != null,
                          onTap: onTap,
                          textAlignVertical: TextAlignVertical.center,

                          decoration: InputDecoration(
                            hintText: 'Search here',

                            hintStyle: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFF858585),
                            ),

                            contentPadding: EdgeInsets.only(
                              left: searchWidth * 0.33,
                            ),

                            suffixIcon: controller != null && controller!.text.isNotEmpty && onTap == null
                                ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, color: Color(0xFF143DF4)),
                              onPressed: () {
                                controller!.clear();
                                onChanged?.call('');
                              },
                            )
                                : Padding(
                              padding: const EdgeInsets.all(3.5),
                              child: Container(
                                width: 52,
                                height: 52,

                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,

                                  // Inflated 3D blue bubble
                                  gradient: const RadialGradient(
                                    center: Alignment(-0.1, -0.6),
                                    radius: 1.5,
                                    colors: [
                                      Color(0xFF719DFF),
                                      Color(0xFF143df4),
                                      Color(0xFF143DF4),
                                      Color(0xFF719DFF),
                                    ],
                                    stops: [0.0, 0.35, 0.72, 1.0],
                                  ),

                                  boxShadow: [
                                    // Deep floating shadow
                                    BoxShadow(
                                      color: const Color(0xFF143DF4)
                                          .withValues(alpha: 0.3),
                                      blurRadius: 5,
                                      spreadRadius: 1,
                                      offset: const Offset(0, 5),
                                    ),

                                    // Soft lower depth
                                    BoxShadow(
                                      color: const Color(0xFF071D9B)
                                          .withValues(alpha: 0.2),
                                      blurRadius: 5,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),

                                child: Center(
                                  child: SvgPicture.asset(
                                    'assets/images/search_icon.svg',
                                    width: 27,
                                    height: 27,
                                    colorFilter: const ColorFilter.mode(
                                      Colors.white,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            suffixIconConstraints: const BoxConstraints(
                              minWidth: 60,
                              minHeight: 60,
                            ),

                            border: InputBorder.none,
                          ),
                        ),
                      )
                  ),
                ),
              ),

              // Cartoon: independently positioned over TextField
              Positioned(
                left: 1,
                top: -79,
                child: IgnorePointer(
                  child: Image.asset(
                    'assets/images/search_icon_3d.png',
                    width: 108,
                    height: 200,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}


