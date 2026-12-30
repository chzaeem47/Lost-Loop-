import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'account_data.dart';
import 'listing_limit.dart';

const _blue = Color(0xFF143DF4);
const _ink = Color(0xFF070F47);

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});
  @override
  Widget build(BuildContext context) => AccountData(builder: (uid, _) {
    return Scaffold(
      backgroundColor: AppbarWidget.background,
      appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: _ink,
        title: Text('Premium', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700))),
      body: SafeArea(child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 490),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(colors: [_ink, _blue], end: Alignment.bottomRight)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFCD61), size: 40),
              const SizedBox(height: 18),
              Text('LostLoop Premium', style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, color: Colors.white, fontSize: 25)),
              const SizedBox(height: 8),
              const Text('Preview only · Coming soon', style: TextStyle(color: Colors.white, fontSize: 16)),
            ])),
          const SizedBox(height: 22),
          Card(color: Colors.white, elevation: 0, child: Padding(padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Free plan', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 18),
              _Meter(key: ValueKey(uid), uid: uid),
              const SizedBox(height: 16),
              const Text('Lost and Found share one weekly limit. Resets every Monday at 12:00 AM, Pakistan time.',
                style: TextStyle(color: _ink, height: 1.5)),
            ]))),
          const ListTile(leading: Icon(Icons.verified_outlined, color: _blue),
            title: Text('All four badges are free'),
            subtitle: Text('Earn them with your verified return streak.')),
        ]),
      ))),
    );
  });
}

class _Meter extends StatefulWidget {
  final String uid;
  const _Meter({super.key, required this.uid});
  @override
  State<_Meter> createState() => _MeterState();
}

class _MeterState extends State<_Meter> {
  late final usage = FirebaseFirestore.instance.collection('llWeeklyUsage').doc(widget.uid).snapshots();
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
      if (snap.hasError) return const Text('Usage unavailable');
      if (!snap.hasData || snap.data!.metadata.hasPendingWrites) return const LinearProgressIndicator();
      try {
        final count = weeklyUsed(snap.data!.data(), DateTime.now());
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$count of $weeklyLimit listings this week',
            style: const TextStyle(color: _blue, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: (count / weeklyLimit).clamp(0.0, 1.0).toDouble(),
            color: _blue, backgroundColor: const Color(0xFFDFEBFF)),
        ]);
      } on FormatException {
        return const Text('Usage unavailable');
      }
    });
}
