
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState
    extends State<LocationPickerScreen> {

  GoogleMapController? _mapController;

  // Temporary Sahiwal coordinates for map testing.
  // We will use verified COMSATS coordinates in Step 3.
  static const LatLng _initialLocation = LatLng(
    30.6682,
    73.1114,
  );

  static const CameraPosition _initialCameraPosition =
  CameraPosition(
    target: _initialLocation,
    zoom: 15,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Location'),
        centerTitle: true,
      ),

      body: GoogleMap(
        initialCameraPosition: _initialCameraPosition,

        mapType: MapType.normal,

        myLocationEnabled: false,
        myLocationButtonEnabled: false,

        zoomControlsEnabled: true,
        compassEnabled: true,

        onMapCreated: (GoogleMapController controller) {
          _mapController = controller;
          debugPrint('Google Map created successfully');
        },

        onTap: (LatLng position) {
          debugPrint('Map location selected');
        },
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
