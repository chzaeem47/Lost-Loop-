import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/widgets/listing_filter_bar.dart';
import '../../shared/loop_touch.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/services/location_service.dart';
import '../../services/match_push.dart';
import '../../shared/widgets/set_location.dart';
import '../listings/listing_service.dart';
import '../listings/listing_model.dart';
import '../listings/listing_details/listing_details_screen.dart';
import '../listings/services/item_card.dart';
import '../messaging/chat_screen.dart';
import 'bookmark.dart';
import 'match_card.dart';
import 'inbox_card.dart';

const _blue = Color(0xff143df4);
const _canvas = Color(0xffeff4ff);
const _loading = Center(child: CircularProgressIndicator(color: _blue));

class UnreadCount extends StatelessWidget {
  final Widget Function(int count) builder;
  const UnreadCount(this.builder, {super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return builder(0);
    return StreamBuilder(
      key: ValueKey(uid),
      stream: userEntries(uid, 'matchInbox').where('read', isEqualTo: false).snapshots(),
      builder: (_, snap) => builder(snap.data?.size ?? 0),
    );
  }
}

void openActivity(BuildContext context, {bool saved = false}) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _Activity(uid, saved)));
}

class _Activity extends StatelessWidget {
  final String uid;
  final bool saved;
  const _Activity(this.uid, this.saved);

  Future<void> _readAll(BuildContext context) async {
    try {
      final unread = await userEntries(uid, 'matchInbox').where('read', isEqualTo: false).get();
      for (int start = 0; start < unread.size; start += 400) {
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in unread.docs.skip(start).take(400)) {
          batch.update(doc.reference, {'read': true});
        }
        await batch.commit();
      }
      await MatchPush.clearAlerts();
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not mark all as read.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (saved) {
      return Scaffold(
        backgroundColor: _canvas,
        appBar: AppBar(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          title: const Text('Saved Items'),
        ),
        body: SafeArea(child: _entries()),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: _canvas,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _canvas,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Row(
                  children: [
                    _NearbyGlassButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onTap: () => Navigator.maybePop(context),
                    ),
                    Expanded(
                      child: Text(
                        'Notifications',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.nunito(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xff10143D),
                        ),
                      ),
                    ),
                    _NearbyGlassButton(
                      icon: Icons.done_all_rounded,
                      tooltip: 'Mark all as read',
                      onTap: () => _readAll(context),
                    ),
                  ],
                ),
              ),
              Expanded(child: _entries()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entries() => StreamBuilder(
    stream: userEntries(
      uid,
      saved ? 'savedItems' : 'matchInbox',
    ).orderBy(saved ? 'savedAt' : 'createdAt', descending: true).snapshots(),
    builder: (context, snap) {
      if (FirebaseAuth.instance.currentUser?.uid != uid) return const SizedBox.shrink();
      if (snap.hasError) return _empty('Unable to load your activity. Try again later.');
      if (!snap.hasData) return _loading;
      final docs = snap.data!.docs;
      if (docs.isEmpty)
        return _empty(
          saved
              ? 'Tap a bookmark to save an item here.'
              : 'Possible matches for your lost items will appear here.',
        );
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        itemCount: docs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final doc = docs[index];
          if (!saved) {
            final data = doc.data();
            final time = (data['createdAt'] as Timestamp?)?.toDate();
            final title = (data['title'] as String? ?? '').trim();
            final meters = data['meters'];
            final distance = meters is num && meters.isFinite && meters >= 0
                ? ' · ${meters.round()} m between reports'
                : '';
            return InboxCard(
              key: ValueKey(doc.id),
              title: title.isEmpty ? 'Found item' : title,
              subtitle: '${matchHeading(data)}$distance',
              imagePath: data['photo'] as String? ?? '',
              location: data['location'] as String? ?? '',
              postedAt: time,
              date: time == null ? '' : MaterialLocalizations.of(context).formatShortDate(time),
              unread: data['read'] != true,
              onTap: () => MatchPush.openEntry(doc.id, uid, false),
              onMessageTap: () => MatchPush.openEntry(doc.id, uid, true),
            );
          }
          return StreamBuilder<ListingModel?>(
            key: ValueKey(doc.id),
            stream: ListingService().watchListingById(doc.id),
            builder: (_, item) {
              if (item.connectionState == ConnectionState.waiting && !item.hasData) {
                return const LinearProgressIndicator();
              }
              final listing = item.data;
              if (listing == null || listing.status != 'active') {
                return ListTile(
                  tileColor: Colors.white,
                  title: const Text('Listing unavailable'),
                  trailing: Bookmark(
                    doc.id,
                        (_, toggle) => IconButton(
                      onPressed: toggle,
                      tooltip: 'Remove bookmark',
                      icon: const Icon(Icons.bookmark_remove_outlined),
                    ),
                  ),
                );
              }
              return _card(context, listing);
            },
          );
        },
      );
    },
  );
}


