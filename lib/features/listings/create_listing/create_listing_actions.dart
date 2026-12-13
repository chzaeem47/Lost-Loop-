import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:semes_project/core/services/location_service.dart';
import '../listing_model.dart';
import '../listing_service.dart';
import '../../../core/services/cloudinary_service.dart';

class CreateListingActions {

  final LocationService _locationService = LocationService();

  Future<Position> captureCurrentLocation() async {

    // Retrieve current GPS coordinates.
    final position =
    await _locationService.getCurrentLocation();

    // Validate the campus radius.
    final isValid =
    _locationService.isWithinCampusRange(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    if (!isValid) {
      throw Exception(
        'You are outside the 1 km COMSATS campus radius.',
      );
    }

    // Calculate distance from campus.
    final distance =
    _locationService.distanceFromCampus(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    // Check GPS accuracy near the campus boundary.
    if (!position.accuracy.isFinite ||
        position.accuracy < 0 ||
        distance + position.accuracy >
            LocationService.campusRadius) {

      throw Exception(
        'Location accuracy is insufficient. '
            'Please move to an open area and try again.',
      );
    }

    return position;
  }

  Future<void> publish({required String ownerId, required ListingModel? original,
    required String title, required String description, required String location,
    required String category, required String type, required DateTime incidentDate,
    required List<File> images, required List<String> retainedUrls,
    required List<String> retainedIds, required bool Function() isActive,
    required void Function(String) onMessage, required void Function(int, int) onProgress}) async {
    final service = ListingService();
    if (FirebaseAuth.instance.currentUser?.uid != ownerId ||
        (original != null && original.ownerId != ownerId)) {
      throw StateError('Invalid listing owner');
    }
    if (retainedUrls.length != retainedIds.length || retainedUrls.length + images.length > 2) {
      throw ArgumentError('Invalid listing images');
    }
    final uploaded = <Map<String, String>>[];
    if (images.isNotEmpty) {
      onMessage('Uploading images: 0/${images.length}');
      uploaded.addAll(await CloudinaryService().uploadListingImages(images, onProgress: onProgress));
    }
    if (!isActive()) return;
    final listing = ListingModel(id: original?.id ?? '', ownerId: ownerId,
      title: title, description: description, type: type, category: category,
      location: location, incidentDate: incidentDate,
      imageUrls: [...retainedUrls, ...uploaded.map((image) => image['secure_url']!)],
      imagePublicIds: [...retainedIds, ...uploaded.map((image) => image['public_id']!)],
      status: original?.status ?? 'active', createdAt: original?.createdAt,
      searchKeywords: service.generateSearchKeywords(title, category, description, location));
    onMessage('Saving listing...');
    if (FirebaseAuth.instance.currentUser?.uid != ownerId) {
      throw StateError('Authentication changed during submission');
    }
    if (original != null) {
      await service.updateListing(listing);
    } else {
      await service.createListing(listing);
    }
  }
  Future<File?> cropListingImage(String imagePath) async {

    final CroppedFile? croppedImage =
    await ImageCropper().cropImage(

      sourcePath: imagePath,

      compressQuality: 80,

      maxWidth: 1600,
      maxHeight: 1600,

      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Item Photo',
          toolbarColor: const Color(0xFF07076C),
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: false,
        ),

        IOSUiSettings(
          title: 'Crop Item Photo',
          aspectRatioLockEnabled: false,
        ),
      ],
    );

    if (croppedImage == null) {
      return null;
    }

    return File(croppedImage.path);
  }

  final ImagePicker _picker = ImagePicker();
  Future<List<XFile>> pickGallery() => _picker.pickMultiImage(imageQuality: 85, maxWidth: 1600, maxHeight: 1600);
  Future<XFile?> takePhoto() => _picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 1600, maxHeight: 1600);
}
