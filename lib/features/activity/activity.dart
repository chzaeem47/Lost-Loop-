import 'package:flutter/material.dart';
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _canvas,
    appBar: AppBar(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      title: Text(saved ? 'Saved Items' : 'Notifications'),
      actions: [
        if (!saved)
          IconButton(
            onPressed: () => _readAll(context),
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all_rounded),
          ),
      ],
    ),
    body: SafeArea(
      child: StreamBuilder(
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
              if (!saved)
                return MatchCard(
                  data: doc.data(),
                  onOpen: (chat) => MatchPush.openEntry(doc.id, uid, chat),
                );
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
      ),
    ),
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _canvas,
    appBar: AppBar(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      title: const Text('Nearby Items'),
      actions: [
        IconButton(
          tooltip: 'Use current location',
          onPressed: busy ? null : _locate,
          icon: const Icon(Icons.my_location_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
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
            ListTile(
              leading: const Icon(Icons.near_me_rounded, color: _blue),
              title: Text(center!.name, maxLines: 2),
              subtitle: const Text('Within 1 km · Nearest first'),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final key in ['all', 'lost', 'found'])
                  ChoiceChip(
                    label: Text(key[0].toUpperCase() + key.substring(1)),
                    selected: type == key,
                    onSelected: (_) => setState(() => type = key),
                  ),
              ],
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
  );
}
