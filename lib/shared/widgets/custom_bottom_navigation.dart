import 'package:flutter/material.dart';

class CustomBottomNavigation extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int>? onTabSelected;

  const CustomBottomNavigation({
    super.key,
    this.selectedIndex = 0,
    this.onTabSelected,
  });

  @override
  State<CustomBottomNavigation> createState() => _CustomBottomNavigationState();
}

class _CustomBottomNavigationState extends State<CustomBottomNavigation> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.selectedIndex;
  }

  @override
  void didUpdateWidget(covariant CustomBottomNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _currentIndex = widget.selectedIndex;
    }
  }

  void _handleTabTap(int index) {
    setState(() {
      _currentIndex = index;
    });
    if (widget.onTabSelected != null) {
      widget.onTabSelected!(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding > 0 ? bottomPadding : 14),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: const Color(0xFF143DF4), // Primary Blue
          borderRadius: BorderRadius.circular(40), // Detached Floating Pill
          border: Border.all(
            color: const Color(0xFF00C8FF).withValues(alpha: 0.6), // Cyan Edge Highlight
            width: 1.5,
          ),
          boxShadow: [
            // Glassmorphism Outer Blue Glow
            BoxShadow(
              color: const Color(0xFF143DF4).withValues(alpha: 0.42),
              blurRadius: 20,
              spreadRadius: 2,
              offset: const Offset(0, 10),
            ),
            // Floating Depth Shadow
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Tab 0: Home
              _buildTabItem(
                index: 0,
                child: const Icon(
                  Icons.home_outlined,
                  color: Colors.white,
                  size: 26,
                ),
              ),

              // Tab 1: Search with Yellow Sparkle
              _buildTabItem(
                index: 1,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: const [
                    Icon(
                      Icons.search_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    Positioned(
                      top: -2,
                      right: -4,
                      child: Icon(
                        Icons.auto_awesome,
                        color: Color(0xFFFFE600), // Vibrant Yellow Sparkle
                        size: 13,
                      ),
                    ),
                  ],
                ),
              ),

              // Tab 2: Link / Matches
              _buildTabItem(
                index: 2,
                child: const Icon(
                  Icons.link_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),

              // Tab 3: Document / Reports
              _buildTabItem(
                index: 3,
                child: const Icon(
                  Icons.description_outlined,
                  color: Colors.white,
                  size: 25,
                ),
              ),

              // Tab 4: Profile / User Account
              _buildTabItem(
                index: 4,
                child: const Icon(
                  Icons.account_circle_outlined,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required Widget child,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => _handleTabTap(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF07076C) : Colors.transparent, // Fully Circular Dark Navy
              shape: BoxShape.circle,
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

