import 'package:flutter/material.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/listings/listing_model.dart';
import 'package:semes_project/features/listings/create_listing/create_listing_screen.dart';
import '../../../shared/widgets/custom_loader.dart';
import 'my_listings_actions.dart';
import 'package:semes_project/features/listings/listing_details/listing_details_screen.dart';

class MyListings extends StatefulWidget {
  final bool embedded;
  const MyListings({super.key, this.embedded = false});

  @override
  State<MyListings> createState() => _MyListingsState();
}

class _MyListingsState extends State<MyListings> {

  static const Color primaryColor = Color(0xFF10143D);
  static const Color secondaryColor = Color(0xFF143DF4);

  static const Color background = Color(0xFFE4EEFD);
  static const Color muted = Color(0xFF52617D);
  static const Color resolvedColor = Color(0xFF15966B);
  static const LinearGradient activeGradient = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF2D99FF), Color(0xFF125AF4), Color(0xFF00B4E8)],
    stops: [0, .52, 1],
  );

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
            child: CustomLoader(size:20)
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

              Expanded(child: Text('Edit Listing')),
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
                Expanded(child: Text('Mark as Resolved', style: TextStyle(color: Colors.green))),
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
                Expanded(child: Text('Reopen Listing', style: TextStyle(color: secondaryColor))),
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

              Expanded(child: Text(
                'Delete Listing',
                style: TextStyle(color: Colors.red),
              )),
            ],
          ),
        ),
      ],
    );
  }


  TextStyle textStyle(double size, {
    Color color = primaryColor,
    FontWeight weight = FontWeight.w600,
    bool italic = false,
  }) => GoogleFonts.ibmPlexSans(
    fontSize: size,
    color: color,
    fontWeight: weight,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    height: 1.24,
  );

  BoxDecoration glass({double radius = 23, bool raised = true}) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2F8FF), background, Color(0xFFD8E7FB)],
          stops: [0, .48, 1],
        ),
        border: Border.all(color: const Color(0xF7FFFFFF), width: 1.5),
        boxShadow: raised ? const [
          BoxShadow(color: Color(0x6382A9E8), blurRadius: 12,
              spreadRadius: -2, offset: Offset(3, 6)),
          BoxShadow(color: Color(0xC0FFFFFF), blurRadius: 6,
              spreadRadius: -1, offset: Offset(-3, -3)),
        ] : null,
      );

  String formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  Future<void> editListing(ListingModel listing) async {
    if (!mounted || busyListingIds.contains(listing.id)) return;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateListing(existingListing: listing),
      ),
    );
  }

  bool _creating = false;

  Future<void> createListing() async {
    if (_creating || !mounted) return;
    setState(() => _creating = true);
    try {
      final published = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const CreateListing()),
      );
      if (!mounted || published != true) return;
      // Make a freshly published listing visible regardless of the old filter.
      setState(() => selectedFilter = 'all');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing published.')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Widget _totalMetric(int total) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.layers_outlined, size: 31, color: Color(0xFF0875DF)),
        const SizedBox(height: 5),
        Text('$total', textAlign: TextAlign.center,
            style: textStyle(32, weight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text('Total Listings', textAlign: TextAlign.center,
            softWrap: true, style: textStyle(14)),
      ],
    );
  }

  Widget _statusMetric({
    required IconData icon,
    required Color iconColor,
    required int count,
    required String label,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.start,
    children: [
      Icon(icon, color: iconColor, size: 23),
      const SizedBox(width: 10),
      Expanded(
        child: Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('$count', style: textStyle(23, weight: FontWeight.w700)),
            Text(label, softWrap: true, style: textStyle(13)),
          ],
        ),
      ),
    ],
  );

  Widget buildStatistics(List<ListingModel> listings) {
    final active = listings.where((item) => item.status == 'active').length;
    final resolved = listings.where((item) => item.status == 'resolved').length;

    final side = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _statusMetric(
          icon: Icons.electric_bolt_rounded,
          iconColor: const Color(0xFF0875DF),
          count: active,
          label: 'Active',
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, thickness: 1, color: Color(0xB6AACBEE)),
        ),
        _statusMetric(
          icon: Icons.check_circle_outline_rounded,
          iconColor: resolvedColor,
          count: resolved,
          label: 'Resolved',
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 17),
      decoration: glass(radius: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 235 ||
              MediaQuery.textScalerOf(context).scale(23) > 31;
          if (narrow) {
            return Column(
              children: [
                _totalMetric(listings.length),
                const Divider(height: 20, color: Color(0xB6AACBEE)),
                side,
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 10,
                  child: Center(child: _totalMetric(listings.length)),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: VerticalDivider(
                    width: 1, thickness: 1, color: Color(0xB6AACBEE),
                  ),
                ),
                Expanded(flex: 10, child: side),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget buildFilterButton(String label, String value, int count) {
    final selected = selectedFilter == value;
    final radius = BorderRadius.circular(25);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          decoration: selected
              ? BoxDecoration(
            borderRadius: radius,
            gradient: activeGradient,
            border: Border.all(color: const Color(0xF0FFFFFF), width: 1.4),
            boxShadow: const [
              BoxShadow(color: Color(0x603B87F7), blurRadius: 10,
                  spreadRadius: -2, offset: Offset(0, 5)),
            ],
          )
              : glass(radius: 25),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: () {
                if (selectedFilter != value) {
                  setState(() => selectedFilter = value);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
                child: Text(
                  '$label ($count)',
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: textStyle(13,
                      color: selected ? Colors.white : primaryColor,
                      weight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildFilters(List<ListingModel> listings) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      buildFilterButton('All', 'all', listings.length),
      const SizedBox(width: 7),
      buildFilterButton('Lost', 'lost',
          listings.where((item) => item.type == 'lost').length),
      const SizedBox(width: 7),
      buildFilterButton('Found', 'found',
          listings.where((item) => item.type == 'found').length),
    ],
  );

  Widget buildImagePlaceholder() => const ColoredBox(
    color: Color(0xFFD6E6FA),
    child: Center(child: Icon(Icons.image_not_supported_outlined,
        color: muted, size: 30)),
  );

  Widget buildListingImage(ListingModel listing) {
    final lost = listing.type == 'lost';
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (listing.imageUrls.isEmpty)
            buildImagePlaceholder()
          else
            Image.network(
              listing.imageUrls.first,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  buildImagePlaceholder(),
            ),
          Positioned(
            top: 0, left: 0, right: 0,
            child: Align(
              alignment: Alignment.topLeft,
              child: Container(
                decoration: BoxDecoration(
                  color: lost ? const Color(0xFFD92F47) : resolvedColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Text(lost ? 'Lost' : 'Found',
                    softWrap: true,
                    style: textStyle(12, color: Colors.white,
                        weight: FontWeight.w700, italic: true)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(13),
      color: color.withValues(alpha: .09),
      border: Border.all(color: color.withValues(alpha: .18)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    child: Text(label, softWrap: true,
        style: textStyle(11, color: color, weight: FontWeight.w700)),
  );

  void openListingDetails(ListingModel listing) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ListingDetails(listing: listing)),
    );
  }

  Widget _metadata(IconData icon, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: secondaryColor),
      const SizedBox(width: 5),
      Expanded(child: Text(value, softWrap: true,
          style: textStyle(12, color: muted, weight: FontWeight.w500))),
    ],
  );

  Widget buildListingCard(ListingModel listing) {
    final resolved = listing.status == 'resolved';
    final busy = busyListingIds.contains(listing.id);
    final radius = BorderRadius.circular(22);

    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(listing.title.trim().isEmpty ? 'Untitled item' : listing.title,
            softWrap: true,
            style: textStyle(17, weight: FontWeight.w700)),
        const SizedBox(height: 5),
        if (listing.description.trim().isNotEmpty)
          Text(listing.description, softWrap: true,
              style: textStyle(13, color: muted, weight: FontWeight.w400)),
        const SizedBox(height: 7),
        _badge(resolved ? 'Resolved' : 'Active',
            resolved ? resolvedColor : secondaryColor),
        const SizedBox(height: 7),
        const Divider(height: 1, color: Color(0xFFBCD0EF)),
        const SizedBox(height: 7),
        _metadata(Icons.location_on_outlined, listing.location),
        const SizedBox(height: 4),
        _metadata(Icons.calendar_month_outlined, listing.createdAt == null
            ? 'Incident: ${formatDate(listing.incidentDate)}'
            : 'Posted: ${formatDate(listing.createdAt!)}'),
      ],
    );

    final infoAndMenu = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: info),
        buildManagementMenu(listing),
      ],
    );

    return Container(
      decoration: glass(radius: 22),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: busy ? null : () => openListingDetails(listing),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 260 ||
                    MediaQuery.textScalerOf(context).scale(18) > 25) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 135, child: buildListingImage(listing)),
                      const SizedBox(height: 9),
                      infoAndMenu,
                    ],
                  );
                }
                return Stack(
                  children: [
                    Positioned(
                      top: 0, bottom: 0, left: 0,
                      width: (constraints.maxWidth * .29).clamp(70.0, 120.0).toDouble(),
                      child: buildListingImage(listing),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        left: (constraints.maxWidth * .29).clamp(70.0, 120.0).toDouble() + 10,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 105),
                        child: infoAndMenu,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _createButton() {
    final radius = BorderRadius.circular(25);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: activeGradient,
        border: Border.all(color: const Color(0xF0FFFFFF), width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x623B87F7), blurRadius: 13,
              spreadRadius: -2, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: _creating ? null : createListing,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.add_rounded, size: 23, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Create listing', softWrap: true,
                      textAlign: TextAlign.center,
                      style: textStyle(15, color: Colors.white,
                          weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildEmptyState(bool hasListings) {
    final title = !hasListings ? 'No listings yet'
        : selectedFilter == 'lost' ? 'No lost listings' : 'No found listings';
    final message = !hasListings ? 'Start by creating a lost or found listing.'
        : selectedFilter == 'lost'
        ? 'You have no lost item listings.'
        : 'You have no found item listings.';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/my_listings_empty.png',
              width: 200,
              height: 180,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.inventory_2_outlined, color: secondaryColor, size: 72),
            ),
            Text(title, textAlign: TextAlign.center, softWrap: true,
                style: textStyle(24, italic: true, weight: FontWeight.w700)),
            const SizedBox(height: 0),
            Text(message, textAlign: TextAlign.center, softWrap: true,
                style: textStyle(14, color: muted, weight: FontWeight.w400)),
            const SizedBox(height: 19),
            _createButton(),
          ],
        ),
      ),
    );
  }

  Widget buildErrorState() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 54, color: Colors.red),
          const SizedBox(height: 12),
          Text('Unable to load your listings.', textAlign: TextAlign.center,
              style: textStyle(16)),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: retryLoading,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      // Reuse the same actual brand app bar as Home, Search and Profile.
      // No My Listings heading and no separate back button.
      appBar: AppbarWidget(screenWidth: MediaQuery.sizeOf(context).width),
      body: SafeArea(
        top: false,
        bottom: !widget.embedded,
        child: StreamBuilder<List<ListingModel>>(
          stream: listingsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('MY LISTINGS ERROR: ${snapshot.error.runtimeType}');
              return buildErrorState();
            }
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CustomLoader(size: 100));
            }

            final listings = snapshot.data ?? [];
            final filtered = listingService.filter(listings, selectedFilter);

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(15, 14, 15, 3),
                    child: Column(
                      children: [
                        buildStatistics(listings),
                        const SizedBox(height: 16),
                        buildFilters(listings),
                      ],
                    ),
                  ),
                ),
                if (filtered.isEmpty)
                  SliverToBoxAdapter(child: buildEmptyState(listings.isNotEmpty))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(15, 15, 15, 22),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (context, index) {
                          final listing = filtered[index];
                          return Padding(
                            key: ValueKey(listing.id),
                            padding: const EdgeInsets.only(bottom: 12),
                            child: buildListingCard(listing),
                          );
                        },
                        childCount: filtered.length,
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
