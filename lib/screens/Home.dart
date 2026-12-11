import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/AppBar/AppBar.dart';
import 'package:semes_project/screens/CreateListing.dart';
import 'package:semes_project/screens/Profile.dart';
import 'package:semes_project/bottomNavigation/bottom_navigation.dart';
import 'package:semes_project/custom_widgets/ActionCard.dart';
import 'package:semes_project/custom_widgets/ItemCard.dart';
import 'package:semes_project/custom_widgets/SearchBar.dart';

class Home extends StatelessWidget {
  const Home({super.key});

  static const List<Map<String, dynamic>> mockLatestListings = [
    {
      'title': 'Sunglasses',
      'subtitle': 'Black frame sunglasses.',
      'color': 'Black',
      'location': 'Science Block,\nCOMSATS Sahiwal',
      'date': 'Sep 27, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1572635196237-14b3f281503f?auto=format&fit=crop&w=400&q=80',
      'status': 'Found',
      'isLost': false,
    },
    {
      'title': 'Backpack',
      'subtitle': 'SwissGear black waterproof backpack.',
      'color': 'Black',
      'location': 'Library Building, 2nd Floor',
      'date': 'Sep 28, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=400&q=80',
      'status': 'Missing',
      'isLost': true,
    },
    {
      'title': 'Wireless Earbuds',
      'subtitle': 'White AirPods Pro charging case.',
      'color': 'White',
      'location': 'Computer Lab 3, Block A',
      'date': 'Sep 26, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1606220588913-b3aacb4d2f46?auto=format&fit=crop&w=400&q=80',
      'status': 'Found',
      'isLost': false,
    },
    {
      'title': 'HydroFlask Bottle',
      'subtitle': 'Metallic blue water bottle with stickers.',
      'color': 'Blue',
      'location': 'Student Cafeteria Main Hall',
      'date': 'Sep 25, 2025',
      'imagePath': 'https://images.unsplash.com/photo-1602143407151-7111542de6e8?auto=format&fit=crop&w=400&q=80',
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
    final double horizontalPadding = screenWidth < 360 ? 14.0 : 23.0;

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
                top: 22,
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
                          style: GoogleFonts.fugazOne(
                            color: const Color(0xff07076C),
                            fontSize: 34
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
                              fontWeight: FontWeight.w600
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

            // Action Cards Category Section (4 Cards Visible, 5th Card Pushed Off-Screen Until Scrolled)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Fit exactly 4 cards inside available screen width
                  final double cardWidth = (constraints.maxWidth - (3 * 10)) / 4;

                  return ClipRect(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "Bags",
                              imageAsset: "assets/images/bag.png",
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "Glasses",
                              imageAsset: "assets/images/glases.png",
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "Bottles",
                              imageAsset: "assets/images/bottle.png",
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "Keys",
                              imageAsset: "assets/images/keys.png",
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 24), // Extra spacing to push 5th card completely off-screen
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "Phones",
                              imageAsset: "assets/images/mobile.png",
                              onTap: () {},
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: cardWidth,
                            child: ActionCard(
                              label: "More",
                              icon: Icons.grid_view_rounded,
                              onTap: () {},
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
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
            // Item Cards Vertical ListView
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: mockLatestListings.length,
                separatorBuilder: (context, index) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final item = mockLatestListings[index];
                  return ItemCard(
                    title: item['title'] as String,
                    subtitle: item['subtitle'] as String? ?? item['color'] as String,
                    location: item['location'] as String,
                    date: item['date'] as String,
                    imagePath: item['imagePath'] as String,
                    status: item['status'] as String?,
                    isLost: item['isLost'] as bool? ?? false,
                    onTap: () {},
                    onSaveTap: () {},
                    onMessageTap: () {},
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
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF07076C),

        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const CreateListing(),
            ),
          );
        },

        child: const Icon(
          Icons.add,
          color: Colors.white,
        ),
      ),
    );
  }
}