Widget _empty(String text) => Center(
  child: Padding(
    padding: const EdgeInsets.all(28),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 16, color: Color(0xff394563)),
    ),
  ),
);

Widget _card(BuildContext context, ListingModel item, {int? meters}) => ItemCard(
  key: ValueKey(item.id),
  listingId: item.id,
  title: item.title,
  subtitle: item.description,
  location: meters == null ? item.location : '$meters m · ${item.location}',
  postedAt: item.createdAt,
  date: MaterialLocalizations.of(context).formatShortDate(item.incidentDate),
  imagePath: item.imageUrls.isEmpty ? '' : item.imageUrls.first,
  isLost: item.type == 'lost',
  status: item.type == 'lost' ? 'Missing' : 'Found',
  onTap: () =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetails(listing: item))),
  onMessageTap: () => openListingChat(context, item),
);

List<(ListingModel, double)> withinCampus(
  List<ListingModel> items,
  SelectedLocation center,
  String type,
) {
  final rows = <(ListingModel, double)>[];
  for (final item in items) {
    if (item.status != 'active' ||
        (type != 'all' && item.type != type) ||
        !LocationService.validCoordinates(latitude: item.latitude, longitude: item.longitude))
      continue;
    final distance = Geolocator.distanceBetween(
      center.latitude,
      center.longitude,
      item.latitude!,
      item.longitude!,
    );
    if (distance <= 1000) rows.add((item, distance));
  }
  return rows..sort((a, b) => a.$2.compareTo(b.$2));
}

class NearbyPage extends StatefulWidget {
  final SelectedLocation? center;
  const NearbyPage(this.center, {super.key});
  @override
  State<NearbyPage> createState() => _NearbyState();
}

class _NearbyState extends State<NearbyPage> {
  late SelectedLocation? center = widget.center;
  late final listings = ListingService().getAllListings();
  String type = 'all';
  bool busy = false;
  String? problem;

  @override
  void initState() {
    super.initState();
    if (center == null) _locate();
  }

