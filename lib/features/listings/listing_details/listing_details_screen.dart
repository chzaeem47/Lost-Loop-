import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:semes_project/features/listings/listing_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/features/listings/listing_model.dart';

class ListingDetails extends StatefulWidget {

  final ListingModel listing;

  const ListingDetails({
    super.key,
    required this.listing,
  });

  @override
  State<ListingDetails> createState() =>
      _ListingDetailsState();
}

class _ListingDetailsState extends State<ListingDetails> {

  static const Color primaryColor = Color(0xFF07076C);
  static const Color secondaryColor = Color(0xFF143DF4);

  int currentImageIndex = 0;
  List<String> galleryImages = const [];
  late Stream<ListingModel?> listingStream;

  @override
  void initState() {
    super.initState();
    listingStream = ListingService().watchListingById(widget.listing.id);
  }

  void retryLoading() {
    setState(() {
      listingStream = ListingService().watchListingById(widget.listing.id);
    });
  }

  Widget buildUnavailable(String message, {bool retry = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline, size: 60, color: Colors.grey),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (retry)
              ElevatedButton(onPressed: retryLoading, child: const Text('Try Again')),
            TextButton(onPressed: () => Navigator.maybePop(context), child: const Text('Go Back')),
          ],
        ),
      ),
    );
  }

  // IMAGE PLACEHOLDER
  Widget buildImagePlaceholder() {

    return Container(
      width: double.infinity,
      color: const Color(0xFFF0F2F8),

      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 65,
          color: Colors.grey,
        ),
      ),
    );
  }

  // NETWORK IMAGE
  Widget buildNetworkImage(
      String imageUrl, {
        BoxFit fit = BoxFit.cover,
      }) {

    return Image.network(
      imageUrl,
      width: double.infinity,
      fit: fit,

      loadingBuilder: (context, child, progress) {

        if (progress == null) return child;

        return const Center(
          child: CircularProgressIndicator(
            color: secondaryColor,
          ),
        );
      },

      errorBuilder: (context, error, stackTrace) {
        return buildImagePlaceholder();
      },
    );
  }

  // FULLSCREEN IMAGE VIEWER
  void viewFullImage(String imageUrl) {

    Navigator.push(
      context,

      MaterialPageRoute(
        builder: (context) {

          return Scaffold(
            backgroundColor: Colors.black,

            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),

            body: Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,

                child: buildNetworkImage(
                  imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // IMAGE GALLERY
  Widget buildImageGallery(ListingModel listing) {

    final images = listing.imageUrls;
    // Reset the gallery only when the actual image list changes.
    if (!listEquals(galleryImages, images)) {
      galleryImages = List<String>.of(images);
      currentImageIndex = 0;
    }

    if (images.isEmpty) {

      return SizedBox(
        height: 280,

        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: buildImagePlaceholder(),
        ),
      );
    }

    return Column(
      children: [

        SizedBox(
          height: 280,

          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),

            child: Stack(
              children: [

                PageView.builder(
                  key: ValueKey(galleryImages),

                  itemCount: images.length,

                  onPageChanged: (index) {
                    if (!mounted || !listEquals(galleryImages, images)) return;

                    setState(() {
                      currentImageIndex = index;
                    });
                  },

                  itemBuilder: (context, index) {

                    return GestureDetector(

                      onTap: () {
                        viewFullImage(images[index]);
                      },

                      child: buildNetworkImage(
                        images[index],
                      ),
                    );
                  },
                ),

                // IMAGE COUNTER
                Positioned(
                  bottom: 12,
                  right: 12,

                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),

                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),

                    child: Text(
                      '${currentImageIndex + 1}/${images.length}',

                      style: const TextStyle(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // PAGE INDICATORS
        if (images.length > 1)

          Row(
            mainAxisAlignment: MainAxisAlignment.center,

            children: List.generate(
              images.length,

                  (index) {

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),

                  margin: const EdgeInsets.symmetric(
                    horizontal: 4,
                  ),

                  width: currentImageIndex == index ? 20 : 8,
                  height: 8,

                  decoration: BoxDecoration(
                    color: currentImageIndex == index
                        ? secondaryColor
                        : Colors.grey.shade300,

                    borderRadius: BorderRadius.circular(10),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  // LOST / FOUND STATUS
  Widget buildStatusBadge(ListingModel listing) {

    final bool isLost = listing.type == 'lost';
    final bool isResolved =
        listing.status == 'resolved';

    final Color color = isResolved
        ? Colors.green
        : isLost
        ? Colors.red
        : secondaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [

          Icon(
            isResolved || !isLost
                ? Icons.check_circle_outline
                : Icons.error_outline,

            color: color,
            size: 18,
          ),

          const SizedBox(width: 6),

          Text(
            isResolved
                ? 'Resolved'
                : isLost
                ? 'Missing'
                : 'Found',

            style: GoogleFonts.tinos(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // REUSABLE DETAIL ROW
  Widget buildDetailRow(
      IconData icon,
      String label,
      String value,
      ) {

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color: const Color(0xFFF0F5FF),
              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(
              icon,
              color: secondaryColor,
              size: 23,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Text(
                  label,

                  style: GoogleFonts.tinos(
                    color: Colors.grey,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  value,

                  style: GoogleFonts.tinos(
                    color: primaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // DATE FORMATTING
  String formatDate(DateTime date) {

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  // CONTACT BUTTON
  Widget buildContactButton(ListingModel listing) {

    final currentUserId =
        FirebaseAuth.instance.currentUser?.uid;

    final bool isOwner =
        currentUserId == listing.ownerId;

    final bool isResolved =
        listing.status == 'resolved';

    if (isOwner || isResolved) {

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),

        decoration: BoxDecoration(
          color: const Color(0xFFF0F5FF),
          borderRadius: BorderRadius.circular(14),
        ),

        child: Text(
          isOwner
              ? 'This is your listing'
              : 'This listing has been resolved',

          textAlign: TextAlign.center,

          style: GoogleFonts.tinos(
            color: primaryColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 55,

      child: ElevatedButton.icon(

        onPressed: () {

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Messaging functionality is coming soon.',
              ),
            ),
          );
        },

        icon: const Icon(
          Icons.chat_bubble_outline,
        ),

        label: Text(
          'Contact Reporter',

          style: GoogleFonts.tinos(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),

        style: ElevatedButton.styleFrom(
          backgroundColor: secondaryColor,
          foregroundColor: Colors.white,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,

        title: Text(
          'Listing Details',

          style: GoogleFonts.tinos(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(

        child: StreamBuilder<ListingModel?>(
          stream: listingStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              final error = snapshot.error;
              debugPrint('LISTING DETAILS ERROR: $error');
              if (error is FirebaseException && error.code == 'permission-denied') {
                return buildUnavailable('This listing is no longer accessible.', retry: true);
              }
              return buildUnavailable('Unable to load this listing.', retry: true);
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: secondaryColor));
            }
            final listing = snapshot.data;
            if (listing == null) {
              return buildUnavailable('This listing is no longer available.');
            }
            final bool isLost = listing.type == 'lost';
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  buildImageGallery(listing),

                  const SizedBox(height: 20),

                  buildStatusBadge(listing),

                  const SizedBox(height: 12),

                  // ITEM TITLE
                  Text(
                    listing.title,

                    style: GoogleFonts.tinos(
                      color: primaryColor,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 25),

                  buildDetailRow(
                    Icons.category_outlined,
                    'Category',
                    listing.category,
                  ),

                  buildDetailRow(
                    Icons.location_on_outlined,
                    isLost ? 'Lost Location' : 'Found Location',
                    listing.location,
                  ),

                  buildDetailRow(
                    Icons.calendar_month_outlined,
                    isLost ? 'Date Lost' : 'Date Found',
                    formatDate(listing.incidentDate),
                  ),

                  if (listing.createdAt != null)

                    buildDetailRow(
                      Icons.access_time,
                      'Posted On',
                      formatDate(listing.createdAt!),
                    ),

                  const Divider(),

                  const SizedBox(height: 15),

                  // DESCRIPTION
                  Text(
                    'Description',

                    style: GoogleFonts.tinos(
                      color: primaryColor,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    listing.description,

                    style: GoogleFonts.tinos(
                      color: Colors.black87,
                      fontSize: 17,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 30),

                  buildContactButton(listing),

                  const SizedBox(height: 15),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

