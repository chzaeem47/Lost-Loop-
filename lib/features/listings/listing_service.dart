import 'package:semes_project/core/services/location_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/features/listings/listing_model.dart';

class ListingService {
  final LocationService _locationService = LocationService();

  void _validateListingLocation(ListingModel listing) {
    final lat = listing.latitude;
    final lng = listing.longitude;
    if (lat == null || lng == null || !_locationService.isWithinCampusRange(latitude: lat, longitude: lng)) {
      throw Exception('Please capture a valid campus location.');
    }
  }


  List<String> generateSearchKeywords(
      String title,
      String category,
      String description,
      String location,
      ) {

    final combinedText =
    '$title $category $description $location'
        .toLowerCase();

    final words = combinedText
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((word) => word.isNotEmpty)
        .toSet()
        .take(100)
        .toList();

    return words;
  }

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  // Reference to listings collection
  CollectionReference<Map<String, dynamic>>
  get _listings => _firestore.collection('listings');


  // CREATE A NEW LISTING
  Future<String> createListing(ListingModel listing) async {

    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    if (listing.ownerId != user.uid) {
      throw Exception('Invalid listing owner');
    }

    if (listing.title.trim().isEmpty ||
        listing.description.trim().isEmpty ||
        listing.category.trim().isEmpty ||
        listing.location.trim().isEmpty) {
      throw Exception('Please complete all required fields');
    }

    if (listing.type != 'lost' &&
        listing.type != 'found') {
      throw Exception('Invalid listing type');
    }

    if (listing.imageUrls.length > 2 ||
        listing.imageUrls.length !=
            listing.imagePublicIds.length) {
      throw Exception('Invalid listing images');
    }

    _validateListingLocation(listing);

    // Generate a unique document ID.
    final document = _listings.doc();

    // Convert model into Firestore data.
    final data = listing.toMap();

    data['ownerId'] = user.uid;
    data['status'] = 'active';
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();

    // Save listing.
    await document.set(data);

    // Return generated listing ID.
    return document.id;
  }


