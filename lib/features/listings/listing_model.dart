import 'package:cloud_firestore/cloud_firestore.dart';

class ListingModel {

  // Listing identity
  final String id;
  final String ownerId;

  // Item information
  final String title;
  final String description;
  final String type;
  final String category;
  final String location;
  final double? latitude;
  final double? longitude;
  bool get hasCoordinates => latitude != null && longitude != null;

  // Image information
  final List<String> imageUrls;
  final List<String> imagePublicIds;

  // Date information
  final DateTime incidentDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Listing status
  final String status;

  // Search information
  final List<String> searchKeywords;

  // Constructor
  ListingModel({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.description,
    required this.type,
    required this.category,
    required this.location,
    this.latitude,
    this.longitude,
    required this.incidentDate,
    this.imageUrls = const [],
    this.imagePublicIds = const [],
    this.createdAt,
    this.updatedAt,
    this.status = 'active',
    this.searchKeywords = const [],
  });

  // Convert Dart object into Firestore data
  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'title': title,
      'description': description,
      'type': type,
      'category': category,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'imageUrls': imageUrls,
      'imagePublicIds': imagePublicIds,
      'incidentDate': Timestamp.fromDate(incidentDate),
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
      'status': status,
      'searchKeywords': searchKeywords,
    };
  }

  // Convert Firestore document into Dart object
  factory ListingModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) {

    final data = document.data();

    if (data == null) {
      throw StateError('Listing document does not exist');
    }

    return ListingModel(
      id: document.id,
      ownerId: data['ownerId'] as String,
      title: data['title'] as String,
      description: data['description'] as String,
      type: data['type'] as String,
      category: data['category'] as String,
      location: data['location'] as String,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),

      imageUrls: List<String>.from(
        data['imageUrls'] ?? [],
      ),

      imagePublicIds: List<String>.from(
        data['imagePublicIds'] ?? [],
      ),

      incidentDate:
      (data['incidentDate'] as Timestamp).toDate(),

      createdAt:
      (data['createdAt'] as Timestamp?)?.toDate(),

      updatedAt:
      (data['updatedAt'] as Timestamp?)?.toDate(),

      status: data['status'] as String,

      searchKeywords: List<String>.from(
        data['searchKeywords'] ?? [],
      ),
    );
  }
}


