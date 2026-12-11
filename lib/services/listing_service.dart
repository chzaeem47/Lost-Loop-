
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/models/listing_model.dart';

class ListingService {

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

    if (listing.imageUrls.length > 3 ||
        listing.imageUrls.length !=
            listing.imagePublicIds.length) {
      throw Exception('Invalid listing images');
    }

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
}
