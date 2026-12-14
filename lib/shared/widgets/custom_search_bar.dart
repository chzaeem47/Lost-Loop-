
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CustomSearchBar extends StatefulWidget {
  final VoidCallback? onTap;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const CustomSearchBar({
    super.key,
    this.onTap,
    this.controller,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  State<CustomSearchBar> createState() => _CustomSearchBarState();
}

class _CustomSearchBarState extends State<CustomSearchBar> {

  // Detect whether the search field is focused
  final FocusNode _focusNode = FocusNode();

  bool _isFocused = false;

  @override
  void initState() {
    super.initState();

    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!mounted) return;

    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {

        final double parentWidth = constraints.maxWidth;

        final double searchWidth =
        parentWidth < 350 ? parentWidth * 0.90 : 330.0;

        return SizedBox(
          height: 50,
          width: searchWidth,

          child: Stack(
            clipBehavior: Clip.none,

            children: [

              // ==========================
              // MAIN SEARCH BAR
              // ==========================

              Positioned.fill(
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,

                    height: 92,
                    width: searchWidth,

                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(60),

                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,

                        colors: [
                          Color(0xFFFFFFFF),
                          Color(0xFFE4EEFD),
                          Color(0xFFC8DAF6),
                        ],
                      ),

                      // Dynamic border color
                      border: Border.all(
                        color: _isFocused
                            ? const Color(0xFFF5F5F5)
                            : const Color(0xEFFFFFFF),

                        width: 2.5,
                      ),

                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x5082A9E8),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),

                        BoxShadow(
                          color: Color(0xB0FFFFFF),
                          blurRadius: 7,
                          offset: Offset(-2, -3),
                        ),

                        BoxShadow(
                          color: Color(0x1882A9E8),
                          blurRadius: 16,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),

                    child: Container(
                      height: 64,

                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),

                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,

                          colors: [
                            Color(0xFFF8FAFF),
                            Color(0xFFF0F5FF),
                            Color(0xFFE6EEFE),
                          ],

                          stops: [0.0, 0.48, 1.0],
                        ),
                      ),

                      child: TextField(
                        focusNode: _focusNode,

                        controller: widget.controller,
                        onChanged: widget.onChanged,

                        textInputAction: TextInputAction.search,

                        cursorColor: const Color(0xFF143DF4),

                        onSubmitted: (value) {
                          FocusScope.of(context).unfocus();

                          widget.onSubmitted?.call(value);
                        },

                        readOnly: widget.onTap != null,
                        onTap: widget.onTap,

                        textAlignVertical: TextAlignVertical.center,

                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF10143D),
                        ),

                        decoration: InputDecoration(
                          hintText: 'Search here',

                          hintStyle: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF75849E),
                          ),

                          // Move text slightly towards the right
                          contentPadding: EdgeInsets.only(
                            left: searchWidth * 0.37,
                          ),

                          suffixIcon: widget.controller != null &&
                              widget.onTap == null
                              ? ValueListenableBuilder<TextEditingValue>(
                            valueListenable: widget.controller!,

                            builder: (context, value, child) {
                              if (value.text.isNotEmpty) {
                                return IconButton(
                                  tooltip: 'Clear search',

                                  icon: const Icon(
                                    Icons.close,
                                    color: Color(0xFF143DF4),
                                  ),

                                  onPressed: () {
                                    widget.controller!.clear();
                                    widget.onChanged?.call('');
                                  },
                                );
                              }

                              return _buildSearchIcon();
                            },
                          )
                              : _buildSearchIcon(),

                          suffixIconConstraints:
                          const BoxConstraints(
                            minWidth: 60,
                            minHeight: 0,
                          ),

                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // ==========================
              // ORIGINAL 3D CARTOON
              // COMPLETELY UNCHANGED
              // ==========================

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

  // ==========================
  // GLOSSY BLUE SEARCH ICON
  // WITHOUT OUTER RING
  // ==========================

  Widget _buildSearchIcon() {
    return SizedBox(
      width: 60,
      height: 44,

      child: Center(
        child: Container(
          width: 40,
          height: 40,

          decoration: BoxDecoration(
            shape: BoxShape.circle,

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
              width: 1.5,
            ),

            boxShadow: const [
              BoxShadow(
                color: Color(0x604A9EFF),
                blurRadius: 6,
                spreadRadius: 1,
                offset: Offset(0, 3),
              ),

              BoxShadow(
                color: Color(0x30143DF4),
                blurRadius: 4,
                offset: Offset(0, 2),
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
    );
  }
}
