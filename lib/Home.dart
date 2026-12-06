import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/AppBar/AppBar.dart';
import 'package:semes_project/Profile.dart';
import 'package:semes_project/bottomNavigation/bottom_navigation.dart';
import 'package:semes_project/custom_widgets/ItemCard.dart';
import 'package:semes_project/custom_widgets/SearchBar.dart';

class Home extends StatelessWidget {
  const Home({super.key});

  static const List<Map<String, dynamic>> mockLatestListings = [
    {
      'title': 'Backpack',
      'color': 'Black',
      'location': 'Library Building',
      'date': 'Sep 28, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=400&q=80',
      'status': 'Missing',
      'isLost': true,
    },
    {
      'title': 'Earbuds',
      'color': 'White',
      'location': 'Science Block',
      'date': 'Sep 27, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1606220588913-b3aacb4d2f46?auto=format&fit=crop&w=400&q=80',
      'status': 'Found',
      'isLost': false,
    },
    {
      'title': 'Water Bottle',
      'color': 'Blue',
      'location': 'Cafeteria',
      'date': 'Sep 26, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1602143407151-7111542de6e8?auto=format&fit=crop&w=400&q=80',
      'status': 'Missing',
      'isLost': true,
    },
    {
      'title': 'Smartwatch',
      'color': 'Silver',
      'location': 'Gym Hall',
      'date': 'Sep 25, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1508685096489-7aacd43bd3b1?auto=format&fit=crop&w=400&q=80',
      'status': 'Missing',
      'isLost': true,
    },
    {
      'title': 'Laptop',
      'color': 'Space Gray',
      'location': 'Computer Lab',
      'date': 'Sep 24, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?auto=format&fit=crop&w=400&q=80',
      'status': 'Found',
      'isLost': false,
    },
    {
      'title': 'Umbrella',
      'color': 'Red',
      'location': 'Main Gate',
      'date': 'Sep 23, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1517479149777-5f3b6511d5ad?auto=format&fit=crop&w=400&q=80',
      'status': 'Missing',
      'isLost': true,
    },
  ];

