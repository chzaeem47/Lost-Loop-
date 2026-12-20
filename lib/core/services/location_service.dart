
import 'package:geolocator/geolocator.dart';

class LocationService {

  // Retrieve the user's current GPS position.
  Future<Position> getCurrentLocation() async {

    final bool serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Location services are disabled. Please enable GPS.',
      );
    }

    LocationPermission permission =
    await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception(
        'Location permission was denied.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
            'Please enable it from app settings.',
      );
    }

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception(
        'Unable to obtain location permission.',
      );
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  // Open device location settings.
  Future<bool> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }

  // Open application permission settings.
  Future<bool> openAppSettings() {
    return Geolocator.openAppSettings();
  }

  // Calculate distance between two positions in meters.
  double calculateDistance({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }

  // Location is about the incident and may be provided from anywhere.
  static bool validCoordinates({
    required double? latitude,
    required double? longitude,
  }) {
    return latitude != null && longitude != null &&
        latitude.isFinite && longitude.isFinite &&
        latitude >= -90 && latitude <= 90 &&
        longitude >= -180 && longitude <= 180;
  }

  static bool validOptionalCoordinates({
    required double? latitude,
    required double? longitude,
  }) {
    return (latitude == null && longitude == null) ||
        validCoordinates(latitude: latitude, longitude: longitude);
  }
}
