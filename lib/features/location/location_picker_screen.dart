
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:semes_project/core/services/location_service.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState
    extends State<LocationPickerScreen> {

  static const Color primaryBlue = Color(0xFF143DF4);
  static const Color darkBlue = Color(0xFF07076C);

  final LocationService _locationService = LocationService();

  GoogleMapController? _mapController;

  LatLng? _selectedLocation;
  double? _selectedDistance;

  bool _isGettingLocation = false;

  // COMSATS campus center.
  static const LatLng _campusCenter = LatLng(
    LocationService.campusLatitude,
    LocationService.campusLongitude,
  );

  static const CameraPosition _initialCameraPosition =
  CameraPosition(
    target: _campusCenter,
    zoom: 14,
  );

  // Display the allowed campus radius.
  Set<Circle> get _campusCircles => {
    Circle(
      circleId: const CircleId('campus_radius'),
      center: _campusCenter,
      radius: LocationService.campusRadius,
      fillColor: primaryBlue.withValues(alpha: 0.12),
      strokeColor: primaryBlue,
      strokeWidth: 2,
    ),
  };

  // Display campus and selected location markers.
  Set<Marker> get _markers => {
    const Marker(
      markerId: MarkerId('campus_center'),
      position: _campusCenter,
      infoWindow: InfoWindow(
        title: 'COMSATS Sahiwal',
        snippet: 'Campus reference point',
      ),
    ),

    if (_selectedLocation != null)
      Marker(
        markerId: const MarkerId('selected_location'),
        position: _selectedLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueBlue,
        ),
        infoWindow: const InfoWindow(
          title: 'Selected Location',
        ),
      ),
  };

  // Display feedback to the user.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // Validate and select a map position.
  bool _selectLocation(LatLng position) {

    final bool isValid =
    _locationService.isWithinCampusRange(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    if (!isValid) {
      _showMessage(
        'Please select a location within 1 km of COMSATS.',
      );
      return false;
    }

    final double distance =
    _locationService.distanceFromCampus(
      latitude: position.latitude,
      longitude: position.longitude,
    );

    setState(() {
      _selectedLocation = position;
      _selectedDistance = distance;
    });

    debugPrint('Selected latitude: ${position.latitude}');
    debugPrint('Selected longitude: ${position.longitude}');
    debugPrint('Distance from campus: $distance meters');

    return true;
  }

  // Retrieve and select the user's current GPS location.
  Future<void> _useCurrentLocation() async {

    if (_isGettingLocation) return;

    setState(() {
      _isGettingLocation = true;
    });

    try {
      final position =
      await _locationService.getCurrentLocation();

      if (!mounted) return;

      final LatLng currentLocation = LatLng(
        position.latitude,
        position.longitude,
      );

      final bool isValid =
      _locationService.isWithinCampusRange(
        latitude: currentLocation.latitude,
        longitude: currentLocation.longitude,
      );

      if (!isValid) {
        _showMessage(
          'Your current location is outside the allowed area. '
              'Please select a location manually.',
        );
        return;
      }

      // Avoid automatically selecting a GPS position
      // when its reported accuracy crosses the boundary.
      final distance = _locationService.distanceFromCampus(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      if (!position.accuracy.isFinite ||
          position.accuracy < 0 ||
          distance + position.accuracy >
              LocationService.campusRadius) {
        _showMessage(
          'GPS accuracy is insufficient near the boundary. '
              'Please select a location manually.',
        );
        return;
      }

      if (_selectLocation(currentLocation)) {
        await _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(
            currentLocation,
            17,
          ),
        );
      }

    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );

    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  // Move the camera back to COMSATS.
  Future<void> _resetCamera() async {
    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        _initialCameraPosition,
      ),
    );
  }

  // Return the selected coordinates to the previous screen.
  void _confirmLocation() {

    final location = _selectedLocation;

    if (location == null || _isGettingLocation) return;

    // Revalidate before returning the coordinates.
    if (!_locationService.isWithinCampusRange(
      latitude: location.latitude,
      longitude: location.longitude,
    )) {
      _showMessage('Invalid location selected.');
      return;
    }

    Navigator.pop(context, location);
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(
        title: const Text(
          'Select Location',
          style: TextStyle(
            color: darkBlue,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: darkBlue,
        elevation: 0,
      ),

      body: Column(
        children: [

          // Campus information.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: primaryBlue.withValues(alpha: 0.06),

            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Text(
                  'COMSATS Sahiwal',
                  style: TextStyle(
                    fontSize: 17,
                    color: darkBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                SizedBox(height: 5),

                Text(
                  'Select a location within the blue 1 km radius.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),

          // Interactive map.
          Expanded(
            child: Stack(
              children: [

                GoogleMap(
                  initialCameraPosition:
                  _initialCameraPosition,

                  mapType: MapType.normal,

                  circles: _campusCircles,
                  markers: _markers,

                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,

                  zoomControlsEnabled: false,
                  compassEnabled: true,
                  mapToolbarEnabled: false,

                  minMaxZoomPreference:
                  const MinMaxZoomPreference(12, 20),

                  onMapCreated: (controller) {
                    _mapController = controller;
                  },

                  onTap: (position) {
                    if (!_isGettingLocation) {
                      _selectLocation(position);
                    }
                  },
                ),

                // Custom map controls.
                Positioned(
                  right: 14,
                  bottom: 24,

                  child: Column(
                    children: [

                      FloatingActionButton.small(
                        heroTag: 'campus_center_button',
                        backgroundColor: Colors.white,
                        foregroundColor: primaryBlue,
                        tooltip: 'Return to campus',
                        onPressed: _isGettingLocation
                            ? null
                            : _resetCamera,
                        child: const Icon(
                          Icons.school_outlined,
                        ),
                      ),

                      const SizedBox(height: 10),

                      FloatingActionButton(
                        heroTag: 'current_location_button',
                        backgroundColor: Colors.white,
                        foregroundColor: primaryBlue,
                        tooltip: 'Use current location',

                        onPressed: _isGettingLocation
                            ? null
                            : _useCurrentLocation,

                        child: _isGettingLocation
                            ? const SizedBox(
                          width: 23,
                          height: 23,
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: primaryBlue,
                          ),
                        )
                            : const Icon(Icons.my_location),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Selection information and confirmation.
          SafeArea(
            top: false,

            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),

              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: 12,
                  ),
                ],
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Row(
                    children: [

                      Icon(
                        _selectedLocation == null
                            ? Icons.location_on_outlined
                            : Icons.check_circle_outline,

                        color: _selectedLocation == null
                            ? Colors.grey
                            : Colors.green,
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          _selectedLocation == null
                              ? 'No location selected'
                              : 'Valid location selected',

                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,

                            color: _selectedLocation == null
                                ? Colors.grey
                                : Colors.green,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    _selectedDistance == null
                        ? 'Tap inside the blue circle.'
                        : 'Distance from campus: '
                        '${_selectedDistance!.toStringAsFixed(0)} m',

                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                    ),
                  ),

                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    height: 52,

                    child: ElevatedButton(
                      onPressed:
                      _selectedLocation == null ||
                          _isGettingLocation
                          ? null
                          : _confirmLocation,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                        Colors.grey.shade300,

                        shape: RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                      ),

                      child: const Text(
                        'Confirm Location',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