  @override
  Widget build(BuildContext context) {
    // Get current Firebase user
    final user = FirebaseAuth.instance.currentUser;

    // Get profile picture
    final String fullName = user?.displayName?.trim() ?? '';

    final String firstName = fullName.isEmpty
        ? 'User'
        : fullName.split(' ').first;

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    // Responsive horizontal padding based on screen width
    final double horizontalPadding = screenWidth < 360 ? 14.0 : 20.0;

    return Scaffold(
      appBar: const AppbarWidget(),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Greeting Section
            Padding(
              padding: EdgeInsets.only(
                left: horizontalPadding,
                right: horizontalPadding,
                top: 24,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // LEFT SIDE: TEXT
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Hi $firstName",
                          style: GoogleFonts.lilyScriptOne(
                            color: const Color(0xff07076C),
                            fontSize: 33,
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(0, -8),
                          child: Text(
                            "lets find what are you looking for",
                            style: GoogleFonts.tinos(
                              color: const Color(0xff143DF4),
                              fontSize: 16,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Search Bar
            const CustomSearchBar(),

            const SizedBox(height: 16),

            // Action Cards Section (Lost & Found)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Row(
                children: [
                  // LOST CARD
                  Expanded(
                    child: Container(
                      height: 166,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),

                        // Glossy blue 3D surface
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF8EB2FF),
                            Color(0xFF376CFF),
                            Color(0xFF143DF4),
                            Color(0xFF0926AD),
                          ],
                          stops: [0.0, 0.25, 0.65, 1.0],
                        ),

                        boxShadow: [
                          // Blue outer glow
                          BoxShadow(
                            color: const Color(0xFF143DF4)
                                .withValues(alpha: 0.30),
                            blurRadius: 22,
                            spreadRadius: 2,
                            offset: const Offset(0, 8),
                          ),

                          // Top-left glossy highlight
                          BoxShadow(
                            color: Colors.white
                                .withValues(alpha: 0.65),
                            blurRadius: 12,
                            offset: const Offset(-4, -4),
                          ),
                        ],
                      ),

                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Stack(
                          children: [
                            // Glossy white reflection
                            Positioned(
                              top: -35,
                              left: -25,
                              child: Container(
                                width: 155,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0.45),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Soft blue reflection
                            Positioned(
                              bottom: -50,
                              right: -40,
                              child: Container(
                                width: 130,
                                height: 115,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      const Color(0xFF071D9B)
                                          .withValues(alpha: 0.35),
                                      const Color(0xFF071D9B)
                                          .withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Content
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  "assets/images/bag.png",
                                  width: 120,
                                  height: 85,
                                  fit: BoxFit.contain,
                                ),

                                Transform.translate(
                                  offset: const Offset(0, -3),
                                  child: Center(
                                    child: Text(
                                      "Lost Something?",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.tinos(
                                        fontSize: 17,
                                        fontStyle: FontStyle.italic,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),

                                Transform.translate(
                                  offset: const Offset(0, 1),
                                  child: Center(
                                    child: TextButton(
                                      style: TextButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: const Color(0xff143df4),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                      ),
                                      onPressed: () {},
                                      child: Text(
                                        "Report Lost",
                                        style: GoogleFonts.tinos(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // FOUND CARD
                  Expanded(
                    child: Container(
                      height: 166,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),

                        // Glossy blue 3D surface matching Lost card
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF8EB2FF),
                            Color(0xFF376CFF),
                            Color(0xFF143DF4),
                            Color(0xFF0926AD),
                          ],
                          stops: [0.0, 0.25, 0.65, 1.0],
                        ),

                        boxShadow: [
                          // Blue outer glow
                          BoxShadow(
                            color: const Color(0xFF143DF4)
                                .withValues(alpha: 0.30),
                            blurRadius: 22,
                            spreadRadius: 2,
                            offset: const Offset(0, 8),
                          ),

                          // Top-left glossy highlight
                          BoxShadow(
                            color: Colors.white
                                .withValues(alpha: 0.65),
                            blurRadius: 12,
                            offset: const Offset(-4, -4),
                          ),
                        ],
                      ),

                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Stack(
                          children: [
                            // Glossy white reflection
                            Positioned(
                              top: -35,
                              right: -25,
                              child: Container(
                                width: 155,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0.45),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Soft blue reflection
                            Positioned(
                              bottom: -50,
                              left: -40,
                              child: Container(
                                width: 130,
                                height: 115,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      const Color(0xFF071D9B)
                                          .withValues(alpha: 0.35),
                                      const Color(0xFF071D9B)
                                          .withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Content
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  "assets/images/box.png",
                                  width: 120,
                                  height: 85,
                                  fit: BoxFit.contain,
                                ),

                                Transform.translate(
                                  offset: const Offset(0, -3),
                                  child: Center(
                                    child: Text(
                                      "Found Something?",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.tinos(
                                        fontSize: 17,
                                        fontStyle: FontStyle.italic,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),

                                Transform.translate(
                                  offset: const Offset(0, 1),
                                  child: Center(
                                    child: TextButton(
                                      style: TextButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: const Color(0xff143df4),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                      ),
                                      onPressed: () {},
                                      child: Text(
                                        "Report Found",
                                        style: GoogleFonts.tinos(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Latest Listing Section Header
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Latest Listing",
                    style: GoogleFonts.tinos(
                      color: const Color(0xFF07076C),
                      fontSize: 18,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {},
                    child: Row(
                      children: [
                        Text(
                          "See All ",
                          style: GoogleFonts.tinos(
                            color: const Color(0xFF143DF4),
                            fontSize: 15,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: Color(0xFF143DF4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Item Cards Grid (Adaptive Columns: 2 cols on small screens, 3 cols on larger screens)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double width = constraints.maxWidth;
                  final int crossAxisCount = width < 340 ? 2 : 3;
                  final double childAspectRatio = width < 340 ? 0.66 : 0.70;

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: mockLatestListings.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 12,
                      childAspectRatio: childAspectRatio,
                    ),
                    itemBuilder: (context, index) {
                      final item = mockLatestListings[index];
                      return ItemCard(
                        title: item['title'] as String,
                        color: item['color'] as String,
                        location: item['location'] as String,
                        date: item['date'] as String,
                        imagePath: item['imagePath'] as String,
                        status: item['status'] as String?,
                        isLost: item['isLost'] as bool? ?? true,
                        onTap: () {},
                      );
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: CustomBottomNavigation(
        selectedIndex: 0,
        onTabSelected: (index) {
          if (index == 4) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const Profile()),
            );
          }
        },
      ),
    );
  }
}
