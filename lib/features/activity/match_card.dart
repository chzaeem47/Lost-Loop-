import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const _blue = Color(0xff143df4);
const _ink = Color(0xff10143d);

String matchHeading(Map<String, dynamic> data) {
  final meters = data['meters'];
  return meters is num && meters <= 1000 ? 'Possible match nearby' : 'Possible match found';
}

class MatchCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final void Function(bool chat) onOpen;
  final VoidCallback? dismiss;
  const MatchCard({super.key, required this.data, required this.onOpen, this.dismiss});

  @override
  Widget build(BuildContext context) {
    final url = data['photo'] as String? ?? '';
    final time = (data['createdAt'] as Timestamp?)?.toDate();
    final meters = data['meters'];
    final age = time == null ? 0 : DateTime.now().difference(time).inMinutes;
    final stamp = age < 1
        ? 'now'
        : age < 60
        ? '${age}m'
        : age < 1440
        ? '${age ~/ 60}h'
        : MaterialLocalizations.of(context).formatShortDate(time!);
    final radius = BorderRadius.circular(26);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(color: Color(0x22143df4), blurRadius: 19, offset: Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: Colors.white, width: 1.5),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xfcffffff), Color(0xeddfebff)],
                ),
              ),
              child: InkWell(
                onTap: () => onOpen(false),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: _blue,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Image.asset(
                              'assets/images/infinity_logo.png',
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'LostLoop',
                              style: GoogleFonts.nunito(
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                                color: _blue,
                                fontSize: 17,
                              ),
                            ),
                          ),
                          Text(
                            '  ·  $stamp',
                            style: const TextStyle(color: Color(0xff566581), fontSize: 12),
                          ),
                          const Spacer(),
                          if (data['read'] == false)
                            const CircleAvatar(radius: 4, backgroundColor: _blue),
                          if (dismiss != null)
                            IconButton(
                              tooltip: 'Dismiss',
                              onPressed: dismiss,
                              icon: const Icon(Icons.close, size: 18),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  matchHeading(data),
                                  style: GoogleFonts.nunito(
                                    fontSize: 19,
                                    color: _ink,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Someone posted “${data['title']}” as found. Is it yours?',
                                  style: GoogleFonts.nunito(
                                    fontSize: 15,
                                    color: _ink,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (url.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.network(
                                  url,
                                  width: 72,
                                  height: 72,
                                  cacheWidth: 180,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, color: _blue, size: 17),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              [
                                data['location'],
                                if (meters is num) '$meters m from your lost location',
                              ].join(' · '),
                              style: const TextStyle(color: Color(0xff405781), fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _blue,
                              padding: const EdgeInsets.symmetric(horizontal: 15),
                            ),
                            onPressed: () => onOpen(false),
                            child: const Text('View match'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _blue,
                              padding: const EdgeInsets.symmetric(horizontal: 15),
                            ),
                            onPressed: () => onOpen(true),
                            child: const Text('Message finder'),
                          ),
                        ],
                      ),
                    ],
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
