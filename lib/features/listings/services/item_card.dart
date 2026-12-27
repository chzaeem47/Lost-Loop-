import 'package:semes_project/shared/loop_touch.dart';
import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';

/// Compact, content-sized LostLoop listing card.
/// The public constructor matches the existing Home and Search call sites.
class ItemCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String location;
  final String date;
  final String imagePath;
  final String? status;
  final bool isLost;
  final bool isSaved;
  final DateTime? postedAt;
  final VoidCallback? onTap;
  final VoidCallback? onSaveTap;
  final VoidCallback? onMessageTap;

  const ItemCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.location,
    required this.date,
    required this.imagePath,
    this.status,
    this.isLost = false,
    this.isSaved = false,
    this.postedAt,
    this.onTap,
    this.onSaveTap,
    this.onMessageTap,
  });

  static const Color blue = Color(0xFF143DF4);
  static const Color navy = Color(0xFF10143D);
  static const Color muted = Color(0xFF52617D);
  static const Color surface = AppbarWidget.background;

  static const double _cardRadius = 22;
  static const double _photoInset = 6;
  static const double _imageFraction = .30;
  static const double _actionWidth = 34;
  static const double _actionHeight = 30;
  static const double _actionGap = 4;
  static const double _descriptionGap = 4;
  static const double _metadataGap = 5;
  static const int _descriptionMaxLines = 3;

  bool get _lost {
    final value = status?.trim().toLowerCase();
    return isLost || value == 'missing' || value == 'lost';
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_cardRadius);
    final description = subtitle.trim();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth ? constraints.maxWidth : 340.0;
        // Use a vertical arrangement only on exceptionally narrow layouts.
        final narrow = width < 210;
        final imageWidth = (width * _imageFraction).clamp(50.0, 138.0).toDouble();
        final content = _buildContent(context, description);

        return SizedBox(
          width: width,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              // Same base as the app background, with shallow jelly lighting.
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEFF6FF), surface, Color(0xFFD7E6FC)],
                stops: [0, .46, 1],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x6082A9E8),
                  blurRadius: 10,
                  spreadRadius: -1,
                  offset: Offset(3, 5),
                ),
                BoxShadow(
                  color: Color(0xC0FFFFFF),
                  blurRadius: 6,
                  spreadRadius: -1,
                  offset: Offset(-3, -3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: CustomPaint(
                foregroundPainter: const _JellyRimPainter(radius: _cardRadius),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    enableFeedback: false,
                    onTap: LoopTouch.bind(Cue.nav, onTap),
                    borderRadius: radius,
                    child: narrow
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(_photoInset),
                                child: AspectRatio(aspectRatio: 2, child: _photo()),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(9, 2, 9, 8),
                                child: content,
                              ),
                            ],
                          )
                        : Stack(
                            children: [
                              // The content, NOT the photo, determines card height.
                              Positioned(
                                left: _photoInset,
                                top: _photoInset,
                                bottom: _photoInset,
                                width: imageWidth,
                                child: _photo(),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(imageWidth + _photoInset + 9, 8, 9, 8),
                                child: content,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, String description) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FittingPreview(
                    text: title.trim().isEmpty ? 'Untitled item' : title.trim(),
                    maxLines: 2,
                    style: GoogleFonts.ibmPlexSans(
                      color: navy,
                      fontSize: 16,
                      height: 1.13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: _descriptionGap),
                    _FittingPreview(
                      text: description,
                      maxLines: _descriptionMaxLines,
                      style: GoogleFonts.ibmPlexSans(color: muted, fontSize: 12, height: 1.24),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _GlossyAction(
                  width: _actionWidth,
                  height: _actionHeight,
                  tooltip: isSaved ? 'Remove saved item' : 'Save item',
                  saved: isSaved,
                  onTap:
                      onSaveTap ??
                      () => AppFeedback.info(context, 'Saved Items is not available yet.'),
                ),
                const SizedBox(height: _actionGap),
                _GlossyAction(
                  width: _actionWidth,
                  height: _actionHeight,
                  tooltip: 'Message',
                  message: true,
                  onTap: onMessageTap,
                ),
              ],
            ),
          ],
        ),
        if (location.trim().isNotEmpty || date.trim().isNotEmpty || postedAt != null) ...[
          const SizedBox(height: _metadataGap),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFBDD1F1))),
          const SizedBox(height: _metadataGap),
          _metadata(),
        ],
      ],
    );
  }

  Widget _photo() => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Stack(
      fit: StackFit.expand,
      children: [
        buildItemImage(),
        Positioned(top: 0, left: 0, child: _CornerRibbon(lost: _lost)),
      ],
    ),
  );

  Widget buildItemImage() {
    final path = imagePath.trim();
    if (path.isEmpty) return _imageFallback();
    final uri = Uri.tryParse(path);
    if (uri?.scheme == 'http' || uri?.scheme == 'https') {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, error, stackTrace) => _imageFallback(),
      );
    }
    return Image.asset(
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, error, stackTrace) => _imageFallback(),
    );
  }

  Widget _imageFallback() => const ColoredBox(
    color: Color(0xFFD2E2FA),
    child: Center(
      child: Icon(Icons.image_not_supported_outlined, size: 27, color: Color(0xFF8093B5)),
    ),
  );

  Widget _metadata() {
    final place = location.trim();
    final incident = date.trim();
    final time = postedAt;
    final style = GoogleFonts.ibmPlexSans(
      fontSize: 10.5,
      fontWeight: FontWeight.w500,
      height: 1.15,
      color: navy,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final items = <_MetadataValue>[
          if (place.isNotEmpty) _MetadataValue(Icons.location_on_outlined, place),
          if (incident.isNotEmpty) _MetadataValue(Icons.calendar_month_outlined, incident),
          if (time != null)
            _MetadataValue(
              Icons.access_time_rounded,
              _relativeTime(time),
              tooltip: 'Posted ${time.toLocal()}',
            ),
        ];
        if (items.isEmpty) return const SizedBox.shrink();
        // Group items into rows using their actual text widths. Separators are
        // inserted only between items that share a row, never at a line break.
        final rows = <List<_MetadataValue>>[];
        var current = <_MetadataValue>[];
        var used = 0.0;
        for (final item in items) {
          final itemWidth = (_textWidth(context, item.text, style) + 16)
              .clamp(0.0, maxWidth)
              .toDouble();
          const separatorWidth = 9.0;
          if (current.isNotEmpty && used + separatorWidth + itemWidth > maxWidth) {
            rows.add(current);
            current = <_MetadataValue>[];
            used = 0;
          }
          if (current.isNotEmpty) used += separatorWidth;
          current.add(item);
          used += itemWidth;
        }
        if (current.isNotEmpty) rows.add(current);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var i = 0; i < rows[r].length; i++) ...[
                    if (i > 0)
                      Container(
                        width: 1,
                        height: 11,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        color: const Color(0xFFACC4E8),
                      ),
                    Flexible(
                      flex: (_textWidth(context, rows[r][i].text, style) + 16)
                          .ceil()
                          .clamp(1, 100000)
                          .toInt(),
                      child: _MetadataItem(value: rows[r][i], style: style),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  static String _relativeTime(DateTime timestamp) {
    final elapsed = DateTime.now().difference(timestamp);
    if (elapsed.inMinutes < 1) return 'Just now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}m ago';
    if (elapsed.inDays < 1) return '${elapsed.inHours}h ago';
    return '${elapsed.inDays}d ago';
  }
}

// The outline is lit at the top/left and shaded at the bottom/right.
// This gives the matching-background card a raised, jelly-like edge.
class _JellyRimPainter extends CustomPainter {
  final double radius;
  const _JellyRimPainter({required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 5 || size.height < 5) return;
    final rect = Offset.zero & size;
    final rim = RRect.fromRectAndRadius(rect.deflate(.85), Radius.circular(radius - .85));
    canvas.drawRRect(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF4FAFF), Color(0xFFB9D0F4), Color(0xFFEEF6FF)],
          stops: [0, .38, .76, 1],
        ).createShader(rect),
    );
    final inner = RRect.fromRectAndRadius(rect.deflate(2.5), Radius.circular(radius - 2.5));
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x80FFFFFF), Color(0x00FFFFFF), Color(0x60FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _JellyRimPainter oldDelegate) => oldDelegate.radius != radius;
}

