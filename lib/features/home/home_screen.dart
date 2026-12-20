import 'package:semes_project/features/messaging/chat_screen.dart';
import 'package:semes_project/features/search/search_screen.dart';
import 'package:semes_project/features/search/recent_search_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'
    show CupertinoSliverRefreshControl, RefreshIndicatorMode;
import 'package:semes_project/shared/widgets/custom_loader.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/search/search_service.dart';
import 'package:semes_project/features/listings/services/item_card.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'package:semes_project/features/listings/listing_details/listing_details_screen.dart';
import 'package:semes_project/features/home/widgets/action_card.dart';
import 'package:semes_project/shared/widgets/custom_search_bar.dart';
import 'package:semes_project/features/listings/listing_model.dart';
import 'package:semes_project/features/listings/listing_service.dart';
import 'package:semes_project/shared/widgets/listing_filter_bar.dart';
import 'package:semes_project/shared/widgets/set_location.dart';
import 'package:semes_project/shared/widgets/weather_card.dart';


class Home extends StatefulWidget {
  final void Function(String query, String? category)? onOpenSearch;
  const Home({super.key, this.onOpenSearch});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {

  final ListingService listingService = ListingService();

  late Stream<List<ListingModel>> listingsStream;
  final GlobalKey<WeatherCardState> _weatherKey = GlobalKey<WeatherCardState>();

  // Use the server snapshot immediately, then keep listening for live updates.
  Stream<List<ListingModel>> _watchAfterRefresh(List<ListingModel> fresh) async* {
    yield fresh;
    yield* listingService.getAllListings();
  }

  Future<void> _refreshListings() async {
    final fresh = await listingService.fetchAllListingsFromServer()
        .timeout(const Duration(seconds: 20));
    if (!mounted) return;
    setState(() => listingsStream = _watchAfterRefresh(fresh));
  }

  Future<void> _refreshWeather() async {
    final weather = _weatherKey.currentState;
    if (weather != null) await weather.refreshWeather();
  }

  Future<void> _refreshHome() async {
    try {
      // Both operations run concurrently. The refresh control remains visible
      // until both finish, even if one of them fails.
      await Future.wait<void>([
        _refreshListings(),
        _refreshWeather(),
      ]);
    } catch (error) {
      debugPrint('LostLoop refresh failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text(
          'Some data could not be refreshed. Check your connection and try again.',
        )),
      );
    }
  }

  Widget _buildRefreshLoader(
      BuildContext context,
      RefreshIndicatorMode mode,
      double pulledExtent,
      double triggerDistance,
      double indicatorExtent,
      ) {
    if (mode == RefreshIndicatorMode.inactive || pulledExtent <= 0) {
      return const SizedBox.shrink();
    }
    final size = (pulledExtent - 4).clamp(0.0, 56.0).toDouble();
    if (size == 0) return const SizedBox.shrink();
    return SizedBox(
      height: pulledExtent,
      child: Center(child: CustomLoader(size: size)),
    );
  }

  final SearchService _searchService = SearchService();
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  SelectedLocation? _selectedLocation;
  ListingFilter _listingFilter = ListingFilter.all;

  void _onSearchChanged(String value) {
    if (_query == value) return;
    setState(() => _query = value);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void openSearch({String query = '', String? category}) {
    FocusScope.of(context).unfocus();
    if (widget.onOpenSearch != null) {
      widget.onOpenSearch!(query, category);
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: query, initialCategory: category)));
  }

  Widget buildLatestListings() {

    return StreamBuilder<List<ListingModel>>(

      stream: listingsStream,

      builder: (context, snapshot) {

        // LOADING STATE
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {

          return const Center(
            child: Padding(
                padding: EdgeInsets.all(30),
                child: CustomLoader(size:100)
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

        final allListings = snapshot.data ?? <ListingModel>[];

        // Apply the selected listing type before applying text search.
        final filteredListings = switch (_listingFilter) {
          ListingFilter.all => allListings,
          ListingFilter.lost => allListings
              .where((listing) => listing.type == 'lost')
              .toList(),
          ListingFilter.found => allListings
              .where((listing) => listing.type == 'found')
              .toList(),
        };

        final isSearching = _searchService.normalizeText(_query).isNotEmpty;
        final listings = isSearching
            ? _searchService.searchListings(
            listings: filteredListings, query: _query)
            : filteredListings;

        if (isSearching && listings.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.search_off, size: 48, color: Colors.grey),
                const SizedBox(height: 12),
                const Text('No matching listings'),
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                  child: const Text('Clear search'),
                ),
              ],
            ),
          );
        }

        // EMPTY STATE: reuse the same illustration for every listing filter.
        if (listings.isEmpty) {
          final emptyTitle = switch (_listingFilter) {
            ListingFilter.all => 'No Listing Yet',
            ListingFilter.lost => 'No Lost Items Yet',
            ListingFilter.found => 'No Found Items Yet',
          };
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/no_listings_empty.png',
                    width: 170,
                    height: 120,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 150,
                      height: 100,
                      child: Icon(
                        Icons.inventory_2_outlined,
                        size: 55,
                        color: Color(0xFF143DF4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    emptyTitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 17,
                      fontStyle: FontStyle.italic,
                      color: const Color(0xFF14308A),
                      fontWeight: FontWeight.w600,
                    ),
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

              postedAt: listing.createdAt,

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

              onMessageTap: () => openListingChat(context, listing),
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
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    // MainShell.extendBody supplies the navigation bar height in this padding.
    final double bottomNavigationClearance = mediaQuery.padding.bottom;

    // Responsive horizontal padding based on screen width
    final double horizontalPadding = screenWidth < 360 ? 14.0 : 23.0;

    return Scaffold(
      backgroundColor: AppbarWidget.background,
      appBar: const AppbarWidget(),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          CupertinoSliverRefreshControl(
            refreshTriggerPullDistance: 100,
            refreshIndicatorExtent: 64,
            onRefresh: _refreshHome,
            builder: _buildRefreshLoader,
          ),
          SliverToBoxAdapter(
            child: Column(
              children: [
                // Location and live weather
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 1,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SelectLocation(
                                  height: 27,
                                  location: _selectedLocation,
                                  autoLocate: true,
                                  onChanged: (location) {
                                    setState(() => _selectedLocation = location);
                                  },
                                ),
                                const SizedBox(height: 4),
                                const _NearbyItemsButton(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 1,
                            child: WeatherCard(
                              key: _weatherKey,
                              height: 65,
                              location: _selectedLocation,
                            ),
                          ),
                        ],
                      ),
                      const WeatherAttribution(),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: CustomSearchBar(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    onSubmitted: (value) async {
                      final uid = FirebaseAuth.instance.currentUser?.uid;
                      if (uid == null) return;
                      try {
                        await RecentSearchService.instance.save(uid, value, _searchService.normalizeText(value));
                      } catch (_) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to save recent search')));
                      }
                    },
                  ),
                ),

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
                                  onTap: () => openSearch(category: 'Bags'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: cardWidth,
                                child: ActionCard(
                                  label: "Glasses",
                                  imageAsset: "assets/images/glases.png",
                                  onTap: () => openSearch(query: 'glasses'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: cardWidth,
                                child: ActionCard(
                                  label: "Bottles",
                                  imageAsset: "assets/images/bottle.png",
                                  onTap: () => openSearch(query: 'bottle'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: cardWidth,
                                child: ActionCard(
                                  label: "Keys",
                                  imageAsset: "assets/images/keys.png",
                                  onTap: () => openSearch(category: 'Keys'),
                                ),
                              ),
                              const SizedBox(width: 24), // Extra spacing to push 5th card completely off-screen
                              SizedBox(
                                width: cardWidth,
                                child: ActionCard(
                                  label: "Phones",
                                  imageAsset: "assets/images/mobile.png",
                                  onTap: () => openSearch(query: 'phone'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: cardWidth,
                                child: ActionCard(
                                  label: "More",
                                  icon: Icons.grid_view_rounded,
                                  onTap: () => openSearch(),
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
                        _searchService.normalizeText(_query).isEmpty
                            ? "Latest Listing"
                            : "Search Results",
                        style: GoogleFonts.tinos(
                          color: const Color(0xFF07076C),
                          fontSize: 18,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => openSearch(query: _query),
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
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                  ),
                  child: ListingFilterBar(
                    height: 42,
                    selected: _listingFilter,
                    onChanged: (filter) {
                      setState(() {
                        _listingFilter = filter;
                      });
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // Real-time listings from Firestore
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: buildLatestListings(),
                ),

                SizedBox(height: 24 + bottomNavigationClearance),
              ],
            ),
          ),
        ],
      ),
      // floatingActionButton: Padding(
      //   padding: EdgeInsets.only(bottom: bottomNavigationClearance),
      //   child: FloatingActionButton(
      //     backgroundColor: const Color(0xFF07076C),
      //
      //     onPressed: () {
      //       Navigator.push(
      //         context,
      //         MaterialPageRoute(
      //           builder: (context) => const CreateListing(),
      //         ),
      //       );
      //     },
      //
      //     child: const Icon(
      //       Icons.add,
      //       color: Colors.white,
      //     ),
      //   ),
      // ),
    );
  }
}

/// UI-only placeholder. Distance-based filtering will be implemented later.
class _NearbyItemsButton extends StatelessWidget {
  const _NearbyItemsButton();

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(15));

    return Semantics(
      button: true,
      child: Container(
        height: 27,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF8FAFF), Color(0xFFE6EEFE)],
          ),
          border: Border.all(color: const Color(0xEFFFFFFF), width: 1.1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x5082A9E8),
              blurRadius: 7,
              offset: Offset(0, 3),
            ),
            BoxShadow(
              color: Color(0xB0FFFFFF),
              blurRadius: 5,
              offset: Offset(-2, -2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              // TODO: Show listings within 50–100 metres of the user's GPS position.
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  const Icon(Icons.near_me_outlined,
                      color: Color(0xFF143DF4), size: 21),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Nearby Items',
                        maxLines: 1,
                        softWrap: false,
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF10143D),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_right_rounded,
                      color: Color(0xFF10143D), size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
