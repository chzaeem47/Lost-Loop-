import '../../profile/photo_quota.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:semes_project/core/services/location_service.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import '../listing_model.dart';
import '../listing_service.dart';
import '../../../core/services/cloudinary_service.dart';

class CreateListingActions {
  final LocationService _locationService = LocationService();

  Future<Position> captureCurrentLocation() async {
    final position = await _locationService.getCurrentLocation();
    if (!LocationService.validCoordinates(
        latitude: position.latitude, longitude: position.longitude)) {
      throw Exception('Could not obtain valid GPS coordinates.');
    }
    return position;
  }

  // Prefer locality names rather than a house number or street address.
  // If reverse geocoding fails, the user can still type the incident place.
  Future<({Position position, String place})> resolveCurrentLocation() async {
    final position = await captureCurrentLocation();
    final places = await geo.Geocoding().placemarkFromCoordinates(
      position.latitude,
      position.longitude,
    ).timeout(const Duration(seconds: 10));
    for (final entry in places) {
      final names = <String>[];
      final seen = <String>{};
      for (final part in [entry.subLocality, entry.locality]) {
        final name = part?.trim() ?? '';
        if (name.isNotEmpty && seen.add(name.toLowerCase())) names.add(name);
      }
      if (names.isEmpty) {
        final district = entry.subAdministrativeArea?.trim() ?? '';
        if (district.isNotEmpty) names.add(district);
      }
      if (names.isNotEmpty) {
        final name = names.join(', ');
        return (
          position: position,
          place: name.length <= 150 ? name : name.substring(0, 150),
        );
      }
    }
    throw Exception('Location name unavailable. Enter the place manually.');
  }

  Future<void> publish({required String ownerId, required ListingModel? original,
    required String title, required String description, required String location,
    required double? latitude, required double? longitude,
    required String category, required String type, required DateTime incidentDate,
    required List<File> images, required List<String> retainedUrls,
    required List<String> retainedIds, required bool Function() isActive,
    required void Function(String) onMessage, required void Function(int, int) onProgress}) async {
    final service = ListingService();
    if (!LocationService.validOptionalCoordinates(latitude: latitude, longitude: longitude)) {
      throw Exception('Invalid incident coordinates.');
    }
    if (FirebaseAuth.instance.currentUser?.uid != ownerId ||
        (original != null && original.ownerId != ownerId)) {
      throw StateError('Invalid listing owner');
    }
    if (retainedUrls.length != retainedIds.length || retainedUrls.length + images.length > 2) {
      throw ArgumentError('Invalid listing images');
    }
    final uploaded = <Map<String, String>>[];
    if (images.isNotEmpty) {
      if (original == null) {
        if (!isActive()) return;
        onMessage('Checking weekly limit...');
        await checkBeforePhotoUpload(ownerId);
        if (!isActive()) return;
        if (FirebaseAuth.instance.currentUser?.uid != ownerId) {
          throw StateError('Authentication changed during submission');
        }
      }
      onMessage('Uploading images: 0/${images.length}');
      uploaded.addAll(await CloudinaryService().uploadListingImages(images, onProgress: onProgress));
    }
    if (!isActive()) return;
    final listing = ListingModel(id: original?.id ?? '', ownerId: ownerId,
        title: title, description: description, type: type, category: category,
        location: location, latitude: latitude, longitude: longitude, incidentDate: incidentDate,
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


