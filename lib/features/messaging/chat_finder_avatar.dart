import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const _blue = Color(0xFF143DF4);
const _navy = Color(0xFF10143D);
const _ice = Color(0xFFEFF6FF);

class _Tier {
  final int minimum;
  final String title;
  final IconData icon;
  const _Tier(this.minimum, this.title, this.icon);
}

const _ranks = [
  _Tier(1, 'Helpful Finder', Icons.favorite_rounded),
  _Tier(3, 'Community Helper', Icons.star_rounded),
  _Tier(10, 'Campus Hero', Icons.shield_rounded),
  _Tier(25, 'Campus Guardian', Icons.verified_rounded),
  _Tier(50, 'Lost Loop Legend', Icons.diamond_rounded),
  _Tier(100, 'Hall of Fame', Icons.emoji_events_rounded),
];

class ChatFinderAvatar extends StatefulWidget {
  final String? chatId, peerId;
  final Widget child;
  const ChatFinderAvatar({super.key, required this.chatId, required this.peerId,
    required this.child});

  @override
  State<ChatFinderAvatar> createState() => _ChatFinderAvatarState();
}

class _ChatFinderAvatarState extends State<ChatFinderAvatar> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _room;

  void _connect() {
    final id = widget.chatId;
    _room = id == null || id.isEmpty ? null :
        FirebaseFirestore.instance.collection('conversations').doc(id).snapshots();
  }

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(ChatFinderAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chatId != oldWidget.chatId || widget.peerId != oldWidget.peerId) {
      _connect();
    }
  }

  void _details(_Tier rank, int points, int total) {
    showModalBottomSheet<void>(
      context: context, backgroundColor: _ice, useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(top: false, child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(height: 4, width: 36, decoration: BoxDecoration(
            color: const Color(0xFFB8CEEF), borderRadius: BorderRadius.circular(8))),
          const SizedBox(height: 18),
          CircleAvatar(radius: 16, backgroundColor: _blue, child: Icon(rank.icon, size: 18, color: Colors.white)),
          const SizedBox(height: 10),
          Text(rank.title, textAlign: TextAlign.center, style: GoogleFonts.ibmPlexSans(
            color: _navy, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Text('$total confirmed ${total == 1 ? "return" : "returns"}',
            style: GoogleFonts.ibmPlexSans(color: _navy, fontSize: 17, fontWeight: FontWeight.w600)),
          Text('🔥$points streak', style: GoogleFonts.ibmPlexSans(
            color: _blue, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            style: OutlinedButton.styleFrom(foregroundColor: _blue,
              side: const BorderSide(color: _blue, width: 1.2), shape: const StadiumBorder()),
            child: Text('Close', style: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600))),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52, height: 56,
    child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      key: ValueKey(widget.chatId),
      stream: _room,
      builder: (context, snap) {
        final room = snap.data?.data();
        final peer = widget.peerId;
        final role = peer == null ? null : room?['ownerId'] == peer ? 'owner' :
            room?['requesterId'] == peer ? 'requester' : null;
        final stats = room?['llChatStats'];
        final data = stats is Map && role != null ? stats[role] : null;
        final points = data is Map ? data['points'] : null;
        final total = data is Map ? data['total'] : null;
        if (snap.hasError || points is! int || total is! int || points < 1 || total < points) {
          return Align(alignment: Alignment.centerLeft, child: widget.child);
        }
        final level = _ranks.lastIndexWhere((t) => points >= t.minimum);
        final tier = _ranks[level];
        return Semantics(
          button: true, label: '${tier.title}, $points streak, $total confirmed returns',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _details(tier, points, total),
            child: Stack(children: [
              Positioned(left: 0, top: 1, width: 48, height: 48,
                child: CustomPaint(painter: _FinderRing(level),
                  child: Center(child: IgnorePointer(child: widget.child)))),
              Positioned(left: 0, top: 2, child: Container(
                width: 16, height: 16, decoration: BoxDecoration(
                  shape: BoxShape.circle, color: level >= 3 ? _navy : _blue,
                  border: Border.all(color: Colors.white, width: 1.4)),
                child: Icon(tier.icon, color: Colors.white, size: 10))),
              Positioned(right: 1, bottom: 0, child: SizedBox(
                height: 13, child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 32),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text('🔥$points',
                    style: GoogleFonts.ibmPlexSans(color: _navy, fontSize: 10,
                      height: 1.12, fontWeight: FontWeight.w700,
                      shadows: const [Shadow(color: _ice, blurRadius: 2)])))))),
            ]),
          ),
        );
      },
    ),
  );
}

class _FinderRing extends CustomPainter {
  final int level;
  const _FinderRing(this.level);
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 1;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: [
        _blue, const Color(0xFF69AFFE), level >= 2 ? _navy : _blue, _blue,
      ]).createShader(bounds);
    final segments = const [1, 3, 4, 6, 8, 12][level];
    if (segments == 1) {
      canvas.drawCircle(center, radius, paint);
    } else {
      final angle = math.pi * 2 / segments;
      for (var i = 0; i < segments; i++) {
        canvas.drawArc(bounds, i * angle - 1.5, angle - .16, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FinderRing oldDelegate) => oldDelegate.level != level;
}