// Measure using the same text scaling and direction used by Text.
double _textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A preview shows complete words up to its line budget, without an ellipsis.
/// Full text remains available through semantics, tooltip and listing details.
class _FittingPreview extends StatelessWidget {
  final String text;
  final TextStyle style;
  final int maxLines;
  const _FittingPreview({required this.text, required this.style, required this.maxLines});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width <= 0) return const SizedBox.shrink();
        final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: maxLines,
        );
        bool fits(String value) {
          painter.text = TextSpan(text: value, style: style);
          painter.layout(maxWidth: width);
          return !painter.didExceedMaxLines;
        }

        String shown = clean;
        if (!fits(clean)) {
          final words = clean.split(' ');
          var low = 0;
          var high = words.length;
          while (low < high) {
            final mid = (low + high + 1) ~/ 2;
            if (fits(words.take(mid).join(' '))) {
              low = mid;
            } else {
              high = mid - 1;
            }
          }
          shown = words.take(low).join(' ');
          // An unusually long unbroken word must not disappear entirely.
          // Use Unicode grapheme clusters so emoji/combined characters stay intact.
          if (shown.isEmpty && words.isNotEmpty) {
            final chars = words.first.characters.toList();
            low = 0;
            high = chars.length;
            while (low < high) {
              final mid = (low + high + 1) ~/ 2;
              if (fits(chars.take(mid).join())) {
                low = mid;
              } else {
                high = mid - 1;
              }
            }
            shown = chars.take(low).join();
          }
        }
        painter.dispose();
        return Tooltip(
          message: text,
          excludeFromSemantics: true,
          child: Text(
            shown,
            style: style,
            maxLines: maxLines,
            softWrap: true,
            overflow: TextOverflow.clip,
            semanticsLabel: text,
          ),
        );
      },
    );
  }
}

