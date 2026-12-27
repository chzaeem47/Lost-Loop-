import 'package:semes_project/shared/loop_touch.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:semes_project/shared/widgets/set_location.dart';
import 'package:url_launcher/url_launcher.dart';

import 'custom_loader.dart';

class WeatherCard extends StatefulWidget {
  final SelectedLocation? location;
  final double height;
  final Duration refreshInterval;

  const WeatherCard({
    super.key,
    required this.location,
    this.height = 64,
    this.refreshInterval = const Duration(minutes: 15),
  });

  @override
  State<WeatherCard> createState() => WeatherCardState();
}

class WeatherCardState extends State<WeatherCard> with WidgetsBindingObserver {
  final _client = http.Client();
  Timer? _timer;
  int _request = 0;
  bool _loading = false;
  bool _failed = false;
  _WeatherData? _weather;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    _fetch();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.refreshInterval, (_) => _fetch());
  }

  @override
  void didUpdateWidget(covariant WeatherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshInterval != widget.refreshInterval) _startTimer();
    if (oldWidget.location?.latitude != widget.location?.latitude ||
        oldWidget.location?.longitude != widget.location?.longitude) {
      _request++;
      _weather = null;
      _failed = false;
      _loading = false;
      _fetch();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      _fetch();
    } else {
      _timer?.cancel();
    }
  }

  /// Called by Home when the user pulls down to refresh.
  /// Keep the current reading while a fresh request is in progress.
  Future<void> refreshWeather() async {
    if (!mounted || widget.location == null) return;
    final success = await _fetch(force: true);
    if (mounted && !success) {
      throw StateError('Weather refresh failed');
    }
  }

  Future<bool> _fetch({bool force = false}) async {
    final location = widget.location;
    if (!mounted || location == null || (_loading && !force)) return true;
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      // Current weather is fetched for the selected location, not a fixed city.
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': location.latitude.toString(),
        'longitude': location.longitude.toString(),
        'current': 'temperature_2m,apparent_temperature,weather_code,is_day',
        'temperature_unit': 'celsius',
        'timezone': 'auto',
      });
      final response = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw StateError('Weather request failed');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>;
      final weather = _WeatherData(
        temperature: (current['temperature_2m'] as num).round(),
        feelsLike: (current['apparent_temperature'] as num).round(),
        code: (current['weather_code'] as num).toInt(),
        isDay: current['is_day'] == 1,
      );
      if (!mounted || request != _request) return true;
      setState(() {
        _weather = weather;
        _loading = false;
        _failed = false;
      });
      return true;
    } catch (error) {
      if (!mounted || request != _request) return true;
      // If a refresh fails, retain the previous reading and mark it stale.
      setState(() {
        _loading = false;
        _failed = true;
      });
      debugPrint('LostLoop weather refresh failed: $error');
      return false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = _weather;
    final label = widget.location == null
        ? 'Select location'
        : weather == null
        ? (_failed ? 'Weather unavailable. Tap to retry.' : 'Loading weather')
        : '${weather.temperature} degrees Celsius, ${weather.description}, '
              'feels like ${weather.feelsLike} degrees${_failed ? ', last available reading' : ''}';

    return Semantics(
      label: label,
      button: widget.location != null,
      child: Tooltip(
        message: '$label${widget.location != null ? '\nTap to refresh' : ''}',
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x604A9EFF),
                blurRadius: 8,
                spreadRadius: 0,
                offset: Offset(0, 4),
              ),
              BoxShadow(color: Color(0x80FFFFFF), blurRadius: 5, offset: Offset(0, -2)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const CustomPaint(painter: _WeatherBackgroundPainter()),
                // Uniform scaling: reference design is 230 x 70.
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    enableFeedback: false,
                    onTap: LoopTouch.bind(Cue.select, widget.location == null ? null : _fetch),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 230,
                        height: 70,
                        child: weather == null ? _buildPlaceholder() : _buildReading(weather),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xB8B4E8FF), width: 1),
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

  Widget _buildPlaceholder() {
    final title = widget.location == null
        ? 'Select location'
        : _failed
        ? 'Weather unavailable'
        : 'Loading weather';
    final subtitle = widget.location == null
        ? 'To see local weather'
        : _failed
        ? 'Tap to retry'
        : 'Getting current conditions';
    return Padding(
      padding: const EdgeInsets.only(left: 15, right: 40),
      child: Row(
        children: [
          if (_loading)
            const SizedBox(width: 22, height: 22, child: CustomLoader(size: 100))
          else
            const Icon(Icons.cloud_outlined, color: Colors.white, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  style: GoogleFonts.ibmPlexSans(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  style: GoogleFonts.ibmPlexSans(color: const Color(0xFFE2F2FF), fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReading(_WeatherData weather) {
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 5, 62, 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 74),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${weather.temperature}°',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 35,
                        height: 1,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        shadows: const [
                          Shadow(color: Color(0x40102F90), blurRadius: 3, offset: Offset(0, 1)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 27,
                        height: 23,
                        child: CustomPaint(painter: _WeatherIconPainter(weather)),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          weather.description,
                          maxLines: 1,
                          softWrap: false,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 14,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Feels Like ${weather.feelsLike}°',
                          maxLines: 1,
                          softWrap: false,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 12,
                            height: 1.1,
                            color: const Color(0xFFE2F2FF),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_failed)
          const Positioned(
            left: 14,
            bottom: 2,
            child: Text('Last reading', style: TextStyle(color: Colors.white, fontSize: 8)),
          ),
        if (_loading)
          const Positioned(
            left: 14,
            bottom: 3,
            child: SizedBox(width: 8, height: 8, child: CustomLoader(size: 100)),
          ),
      ],
    );
  }
}

/// Place directly below the location/weather row to credit the data source.
class WeatherAttribution extends StatelessWidget {
  const WeatherAttribution({super.key});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(0, 24),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ).copyWith(enableFeedback: false),
      onPressed: LoopTouch.bind(Cue.tap, () async {
        await launchUrl(Uri.parse('https://open-meteo.com/'), mode: LaunchMode.externalApplication);
      }),
      child: const Text(
        'Weather data by Open-Meteo',
        style: TextStyle(fontSize: 10, color: Color(0xFF475A7B)),
      ),
    ),
  );
}

class _WeatherData {
  final int temperature, feelsLike, code;
  final bool isDay;
  const _WeatherData({
    required this.temperature,
    required this.feelsLike,
    required this.code,
    required this.isDay,
  });

  String get description {
    if (code == 0) return isDay ? 'Sunny' : 'Clear Night';
    if (code == 1) return isDay ? 'Mostly Sunny' : 'Mostly Clear';
    if (code == 2) return isDay ? 'Partly Sunny' : 'Partly Cloudy';
    if (code == 3) return 'Cloudy';
    if (code == 45 || code == 48) return 'Foggy';
    if ([51, 53, 55].contains(code)) return 'Drizzle';
    if ([56, 57].contains(code)) return 'Freezing Drizzle';
    if ([61, 63, 65].contains(code)) return 'Rainy';
    if ([66, 67].contains(code)) return 'Freezing Rain';
    if ([71, 73, 75, 77].contains(code)) return 'Snowy';
    if ([80, 81, 82].contains(code)) return 'Rain Showers';
    if ([85, 86].contains(code)) return 'Snow Showers';
    if ([95, 96, 99].contains(code)) return 'Thunderstorm';
    return 'Unknown Weather';
  }
}

// Glossy background and decorative cloud artwork, drawn in Flutter.
class _WeatherBackgroundPainter extends CustomPainter {
  const _WeatherBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5594FF), Color(0xFF075EEB), Color(0xFF0871FA), Color(0xFF38BEFA)],
          stops: [0, .32, .72, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(size.width, size.height);
    final scale = size.height / 70;
    canvas.scale(scale * .70, scale);
    canvas.drawRect(
      const Rect.fromLTWH(-100, -70, 100, 70),
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xA058D7FF), Color(0x0058D7FF)],
        ).createShader(const Rect.fromLTWH(-93, -66, 110, 110)),
    );
    // Soft sculpted cloud cluster, anchored at the right edge.
    for (final puff in const [
      [-65.0, -3.0, 15.0],
      [-55.0, -12.0, 14.0],
      [-42.0, -24.0, 12.0],
      [-29.0, -31.0, 13.0],
      [-16.0, -44.0, 14.0],
      [-2.0, -48.0, 16.0],
      [-6.0, -16.0, 24.0],
      [-31.0, -9.0, 19.0],
    ]) {
      final center = Offset(puff[0], puff[1]);
      final radius = puff[2];
      final bounds = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.45, -.65),
            radius: 1.15,
            colors: [Color(0xFFFDFEFF), Color(0xFFD8EFFF), Color(0xFF8CC5FC), Color(0xFF509DF0)],
            stops: [0, .33, .72, 1],
          ).createShader(bounds),
      );
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x55FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x4679ECFF)],
          stops: [0, .13, .82, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _WeatherBackgroundPainter oldDelegate) => false;
}