  Future<void> _locate() async {
    if (busy) return;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final p = await LocationService().getCurrentLocation().timeout(const Duration(seconds: 20));
      if (mounted)
        setState(
          () => center = SelectedLocation(
            name: 'Current location',
            latitude: p.latitude,
            longitude: p.longitude,
          ),
        );
    } catch (_) {
      if (mounted) setState(() => problem = 'Check GPS and location permission, then try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: _canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
    child: Scaffold(
    backgroundColor: _canvas,
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _NearbyGlassButton(icon: Icons.arrow_back_rounded,
                  tooltip: 'Back', onTap: () => Navigator.maybePop(context)),
                _NearbyGlassButton(icon: Icons.my_location_rounded,
                  tooltip: 'Use current location', onTap: busy ? null : _locate),
              ],
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text(problem!),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: Geolocator.openAppSettings,
                        child: const Text('Permissions'),
                      ),
                      TextButton(
                        onPressed: Geolocator.openLocationSettings,
                        child: const Text('GPS'),
                      ),
                      TextButton(onPressed: _locate, child: const Text('Retry')),
                    ],
                  ),
                ],
              ),
            ),
          if (center != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _NearbyLocationCard(name: center!.name),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListingFilterBar(
                height: 46,
                selected: ListingFilter.values.firstWhere((v) => v.name == type),
                onChanged: (value) => setState(() => type = value.name),
              ),
            ),
            Expanded(
              child: StreamBuilder(
                stream: listings,
                builder: (context, snap) {
                  if (snap.hasError) return _empty('Unable to load nearby listings.');
                  if (!snap.hasData) return _loading;
                  final rows = withinCampus(snap.data!, center!, type);
                  if (rows.isEmpty)
                    return _empty('No matching items within 1 km of this location.');
                  return ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (_, i) => _card(context, rows[i].$1, meters: rows[i].$2.round()),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    ),
    ),
  );
}

class _NearbyGlassButton extends StatelessWidget {
  const _NearbyGlassButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: const [BoxShadow(color: Color(0x3382A9E8), blurRadius: 10, offset: Offset(0, 4))],
    ),
    child: ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xEEFFFFFF), Color(0xAAD4E5FF)]),
              border: Border.all(color: Colors.white, width: 1.4),
            ),
            child: IconButton(
              tooltip: tooltip,
              enableFeedback: false,
              onPressed: LoopTouch.bind(Cue.nav, onTap),
              color: _blue,
              icon: Icon(icon, size: 24),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NearbyLocationCard extends StatelessWidget {
  const _NearbyLocationCard({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(color: Color(0x3382A9E8), blurRadius: 14, offset: Offset(0, 5))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _NearbyMapPainter())),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xF5FFFFFF), Color(0xDDF1F7FF), Color(0x00FFFFFF)], stops: [0, .48, 1]),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white, width: 1.5),
          ))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 14, 22),
            child: Row(children: [
              Expanded(flex: 7, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: GoogleFonts.ibmPlexSans(fontSize: 19, fontWeight: FontWeight.w700, color: const Color(0xFF10143D))),
                  const SizedBox(height: 5),
                  Text('Within 1 km · Nearest first', style: GoogleFonts.ibmPlexSans(fontSize: 13, color: const Color(0xFF52617D))),
                ],
              )),
              const Expanded(flex: 3, child: Icon(Icons.location_on_rounded, size: 44, color: _blue)),
            ]),
          ),
        ],
      ),
    ),
  );
}

// Decorative map illustration only; GPS coordinates are used by withinCampus.
class _NearbyMapPainter extends CustomPainter {
  const _NearbyMapPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFDCEBFA));
    canvas.save();
    canvas.scale(size.width / 340, size.height / 110);
    final park = Paint()..color = const Color(0xFFC6E4D9);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(225, 8, 56, 34), const Radius.circular(8)), park);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(287, 73, 48, 33), const Radius.circular(8)), park);
    final roads = <Path>[
      Path()..moveTo(125, -10)..lineTo(340, 88),
      Path()..moveTo(190, 120)..lineTo(260, -10),
      Path()..moveTo(275, 120)..lineTo(340, 8),
      Path()..moveTo(120, 85)..quadraticBezierTo(235, 35, 350, 52),
    ];
    for (final path in roads) {
      canvas.drawPath(path, Paint()..color = const Color(0xFFBFD3E8)..style = PaintingStyle.stroke..strokeWidth = 10);
      canvas.drawPath(path, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 7);
    }
    final center = const Offset(281, 55);
    canvas.drawCircle(center, 43, Paint()..color = const Color(0x18143DF4));
    canvas.drawCircle(center, 43, Paint()..color = const Color(0x66143DF4)..style = PaintingStyle.stroke..strokeWidth = 1.3);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _NearbyMapPainter oldDelegate) => false;
}