  // GET ALL ACTIVE LISTINGS IN REAL TIME
  Stream<List<ListingModel>> getAllListings() {

    return _listings
        .where('status', isEqualTo: 'active')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {

      return snapshot.docs.map((document) {

        return ListingModel.fromFirestore(document);

      }).toList();

    });
  }


  // Manual pull-to-refresh: require a server response, not cached data.
  Future<List<ListingModel>> fetchAllListingsFromServer() async {
    final snapshot = await _listings
        .where('status', isEqualTo: 'active')
        .orderBy('createdAt', descending: true)
        .get(const GetOptions(source: Source.server));
    return snapshot.docs.map(ListingModel.fromFirestore).toList();
  }

  // GET A SPECIFIC LISTING
  Future<ListingModel?> getListingById(
      String listingId,
      ) async {

    final document =
    await _listings.doc(listingId).get();

    if (!document.exists) {
      return null;
    }

    return ListingModel.fromFirestore(document);
  }


  // GET CURRENT USER'S LISTINGS
  Stream<List<ListingModel>> getMyListings() {

    final user = _auth.currentUser;

    if (user == null) {
      return Stream.error(
        Exception('User is not logged in'),
      );
    }

    return _listings
        .where('ownerId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {

      return snapshot.docs.map((document) {

        return ListingModel.fromFirestore(document);

      }).toList();

    });
  }


  Future<void> updateListing(ListingModel listing) async {

    // 1. CHECK AUTHENTICATION
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    // 2. VALIDATE LISTING ID
    if (listing.id.trim().isEmpty) {
      throw Exception('Invalid listing ID');
    }

    // 3. CHECK OWNERSHIP
    if (listing.ownerId != user.uid) {
      throw Exception(
        'You can only edit your own listings',
      );
    }

    // 4. PREPARE UPDATED VALUES
    final title = listing.title.trim();
    final description = listing.description.trim();
    final location = listing.location.trim();

    // 5. VALIDATE REQUIRED FIELDS
    if (title.isEmpty ||
        description.isEmpty ||
        location.isEmpty ||
        listing.category.trim().isEmpty) {

      throw Exception(
        'Please complete all required fields',
      );
    }

    // 6. VALIDATE FIELD LENGTHS
    if (title.length > 100 ||
        description.length > 1000 ||
        location.length > 150) {

      throw Exception('Listing field length exceeded');
    }

    // 7. VALIDATE LISTING TYPE
    if (listing.type != 'lost' &&
        listing.type != 'found') {

      throw Exception('Invalid listing type');
    }

    // 8. VALIDATE IMAGES
    if (listing.imageUrls.length > 2 ||
        listing.imageUrls.length !=
            listing.imagePublicIds.length) {

      throw Exception('Invalid listing images');
    }

    // 9. VALIDATE INCIDENT DATE
    if (listing.incidentDate.isAfter(DateTime.now())) {
      throw Exception('Incident date cannot be in the future');
    }

    _validateListingLocation(listing);

    // 10. PREPARE SEARCH KEYWORDS
    final keywords = generateSearchKeywords(
      title,
      listing.category,
      description,
      location,
    );

    // 11. PREPARE EDITABLE DATA ONLY
    final Map<String, dynamic> updatedData = {

      'title': title,

      'description': description,

      'type': listing.type,

      'category': listing.category,

      'location': location,
      'latitude': listing.latitude,
      'longitude': listing.longitude,

      'incidentDate': Timestamp.fromDate(
        listing.incidentDate,
      ),

      'imageUrls': listing.imageUrls,

      'imagePublicIds': listing.imagePublicIds,

      'searchKeywords': keywords,

      'updatedAt': FieldValue.serverTimestamp(),
    };

    // 12. UPDATE FIRESTORE DOCUMENT
    await _listings
        .doc(listing.id)
        .update(updatedData);
  }


  Future<void> deleteListing(String listingId) async {

    // 1. CHECK AUTHENTICATION
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    // 2. VALIDATE LISTING ID
    if (listingId.trim().isEmpty) {
      throw Exception('Invalid listing ID');
    }

    // 3. GET DOCUMENT REFERENCE
    final document = _listings.doc(listingId);

    // 4. CHECK OWNERSHIP AND DELETE
    await _firestore.runTransaction<void>(
          (transaction) async {

        final snapshot = await transaction.get(document);

        if (!snapshot.exists) {
          throw Exception('Listing does not exist');
        }

        final data = snapshot.data();

        if (data == null ||
            data['ownerId'] != user.uid) {

          throw Exception(
            'You can only delete your own listings',
          );
        }

        transaction.delete(document);
      },
    );
  }

  Future<void> markAsResolved(String listingId) async {

    await _updateListingStatus(
      listingId,
      'resolved',
    );

  }

  Future<void> reopenListing(String listingId) async {

    await _updateListingStatus(
      listingId,
      'active',
    );

  }

  Future<void> _updateListingStatus(
      String listingId,
      String newStatus,
      ) async {

    // 1. CHECK AUTHENTICATION
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    // 2. VALIDATE LISTING ID
    if (listingId.trim().isEmpty) {
      throw Exception('Invalid listing ID');
    }

    // 3. VALIDATE NEW STATUS
    if (newStatus != 'active' &&
        newStatus != 'resolved') {

      throw Exception('Invalid listing status');
    }

    // 4. GET DOCUMENT REFERENCE
    final document = _listings.doc(listingId);

    // 5. START FIRESTORE TRANSACTION
    await _firestore.runTransaction<void>(
          (transaction) async {

        final snapshot =
        await transaction.get(document);

        // 6. CHECK DOCUMENT EXISTENCE
        if (!snapshot.exists) {
          throw Exception('Listing does not exist');
        }

        final data = snapshot.data();

        // 7. VERIFY OWNERSHIP
        if (data == null ||
            data['ownerId'] != user.uid) {

          throw Exception(
            'You can only manage your own listings',
          );
        }

        // 8. GET CURRENT STATUS
        final currentStatus = data['status'];

        // 9. PREVENT UNNECESSARY UPDATES
        if (currentStatus == newStatus) {
          return;
        }

        // 10. VALIDATE STATUS TRANSITION
        final bool validTransition =
            (currentStatus == 'active' &&
                newStatus == 'resolved') ||
                (currentStatus == 'resolved' &&
                    newStatus == 'active');

        if (!validTransition) {
          throw Exception(
            'Invalid listing status transition',
          );
        }

        // 11. UPDATE STATUS
        transaction.update(document, {
          'status': newStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  }


  Stream<ListingModel?> watchListingById(
      String listingId,
      ) {

    if (listingId.trim().isEmpty) {
      return Stream.error(
        ArgumentError('Invalid listing ID'),
      );
    }

    return _listings
        .doc(listingId)
        .snapshots()
        .map((document) {

      if (!document.exists) {
        return null;
      }

      return ListingModel.fromFirestore(document);

    });
  }



}
