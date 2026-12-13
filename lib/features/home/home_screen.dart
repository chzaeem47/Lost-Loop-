import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:semes_project/core/services/location_service.dart';
import 'package:semes_project/features/listings/services/item_card.dart';
import 'package:semes_project/features/location/location_picker_screen.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'package:semes_project/features/listings/create_listing/create_listing_screen.dart';
import 'package:semes_project/features/listings/listing_details/listing_details_screen.dart';
import 'package:semes_project/features/profile/profile_screen.dart';
import 'package:semes_project/shared/widgets/custom_bottom_navigation.dart';
import 'package:semes_project/features/home/widgets/action_card.dart';
import 'package:semes_project/shared/widgets/custom_search_bar.dart';
import 'package:semes_project/features/listings/listing_model.dart';
import 'package:semes_project/features/listings/listing_service.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {

  final ListingService listingService = ListingService();

  late final Stream<List<ListingModel>> listingsStream;

  Future<void> testCurrentLocation() async {
    try {
      final position =
      await LocationService().getCurrentLocation();

      debugPrint('Latitude: ${position.latitude}');
      debugPrint('Longitude: ${position.longitude}');
      debugPrint('Accuracy: ${position.accuracy} meters');

    } catch (e) {
      debugPrint('Location Error: $e');
    }
  }

  Widget buildLatestListings() {

    return StreamBuilder<List<ListingModel>>(

      stream: listingsStream,

      builder: (context, snapshot) {

        // LOADING STATE
        if (snapshot.connectionState ==
            ConnectionState.waiting) {

          return const Center(
            child: Padding(
              padding: EdgeInsets.all(30),
              child: CircularProgressIndicator(
                color: Color(0xFF143DF4),
              ),
            ),
          );
        }

        // ERROR STATE
        if (snapshot.hasError) {

          debugPrint(
            'LISTINGS ERROR: ${snapshot.error}',
          );

          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Unable to load listings.',
                style: TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final listings = snapshot.data ?? [];

        // EMPTY STATE
        if (listings.isEmpty) {

          return const Padding(
            padding: EdgeInsets.all(30),

            child: Center(
              child: Column(
                children: [

                  Icon(
                    Icons.inventory_2_outlined,
                    size: 55,
                    color: Colors.grey,
                  ),

                  SizedBox(height: 12),

                  Text(
                    'No listings yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  SizedBox(height: 6),

                  Text(
                    'Be the first to report a lost or found item.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }

        // DISPLAY REAL LISTINGS
        return ListView.separated(

          shrinkWrap: true,

          physics: const NeverScrollableScrollPhysics(),

          itemCount: listings.length,

          separatorBuilder: (context, index) =>
          const SizedBox(height: 14),

          itemBuilder: (context, index) {

            final listing = listings[index];

            final bool isLost = listing.type == 'lost';

            return ItemCard(

              key: ValueKey(listing.id),

              title: listing.title,

              subtitle: listing.description,

              location: listing.location,

              date: '${listing.incidentDate.day}/'
                  '${listing.incidentDate.month}/'
                  '${listing.incidentDate.year}',

              imagePath: listing.imageUrls.isNotEmpty
                  ? listing.imageUrls.first
                  : '',

              status: isLost ? 'Missing' : 'Found',

              isLost: isLost,

              onTap: () {

                Navigator.push(
                  context,

                  MaterialPageRoute(
                    builder: (context) => ListingDetails(
                      listing: listing,
                    ),
                  ),
                );
              },

              onSaveTap: () {},

              onMessageTap: () {},
            );
          },
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();

    listingsStream = listingService.getAllListings();
  }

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
            ElevatedButton(
              onPressed: () async {

                final LatLng? selectedLocation =
                await Navigator.push<LatLng>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LocationPickerScreen(),
                  ),
                );

                if (selectedLocation != null) {
                  debugPrint(
                    'Confirmed Latitude: ${selectedLocation.latitude}',
                  );

                  debugPrint(
                    'Confirmed Longitude: ${selectedLocation.longitude}',
                  );
                }
              },

              child: const Text('Test Location Picker'),
            ),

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

            // Real-time listings from Firestore
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: buildLatestListings(),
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

