import 'package:semes_project/shared/loop_touch.dart';
import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:semes_project/shared/widgets/custom_loader.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geocoding/geocoding.dart' as geo;

/// Shared value owned by the Home screen, not by the weather card.
@immutable
class SelectedLocation {
  final String name;
  final double latitude;
  final double longitude;
  final String details;

  const SelectedLocation({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.details = '',
  });
}

class SelectLocation extends StatefulWidget {
  final SelectedLocation? location;
  final ValueChanged<SelectedLocation> onChanged;
  final bool autoLocate;
  final double height;

  const SelectLocation({
    super.key,
    required this.location,
    required this.onChanged,
    this.autoLocate = false,
    this.height = 38,
  });

  @override
  State<SelectLocation> createState() => _SelectLocationState();
}

class _SelectLocationState extends State<SelectLocation> {
  final geo.Geocoding _geocoding = geo.Geocoding();
  bool _locating = false;
  bool _pickerOpen = false;
  bool _onlineLookupAllowed = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoLocate && widget.location == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.location == null) _useGps();
      });
    }
  }

  Future<void> _useGps({bool notifySuccess = false}) async {
    if (_locating || !mounted) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled().timeout(const Duration(seconds: 5))) {
        throw const _LocationFailure('Turn on location services, or search for a city.');
      }
      var permission = await Geolocator.checkPermission().timeout(const Duration(seconds: 5));
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission().timeout(const Duration(seconds: 30));
      }
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
        throw const _LocationFailure('Allow location in app settings, or search manually.');
      }
      Position position;
      bool freshPosition = true;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        ).timeout(const Duration(seconds: 17));
      } catch (error) {
        debugPrint('LostLoop GPS fix failed: $error');
        final cached = await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 4));
        if (cached == null ||
            DateTime.now().difference(cached.timestamp).abs() > const Duration(minutes: 10)) {
          throw const _LocationFailure('GPS unavailable. Try outdoors or search for a city.');
        }
        position = cached;
        freshPosition = false;
      }
      if (!mounted) return;
      // Publish coordinates immediately so weather can load independently.
      widget.onChanged(
        SelectedLocation(
          name: 'Current location',
          latitude: position.latitude,
          longitude: position.longitude,
        ),
      );
      final name = await _resolveCity(position, freshPosition: freshPosition);
      if (!mounted) return;
      if (name != null) {
        widget.onChanged(
          SelectedLocation(name: name, latitude: position.latitude, longitude: position.longitude),
        );
        if (notifySuccess && mounted) {
          AppFeedback.success(
            context,
            freshPosition ? 'Location updated.' : 'Recent GPS location selected.',
          );
        }
      } else {
        AppFeedback.warning(
          context,
          'GPS coordinates are available, but the city name could not be found. You can select a city manually.',
        );
      }
    } catch (error, stack) {
      debugPrint('LostLoop location error: $error\n$stack');
      if (!mounted) return;
      AppFeedback.show(
        context,
        error is _LocationFailure
            ? error.message
            : 'Location unavailable. Try again or search for a city.',
        tone: error is _LocationFailure ? FeedbackTone.warning : FeedbackTone.error,
        actionLabel: 'Settings',
        onAction: _openSettings,
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openSettings() async {
    if (!mounted) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted) return;
      final opened = enabled
          ? await Geolocator.openAppSettings()
          : await Geolocator.openLocationSettings();
      if (!opened && mounted) {
        AppFeedback.error(context, 'Unable to open Settings. Open them manually.');
      }
    } catch (_) {
      if (mounted) AppFeedback.error(context, 'Unable to open Settings. Open them manually.');
    }
  }

  String? _nonEmptyName(Iterable<Object?> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  Future<String?> _resolveCity(Position position, {required bool freshPosition}) async {
    try {
      final places = await _geocoding
          .placemarkFromCoordinates(position.latitude, position.longitude)
          .timeout(const Duration(seconds: 10));

      // Prefer a city from any returned placemark, not only the first one.
      final city = _nonEmptyName(places.map((place) => place.locality));
      if (city != null) return city;

      final locality = _nonEmptyName(places.map((place) => place.subLocality));
      if (locality != null) return locality;

      debugPrint('LostLoop reverse geocoding: no city or locality returned.');
    } catch (error) {
      debugPrint('LostLoop reverse geocoding failed: $error');
    }

    // The free client-side service accepts fresh device coordinates only.
    // Never send manually selected cities or stored positions to this endpoint.
    if (!mounted || !freshPosition) return null;
    if (!_onlineLookupAllowed) {
      final allowed = await AppFeedback.confirm(
        context,
        title: 'Find your city name',
        message:
            'Your device could not identify the city. Allow LostLoop to send '
            'your current GPS coordinates to BigDataCloud for a city-name lookup?',
        confirmLabel: 'Allow',
        cancelLabel: 'Not now',
        tone: FeedbackTone.info,
      );
      if (!mounted || !allowed) return null;
      _onlineLookupAllowed = true;
    }
    // A consent dialog can be left open for a while. Obtain a fresh fix again
    // before sending coordinates if the original fix is no longer recent.
    Position lookupPosition = position;
    try {
      if (DateTime.now().difference(position.timestamp).abs() > const Duration(minutes: 1)) {
        lookupPosition = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        ).timeout(const Duration(seconds: 14));
      }
      if (!mounted) return null;
      final uri = Uri.https('api.bigdatacloud.net', '/data/reverse-geocode-client', {
        'latitude': lookupPosition.latitude.toString(),
        'longitude': lookupPosition.longitude.toString(),
        'localityLanguage': 'en',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw StateError('City lookup HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final name = _nonEmptyName([data['city'], data['locality']]);
      // Keep the name tied to the coordinates used for the weather.
      if (Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            lookupPosition.latitude,
            lookupPosition.longitude,
          ) >
          1000) {
        return null;
      }
      return name;
    } catch (error) {
      debugPrint('LostLoop online city lookup failed: $error');
      return null;
    }
  }

  Future<void> _openPicker() async {
    if (_locating || _pickerOpen) return;
    _pickerOpen = true;
    try {
      final choice = await showModalBottomSheet<_LocationChoice>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: const Color(0xFFF5FAFF),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (_) => const _LocationPicker(),
      );
      if (!mounted || choice == null) return;
      if (choice.useGps) {
        await _useGps(notifySuccess: true);
      } else if (choice.location != null) {
        widget.onChanged(choice.location!);
        if (mounted) AppFeedback.success(context, 'Location updated.');
      }
    } finally {
      _pickerOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.location?.name ?? 'Current location';
    return Semantics(
      button: true,
      label: _locating ? 'Detecting location' : 'Change location: $name',
      child: Tooltip(
        message: name,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.height / 2),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF8FAFF), Color(0xFFE6EEFE)],
            ),
            border: Border.all(color: const Color(0xEFFFFFFF), width: 1.1),
            boxShadow: const [
              BoxShadow(color: Color(0x5082A9E8), blurRadius: 7, offset: Offset(0, 3)),
              BoxShadow(color: Color(0xB0FFFFFF), blurRadius: 5, offset: Offset(-2, -2)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(widget.height / 2),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              enableFeedback: false,
              onTap: LoopTouch.bind(Cue.nav, _locating ? null : _openPicker),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    if (_locating)
                      const SizedBox(width: 17, height: 17, child: CustomLoader(size: 100))
                    else
                      const Icon(Icons.location_on_outlined, color: Color(0xFF143DF4), size: 21),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _locating && widget.location == null ? 'Locating' : name,
                          maxLines: 1,
                          softWrap: false,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF10143D),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Color(0xFF10143D),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationFailure implements Exception {
  final String message;
  const _LocationFailure(this.message);
}

class _LocationChoice {
  final bool useGps;
  final SelectedLocation? location;
  const _LocationChoice.gps() : useGps = true, location = null;
  const _LocationChoice.city(this.location) : useGps = false;
}

class _LocationPicker extends StatefulWidget {
  const _LocationPicker();
  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  final _controller = TextEditingController();
  final _client = http.Client();
  Timer? _debounce;
  int _request = 0;
  bool _loading = false;
  String? _error;
  List<SelectedLocation> _results = [];

  void _queryChanged(String value) {
    _debounce?.cancel();
    final request = ++_request;
    final query = value.trim();
    setState(() {
      _error = null;
      _results = [];
      _loading = query.length >= 2;
    });
    if (query.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(query, request));
  }

  Future<void> _search(String query, int request) async {
    try {
      final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query,
        'count': '10',
        'language': 'en',
        'format': 'json',
      });
      final response = await _client.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw StateError('Search failed');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final rows = (json['results'] as List?) ?? [];
      final results = rows.map((row) {
        final item = row as Map<String, dynamic>;
        return SelectedLocation(
          name: item['name'] as String,
          latitude: (item['latitude'] as num).toDouble(),
          longitude: (item['longitude'] as num).toDouble(),
          details: [
            item['admin1'],
            item['country'],
          ].whereType<String>().where((v) => v.isNotEmpty).join(', '),
        );
      }).toList();
      if (!mounted || request != _request) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Search unavailable. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _client.close();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: FractionallySizedBox(
        heightFactor: .78,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFBCCBE2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  'Select location',
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF10143D),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  onChanged: _queryChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Search city',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFD4E4FC)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.my_location_rounded, color: Color(0xFF143DF4)),
                  title: const Text('Use current location'),
                  subtitle: const Text('Detect using your device GPS'),
                  enableFeedback: false,
                  onTap: LoopTouch.bind(
                    Cue.select,
                    () => Navigator.pop(context, const _LocationChoice.gps()),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: _loading
                      ? const Center(child: CustomLoader(size: 100))
                      : _error != null
                      ? Center(child: Text(_error!, textAlign: TextAlign.center))
                      : _results.isEmpty
                      ? Center(
                          child: Text(
                            _controller.text.trim().length < 2
                                ? 'Enter a city name to search.'
                                : 'No matching locations.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: _results.length,
                          itemBuilder: (context, index) {
                            final place = _results[index];
                            return ListTile(
                              leading: const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFF143DF4),
                              ),
                              title: Text(place.name),
                              subtitle: place.details.isEmpty ? null : Text(place.details),
                              enableFeedback: false,
                              onTap: LoopTouch.bind(
                                Cue.select,
                                () => Navigator.pop(context, _LocationChoice.city(place)),
                              ),
                            );
                          },
                        ),
                ),
                Center(
                  child: TextButton(
                    style: const ButtonStyle(enableFeedback: false),
                    onPressed: LoopTouch.bind(Cue.tap, () async {
                      await launchUrl(
                        Uri.parse('https://www.geonames.org/'),
                        mode: LaunchMode.externalApplication,
                      );
                    }),
                    child: const Text(
                      'Location search data: GeoNames',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
