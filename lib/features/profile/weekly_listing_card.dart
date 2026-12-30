import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'listing_limit.dart';

const _blue = Color(0xFF143DF4);

TextStyle _label(double size, [Color color = Colors.white]) => GoogleFonts.ibmPlexSans(
  fontSize: size, color: color, fontWeight: FontWeight.w600);

class WeeklyListingCard extends StatelessWidget {
  const WeeklyListingCard({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (_, auth) {
      final uid = auth.data?.uid;
      if (uid == null) return const SizedBox.shrink();
      // Solid weekly card
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(22)),
        child: _Meter(key: ValueKey(uid), uid: uid),
      );
    },
  );
}
class _Meter extends StatefulWidget {
  final String uid;
  const _Meter({super.key, required this.uid});
  @override
  State<_Meter> createState() => _MeterState();
}

class _MeterState extends State<_Meter> {
  late final usage = FirebaseFirestore.instance.collection('llWeeklyUsage').doc(widget.uid).snapshots(includeMetadataChanges: true);
  late final Timer refresh;
  @override
  void initState() {
    super.initState();
    refresh = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }
  @override
  void dispose() {
    refresh.cancel();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: usage, builder: (_, snap) {
      if (snap.hasError) return Text('Usage unavailable', style: _label(14));
      if (!snap.hasData || snap.data!.metadata.hasPendingWrites) return const LinearProgressIndicator(color: Colors.white, backgroundColor: Colors.white24);
      try {
        final count = weeklyUsed(snap.data!.data(), DateTime.now());
        final used = count.clamp(0, weeklyLimit).toInt();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, children: [
            Text('Weekly Listing Limit', style: _label(16)),
            Text('$used/$weeklyLimit used', style: _label(15)),
          ]),
          const SizedBox(height: 14),
          Semantics(label: '$used of $weeklyLimit listings used', excludeSemantics: true,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                for (int i = 0; i < weeklyLimit; i++) ...[
                  if (i > 0) Expanded(child: Container(height: 3,
                    color: i < used ? Colors.white : Colors.white38)),
                  AnimatedContainer(duration: const Duration(milliseconds: 220),
                    width: 23, height: 23, decoration: BoxDecoration(
                      shape: BoxShape.circle, color: i < used ? Colors.white : Colors.transparent,
                      border: Border.all(color: i < used ? Colors.white : Colors.white70, width: 2),
                    ),
                    child: i < used ? const Icon(Icons.check_rounded, size: 18, color: _blue)
                      : null),
                ],
              ]))),
          const SizedBox(height: 12),
          Text('${weeklyLimit - used} ${weeklyLimit - used == 1 ? 'listing' : 'listings'} remaining this week', style: _label(14)),
        ]);
      } on FormatException {
        return Text('Usage unavailable', style: _label(14));
      }
    });
}