class _WeatherIconPainter extends CustomPainter {
  final _WeatherData data;
  const _WeatherIconPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 28);
    final code = data.code;
    final white = Paint()..color = Colors.white;
    final yellow = Paint()..color = const Color(0xFFFFDC65);
    final stroke = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final partly = code <= 2;
    if (partly) {
      final center = code == 0 ? const Offset(16, 14) : const Offset(22, 9);
      if (data.isDay) {
        canvas.drawCircle(center, 5.6, yellow);
        final ray = Paint()
          ..color = yellow.color
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 8; i++) {
          final angle = math.pi * i / 4;
          final v = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(center + v * 7.8, center + v * 9.5, ray);
        }
      } else {
        final moon = Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: center, radius: 7)),
          Path()..addOval(Rect.fromCircle(center: center + const Offset(3, -3), radius: 6.4)),
        );
        canvas.drawPath(moon, white);
      }
    }
    if (code != 0) {
      final cloud = Path()
        ..moveTo(6, 20)
        ..cubicTo(0, 20, 1, 10, 8, 11)
        ..cubicTo(8, 3, 20, 3, 21, 12)
        ..cubicTo(29, 10, 30, 20, 24, 20)
        ..close();
      canvas.drawPath(cloud, white);
    }
    if (code == 45 || code == 48) {
      canvas.drawLine(const Offset(5, 23), const Offset(26, 23), stroke);
      canvas.drawLine(const Offset(8, 26), const Offset(23, 26), stroke);
    } else if ([71, 73, 75, 77, 85, 86].contains(code)) {
      for (final x in [9.0, 16.0, 23.0]) {
        canvas.drawCircle(Offset(x, 24), 1.5, white);
      }
    } else if ([95, 96, 99].contains(code)) {
      canvas.drawPath(
        Path()
          ..moveTo(17, 18)
          ..lineTo(12, 24)
          ..lineTo(17, 24)
          ..lineTo(14, 28)
          ..lineTo(23, 21)
          ..lineTo(18, 21)
          ..close(),
        yellow,
      );
    } else if ([51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82].contains(code)) {
      for (final x in [9.0, 16.0, 23.0]) {
        canvas.drawLine(Offset(x, 22), Offset(x - 2, 26), stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WeatherIconPainter oldDelegate) =>
      oldDelegate.data.code != data.code || oldDelegate.data.isDay != data.isDay;
}
