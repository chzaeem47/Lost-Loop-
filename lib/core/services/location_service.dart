
import 'package:geolocator/geolocator.dart';

class LocationService {
  // Retrieve the user's current GPS position.
  Future<Position> getCurrentLocation() async {

    // 1. Check whether location services are enabled.
    final bool serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Location services are disabled. Please enable GPS.',
      );
    }

    // 2. Check the existing location permission.
    LocationPermission permission =
    await Geolocator.checkPermission();

    // 3. Request permission if it has not been granted.
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    // 4. Handle denied permission.
    if (permission == LocationPermission.denied) {
      throw Exception(
        'Location permission was denied.',
      );
    }

    // 5. Handle permanently denied permission.
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
            'Please enable it from app settings.',
      );
    }

    // 6. Ensure a usable permission was granted.
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception(
        'Unable to obtain location permission.',
      );
    }

    // 7. Retrieve the current position.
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
}
