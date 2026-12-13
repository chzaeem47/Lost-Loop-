import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/listings/listing_model.dart';
import 'package:semes_project/features/listings/create_listing/create_listing_screen.dart';
import 'my_listings_actions.dart';
import 'package:semes_project/features/listings/listing_details/listing_details_screen.dart';

class MyListings extends StatefulWidget {
  final bool embedded;
  const MyListings({super.key, this.embedded = false});

  @override
  State<MyListings> createState() => _MyListingsState();
}

class _MyListingsState extends State<MyListings> {

  static const Color primaryColor = Color(0xFF07076C);
  static const Color secondaryColor = Color(0xFF143DF4);

  final MyListingsActions listingService = MyListingsActions();

  late Stream<List<ListingModel>> listingsStream;

  String selectedFilter = 'all';

  @override
  void initState() {
    super.initState();

    listingsStream = listingService.getMyListings();
  }

  // RETRY FAILED REQUEST
  void retryLoading() {
    setState(() {
      listingsStream = listingService.getMyListings();
    });
  }
  final Set<String> busyListingIds = {};

  Future<void> deleteListing(ListingModel listing) async {

    // Prevent duplicate deletion requests
    if (busyListingIds.contains(listing.id)) {
      return;
    }

    // Ask for confirmation
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(

          icon: const Icon(
            Icons.delete_outline,
            color: Colors.red,
            size: 40,
          ),

          title: const Text('Delete Listing?'),

          content: Text(
            'Are you sure you want to delete '
                '"${listing.title}"?\n\n'
                'This action cannot be undone.',
          ),

          actions: [

            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),

              onPressed: () {
                Navigator.pop(dialogContext, true);
              },

              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    // Stop if user cancelled
    if (!mounted || confirmed != true) return;

    if (busyListingIds.contains(listing.id)) {
      return;
    }

    // Start loading
    setState(() {
      busyListingIds.add(listing.id);
    });

    try {

      // Delete from Firestore
      await listingService.deleteListing(listing.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Listing deleted successfully!',
          ),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e) {

      debugPrint('DELETE LISTING ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to delete listing. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );

    } finally {

      if (mounted) {
        setState(() {
          busyListingIds.remove(listing.id);
        });
      }
    }
  }

  // RESOLVE OR REOPEN A LISTING
  Future<void> changeListingStatus(
      ListingModel listing, {
        required bool resolve,
      }) async {
    if (!mounted || busyListingIds.contains(listing.id)) return;

    // Lock this listing before opening the confirmation dialog.
    setState(() => busyListingIds.add(listing.id));
    final actionColor = resolve ? Colors.green : secondaryColor;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(
            resolve ? Icons.check_circle_outline : Icons.refresh,
            color: actionColor,
            size: 40,
          ),
          title: Text(resolve ? 'Mark as Resolved?' : 'Reopen Listing?'),
          content: Text(
            resolve
                ? '"${listing.title}" will be removed from Home but retained in My Listings.'
                : '"${listing.title}" will become active and appear on Home again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: actionColor,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(resolve ? 'Resolve' : 'Reopen'),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;

      if (resolve) {
        await listingService.markAsResolved(listing.id);
      } else {
        await listingService.reopenListing(listing.id);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resolve
              ? 'Listing marked as resolved!'
              : 'Listing reopened successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('LISTING STATUS ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to update listing status. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => busyListingIds.remove(listing.id));
      }
    }
  }

  Widget buildManagementMenu(ListingModel listing) {

    final bool isBusy =
    busyListingIds.contains(listing.id);

    if (isBusy) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: secondaryColor,
          ),
        ),
      );
    }

    return PopupMenuButton<String>(

      icon: const Icon(
        Icons.more_vert_rounded,
        color: primaryColor,
      ),

      tooltip: 'Manage Listing',

      onSelected: (value) async {

        if (value == 'edit') {
          await editListing(listing);
        }

        else if (value == 'resolve') {
          await changeListingStatus(listing, resolve: true);
        }
        else if (value == 'reopen') {
          await changeListingStatus(listing, resolve: false);
        }

        else if (value == 'delete') {
          await deleteListing(listing);
        }
      },

      itemBuilder: (context) => [

        const PopupMenuItem<String>(
          value: 'edit',

          child: Row(
            children: [

              Icon(
                Icons.edit_outlined,
                color: secondaryColor,
              ),

              SizedBox(width: 12),

              Text('Edit Listing'),
            ],
          ),
        ),

        if (listing.status == 'active')
          const PopupMenuItem<String>(
            value: 'resolve',
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.green),
                SizedBox(width: 12),
                Text('Mark as Resolved', style: TextStyle(color: Colors.green)),
              ],
            ),
          ),
        if (listing.status == 'resolved')
          const PopupMenuItem<String>(
            value: 'reopen',
            child: Row(
              children: [
                Icon(Icons.refresh, color: secondaryColor),
                SizedBox(width: 12),
                Text('Reopen Listing', style: TextStyle(color: secondaryColor)),
              ],
            ),
          ),

        const PopupMenuItem<String>(
          value: 'delete',

          child: Row(
            children: [

              Icon(
                Icons.delete_outline,
                color: Colors.red,
              ),

              SizedBox(width: 12),

              Text(
                'Delete Listing',
                style: TextStyle(
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


  // DATE FORMATTING
  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  // STATISTICS CARD
  Widget buildStatCard(
      String label,
      int count,
      Color color,
      ) {

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 18,
          horizontal: 6,
        ),

        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(15),

          border: Border.all(
            color: color.withValues(alpha: 0.15),
          ),
        ),

        child: Column(
          children: [

            Text(
              count.toString(),

              style: GoogleFonts.tinos(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              label,

              style: GoogleFonts.tinos(
                fontSize: 14,
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> editListing(ListingModel listing) async {
    if (!mounted || busyListingIds.contains(listing.id)) return;

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => CreateListing(
          existingListing: listing,
        ),
      ),
    );
  }

  // LISTING STATISTICS
  Widget buildStatistics(List<ListingModel> listings) {

    final total = listings.length;

    final active = listings.where(
          (listing) => listing.status == 'active',
    ).length;

    final resolved = listings.where(
          (listing) => listing.status == 'resolved',
    ).length;

    return Row(
      children: [

        buildStatCard(
          'Total',
          total,
          primaryColor,
        ),

        const SizedBox(width: 10),

        buildStatCard(
          'Active',
          active,
          secondaryColor,
        ),

        const SizedBox(width: 10),

        buildStatCard(
          'Resolved',
          resolved,
          Colors.green,
        ),
      ],
    );
  }

  // FILTER BUTTON
  Widget buildFilterButton(
      String label,
      String value,
      int count,
      ) {

    final bool isSelected = selectedFilter == value;

    return Expanded(
      child: GestureDetector(

        onTap: () {
          setState(() {
            selectedFilter = value;
          });
        },

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),

          padding: const EdgeInsets.symmetric(
            vertical: 12,
          ),

          decoration: BoxDecoration(
            color: isSelected
                ? secondaryColor
                : const Color(0xFFF0F5FF),

            borderRadius: BorderRadius.circular(12),
          ),

          child: Text(
            '$label ($count)',

            textAlign: TextAlign.center,

            style: GoogleFonts.tinos(
              fontSize: 15,

              color: isSelected
                  ? Colors.white
                  : primaryColor,

              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // ALL, LOST AND FOUND FILTERS
  Widget buildFilters(List<ListingModel> listings) {

    final lostCount = listings.where(
          (listing) => listing.type == 'lost',
    ).length;

    final foundCount = listings.where(
          (listing) => listing.type == 'found',
    ).length;

    return Row(
      children: [

        buildFilterButton(
          'All',
          'all',
          listings.length,
        ),

        const SizedBox(width: 8),

        buildFilterButton(
          'Lost',
          'lost',
          lostCount,
        ),

        const SizedBox(width: 8),

        buildFilterButton(
          'Found',
          'found',
          foundCount,
        ),
      ],
    );
  }

  // IMAGE PLACEHOLDER
  Widget buildImagePlaceholder() {

    return Container(
      color: const Color(0xFFF0F2F8),

      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 35,
          color: Colors.grey,
        ),
      ),
    );
  }

  // LISTING IMAGE
  Widget buildListingImage(ListingModel listing) {

    return SizedBox(
      width: 95,
      height: 110,

      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),

        child: listing.imageUrls.isEmpty
            ? buildImagePlaceholder()
            : Image.network(
          listing.imageUrls.first,

          fit: BoxFit.cover,

          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            return buildImagePlaceholder();
          },
        ),
      ),
    );
  }

  // REUSABLE BADGE
  Widget buildBadge(String label, Color color) {

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 4,
      ),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
      ),

      child: Text(
        label,

        style: GoogleFonts.tinos(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // OPEN LISTING DETAILS
  void openListingDetails(ListingModel listing) {

    Navigator.push(
      context,

      MaterialPageRoute(
        builder: (context) => ListingDetails(
          listing: listing,
        ),
      ),
    );
  }

  // PERSONAL LISTING CARD
  Widget buildListingCard(ListingModel listing) {

    final bool isLost = listing.type == 'lost';

    final bool isResolved =
        listing.status == 'resolved';

    return GestureDetector(

      onTap: busyListingIds.contains(listing.id)
          ? null
          : () => openListingDetails(listing),

      child: Container(
        padding: const EdgeInsets.all(12),

        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),

          border: Border.all(
            color: const Color(0xFFE8EEF8),
          ),

          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),

        child: Row(
          children: [

            buildListingImage(listing),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [

                  // TYPE AND STATUS
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,

                    children: [

                      buildBadge(
                        isLost ? 'Missing' : 'Found',

                        isLost
                            ? Colors.red
                            : secondaryColor,
                      ),

                      buildBadge(
                        isResolved
                            ? 'Resolved'
                            : 'Active',

                        isResolved
                            ? Colors.green
                            : Colors.orange.shade800,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // TITLE
                  Text(
                    listing.title,

                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,

                    style: GoogleFonts.tinos(
                      fontSize: 19,
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  // DESCRIPTION
                  Text(
                    listing.description,

                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 7),

                  // LOCATION
                  Row(
                    children: [

                      const Icon(
                        Icons.location_on_outlined,
                        color: secondaryColor,
                        size: 15,
                      ),

                      const SizedBox(width: 4),

                      Expanded(
                        child: Text(
                          listing.location,

                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,

                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  // INCIDENT DATE
                  Row(
                    children: [

                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 15,
                        color: secondaryColor,
                      ),

                      const SizedBox(width: 4),

                      Text(
                        formatDate(listing.incidentDate),

                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            buildManagementMenu(listing),
          ],
        ),
      ),
    );
  }

  // EMPTY STATE
  Widget buildEmptyState(bool hasListings) {

    final String message = !hasListings
        ? 'You have not published any listings yet.'
        : selectedFilter == 'lost'
        ? 'You have no lost item listings.'
        : 'You have no found item listings.';

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 60,
        horizontal: 15,
      ),

      child: Center(
        child: Column(
          children: [

            const Icon(
              Icons.inventory_2_outlined,
              size: 75,
              color: Colors.grey,
            ),

            const SizedBox(height: 20),

            Text(
              'No Listings',

              style: GoogleFonts.tinos(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              message,
              textAlign: TextAlign.center,

              style: const TextStyle(
                color: Colors.grey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ERROR STATE
  Widget buildErrorState() {

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [

            const Icon(
              Icons.error_outline,
              size: 60,
              color: Colors.red,
            ),

            const SizedBox(height: 15),

            const Text(
              'Unable to load your listings.',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: retryLoading,

              icon: const Icon(Icons.refresh),

              label: const Text('Try Again'),

              style: ElevatedButton.styleFrom(
                backgroundColor: secondaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,

        title: Text(
          'My Listings',

          style: GoogleFonts.tinos(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(

        child: StreamBuilder<List<ListingModel>>(
          stream: listingsStream,

          builder: (context, snapshot) {

            // LOADING STATE
            if (snapshot.connectionState ==
                ConnectionState.waiting &&
                !snapshot.hasData) {

              return const Center(
                child: CircularProgressIndicator(
                  color: secondaryColor,
                ),
              );
            }

            // ERROR STATE
            if (snapshot.hasError) {

              debugPrint(
                'MY LISTINGS ERROR: ${snapshot.error}',
              );

              return buildErrorState();
            }

            // ALL PERSONAL LISTINGS
            final listings = snapshot.data ?? [];

            // FILTER PERSONAL LISTINGS
            final filteredListings =
            listingService.filter(listings, selectedFilter);

            return CustomScrollView(

              slivers: [

                // STATISTICS AND FILTERS
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      children: [

                        buildStatistics(listings),

                        const SizedBox(height: 20),

                        buildFilters(listings),
                      ],
                    ),
                  ),
                ),

                // EMPTY STATE
                if (filteredListings.isEmpty)

                  SliverToBoxAdapter(
                    child: buildEmptyState(
                      listings.isNotEmpty,
                    ),
                  )

                // PERSONAL LISTINGS
                else

                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      20, 0, 20, 20,
                    ),

                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(

                            (context, index) {

                          final listing =
                          filteredListings[index];

                          return Padding(
                            key: ValueKey(listing.id),

                            padding: const EdgeInsets.only(
                              bottom: 12,
                            ),

                            child: buildListingCard(
                              listing,
                            ),
                          );
                        },

                        childCount:
                        filteredListings.length,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}