class _MetadataValue {
  final IconData icon;
  final String text;
  final String? tooltip;
  const _MetadataValue(this.icon, this.text, {this.tooltip});
}

class _MetadataItem extends StatelessWidget {
  final _MetadataValue value;
  final TextStyle style;
  const _MetadataItem({required this.value, required this.style});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: value.tooltip ?? value.text,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(value.icon, color: ItemCard.blue, size: 12),
        const SizedBox(width: 4),
        Flexible(child: Text(value.text, style: style, softWrap: true)),
      ],
    ),
  );
}

// Design A: text-only edge-attached ribbon, with a curved lower-left return.
class _CornerRibbon extends StatelessWidget {
  final bool lost;
  const _CornerRibbon({required this.lost});
  @override
  Widget build(BuildContext context) => Semantics(
    label: lost ? 'Status: Lost' : 'Status: Found',
    excludeSemantics: true,
    child: SizedBox(
      width: lost ? 51 : 59,
      height: 30,
      child: CustomPaint(
        painter: _RibbonPainter(lost: lost),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 3, 10, 9),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              lost ? 'Lost' : 'Found',
              style: GoogleFonts.ibmPlexSans(
                color: Colors.white,
                fontSize: 12,
                height: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  final bool lost;
  const _RibbonPainter({required this.lost});
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w - 5, 0)
      ..quadraticBezierTo(w, 0, w - 1, 5)
      ..lineTo(w - 9, h - 13)
      ..quadraticBezierTo(w - 12, h - 7, w - 20, h - 7)
      ..lineTo(13, h - 7)
      ..quadraticBezierTo(4, h - 7, 0, h)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: lost
              ? const [Color(0xFFE64B4B), Color(0xFFC82332), Color(0xFFAC1928)]
              : const [Color(0xFF28AB62), Color(0xFF087F43), Color(0xFF076739)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter oldDelegate) => oldDelegate.lost != lost;
}

class _GlossyAction extends StatelessWidget {
  final double width, height;
  final String tooltip;
  final bool message, saved;
  final VoidCallback? onTap;
  const _GlossyAction({
    required this.width,
    required this.height,
    required this.tooltip,
    this.message = false,
    this.saved = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: message
                  ? const [
                      Color(0xFF45B3FF),
                      Color(0xFF1685FA),
                      Color(0xFF0759EF),
                      Color(0xFF143DF4),
                    ]
                  : const [Color(0xFFF5FAFF), Color(0xFFEAF3FE), Color(0xFFD4E4FC)],
            ),
            boxShadow: [
              BoxShadow(
                color: message ? const Color(0x504A9EFF) : const Color(0x5082A9E8),
                blurRadius: 5,
                offset: const Offset(0, 3),
              ),
              const BoxShadow(color: Color(0xB0FFFFFF), blurRadius: 4, offset: Offset(-1, -1)),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: CustomPaint(
              foregroundPainter: _ActionRimPainter(message: message),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  enableFeedback: false,
                  onTap: LoopTouch.bind(message ? Cue.nav : Cue.select, onTap),
                  borderRadius: radius,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Center(
                      child: CustomPaint(
                        size: const Size(21, 21),
                        painter: _ActionIconPainter(message: message, saved: saved),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionRimPainter extends CustomPainter {
  final bool message;
  const _ActionRimPainter({required this.message});
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.7), const Radius.circular(9.3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: message
              ? const [Color(0xFFA9E8FF), Color(0xFF83C4FF), Color(0xFF1452C9)]
              : const [Colors.white, Color(0xFFF5FAFF), Color(0xFFBFD4F6)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(8)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = const Color(0x45FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _ActionRimPainter oldDelegate) => oldDelegate.message != message;
}

class _ActionIconPainter extends CustomPainter {
  final bool message, saved;
  const _ActionIconPainter({required this.message, required this.saved});
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final color = message ? Colors.white : ItemCard.blue;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (message) {
      final bubble = Path()
        ..moveTo(12, 3)
        ..cubicTo(5, 3, 2, 7, 2, 12)
        ..cubicTo(2, 15, 3.7, 17, 6, 18)
        ..lineTo(4.5, 22)
        ..lineTo(10, 19)
        ..cubicTo(19, 20, 22, 16, 22, 11.5)
        ..cubicTo(22, 6, 18, 3, 12, 3)
        ..close();
      canvas.drawPath(bubble, stroke);
      for (final x in [7.5, 12.0, 16.5]) {
        canvas.drawCircle(Offset(x, 11.5), 1.25, Paint()..color = color);
      }
    } else {
      final bookmark = Path()
        ..moveTo(6, 21)
        ..lineTo(6, 5)
        ..quadraticBezierTo(6, 3, 8, 3)
        ..lineTo(16, 3)
        ..quadraticBezierTo(18, 3, 18, 5)
        ..lineTo(18, 21)
        ..lineTo(12, 17)
        ..close();
      if (saved) canvas.drawPath(bookmark, Paint()..color = color);
      canvas.drawPath(bookmark, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ActionIconPainter oldDelegate) =>
      oldDelegate.message != message || oldDelegate.saved != saved;
}
