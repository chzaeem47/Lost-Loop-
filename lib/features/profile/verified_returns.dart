import 'package:google_fonts/google_fonts.dart';
import 'return_levels.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

typedef _Data = Map<String, dynamic>;
typedef _Room = QueryDocumentSnapshot<_Data>;
const _blue = Color(0xFF143DF4);
const _ink = Color(0xFF10143D);
class FinderIdentity extends StatefulWidget {
  final String name;
  final TextStyle style;
  const FinderIdentity({super.key, required this.name, required this.style});

  @override
  State<FinderIdentity> createState() => _FinderIdentityState();
}

class _FinderIdentityState extends State<FinderIdentity> {
  late final _auth = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _auth,
    builder: (context, account) {
      final uid = account.data?.uid;
      if (uid == null) return _identity(0);
      return StreamBuilder<DocumentSnapshot<_Data>>(
        key: ValueKey(uid),
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snapshot) {
          final value = snapshot.data?.data()?['llVerifiedPoints'];
          return _identity(value is int && value > 0 ? value : 0);
        },
      );
    },
  );

  Widget _identity(int points) {
    final tier = returnLevel(points);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (tier >= 0) ...[
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFF),
            border: Border.all(color: const Color(0xFFCDDEF9)),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset(badgePath(tier), width: 22, height: 22),
              const SizedBox(width: 4),
              Flexible(child: Text(returnLevels[tier].name, textAlign: TextAlign.center,
                style: widget.style.copyWith(fontSize: 12, color: const Color(0xFF234C94),
                  fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
        const SizedBox(height: 5),
      ] else
        const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(child: Text(widget.name, textAlign: TextAlign.center,
          maxLines: 2, overflow: TextOverflow.ellipsis, style: widget.style)),
      ]),
    ]);
  }
}

class HandoverMenu extends StatefulWidget {
  final Widget Function(String, VoidCallback?) row;
  const HandoverMenu({super.key, required this.row});

  @override
  State<HandoverMenu> createState() => _HandoverMenuState();
}

class _HandoverMenuState extends State<HandoverMenu> {
  late final _auth = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _auth,
    builder: (context, auth) {
      final uid = auth.data?.uid;
      if (uid == null) return widget.row('Item Handovers', null);
      return StreamBuilder<QuerySnapshot<_Data>>(
        key: ValueKey(uid),
        stream: FirebaseFirestore.instance.collection('conversations')
            .where('participants', arrayContains: uid).snapshots(),
        builder: (context, snapshot) {
          final count = snapshot.data?.docs.where((d) => d.data()['requesterId'] == uid &&
              d.data()['handover']?['state'] == 'pending').length ?? 0;
          return widget.row(count == 0 ? 'Item Handovers' : 'Item Handovers ($count)', () {
            if (FirebaseAuth.instance.currentUser?.uid != uid) return;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => _Handovers(uid: uid)));
          });
        },
      );
    },
  );
}

class _Handovers extends StatefulWidget {
  final String uid;
  const _Handovers({required this.uid});
  @override
  State<_Handovers> createState() => _HandoversState();
}

class _HandoversState extends State<_Handovers> {
  final db = FirebaseFirestore.instance;
  late final rooms = db.collection('conversations').where('participants', arrayContains: widget.uid).snapshots();
  late final listings = db.collection('listings').where('ownerId', isEqualTo: widget.uid).snapshots();
  late final StreamSubscription<User?> auth;
  final busy = <String>{};

  @override
  void initState() {
    super.initState();
    auth = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (mounted && user?.uid != widget.uid) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  void dispose() {
    auth.cancel();
    super.dispose();
  }

  static const outcomes = {
    'pending': 'Request sent. The recipient can respond later.',
    'rewarded': 'Return confirmed. The finder earned one point.',
    'cooldown': 'Return confirmed.',
    'cancelled': 'Request cancelled.',
    'declined': 'Request declined. No point awarded.',
    'blocked': 'Contact unavailable.',
    'expired': 'Listing changed or unavailable. No reward was issued.',
    'pendingElsewhere': 'Another request is pending. Cancel it first.',
    'unavailable': 'Use an active found listing with the original chat title.',
    'already': 'This listing was already counted.',
    'stale': 'Request changed. Check the current status.',
    'profile': 'Finder profile unavailable. Try again after fixing the profile.',
  };

  void notice(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> send(_Room room, String action, String peer) async {
    if (busy.contains(room.id)) return;
    final data = room.data();
    final prompt = <String,String>{
      'request': 'Did you give this item to $peer? Only send this after the handover.',
      'accept': 'Have you received this item from $peer? This will resolve the listing.',
      'decline': 'Decline this request?',
      'cancel': 'Cancel your pending request?',
    };
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(data['listingTitle'] as String),
      content: Text(prompt[action]!),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go back')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
      ],
    ));
    if (yes != true || !mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    setState(() => busy.add(room.id));
    try {
      final ref = db.collection('llReturnActions').doc();
      await ref.set({
        'actor': widget.uid, 'action': action, 'chatId': room.id,
        'token': action == 'request' ? '' : data['handover']['token'],
        'status': 'queued', 'sentAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 12));
      final result = await ref.snapshots().firstWhere((s) => s.data()?['status'] == 'done')
          .timeout(const Duration(seconds: 15));
      notice(outcomes[result.data()?['result']] ?? 'Unable to complete. Check the request.');
    } on TimeoutException {
      notice('Waiting for connection or worker. Check the status before retrying.');
    } on FirebaseException catch (e) {
      notice('Handover: ${e.code}. Check your connection and rules.');
    } finally {
      if (mounted) setState(() => busy.remove(room.id));
    }
  }

  Widget tile(_Room room, bool active) {
    final d = room.data();
    final finder = d['ownerId'] == widget.uid;
    final peer = (finder ? d['requesterId'] : d['ownerId']) as String;
    final state = d['handover']?['state'] as String?;
    final pending = state == 'pending';
    final complete = state == 'rewarded' || state == 'cooldown';
    return Card(
      key: ValueKey(room.id), color: Colors.white, elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(padding: const EdgeInsets.all(16),
        child: StreamBuilder<DocumentSnapshot<_Data>>(
          stream: room.reference.collection('members').doc(peer).snapshots(),
          builder: (context, member) {
            final name = member.data?.data()?['name']?.toString().trim() ?? '';
            final who = name.isEmpty ? 'Chat member' : name;
            final photo = member.data?.data()?['photoURL']?.toString() ?? '';
            Widget button(String action, String label) => FilledButton(
              style: FilledButton.styleFrom(backgroundColor:
                action == 'decline' || action == 'cancel' ? _ink : _blue),
              onPressed: () => send(room, action, who), child: Text(label));
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 18, backgroundColor: const Color(0xFFE7EEFF),
                  foregroundImage: photo.startsWith('https://') ? NetworkImage(photo) : null,
                  child: const Icon(Icons.person_outline_rounded, color: _blue)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(finder ? 'Recipient' : 'Finder', style: const TextStyle(fontSize: 12, color: _blue)),
                  Text(who, style: GoogleFonts.nunito(fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic, fontSize: 16, color: _ink)),
                ])),
              ]),
              const SizedBox(height: 8),
              if (state != null) Text(pending ? (finder ? 'Waiting for recipient' :
                'Did you receive your item?') : outcomes[state] ?? state),
              if (busy.contains(room.id)) const LinearProgressIndicator()
              else if (pending) Wrap(spacing: 8, children: [
                if (finder) button('cancel','Cancel request') else ...[
                  button('accept','Yes, received'), button('decline','Not received'),
                ],
              ])
              else if (finder && active && !complete) button('request','Item returned'),
            ]);
          },
        )),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF2F5FF),
    appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: _ink,
      title: Text('Item Handovers', style: GoogleFonts.nunito(fontWeight: FontWeight.w800,
        fontStyle: FontStyle.italic))),
    body: StreamBuilder<QuerySnapshot<_Data>>(
      stream: rooms,
      builder: (context, chats) => StreamBuilder<QuerySnapshot<_Data>>(
        stream: listings,
        builder: (context, own) {
          if (chats.hasError || own.hasError) {
            return const Center(child: Text('Could not load handovers. Check Firestore permissions.'));
          }
          if (!chats.hasData || !own.hasData) return const Center(child: CircularProgressIndicator());
          final active = own.data!.docs.where((e) => e.data()['type'] == 'found' &&
              e.data()['status'] == 'active').map((e) => e.id).toSet();
          bool eligible(_Room d) => d.data()['ownerId'] == widget.uid && active.contains(d.data()['listingId']);
          int rank(_Room d) => d.data()['handover']?['state'] == 'pending' ? 0 : eligible(d) ? 1 : 2;
          final rows = chats.data!.docs.where((d) => eligible(d) || d.data()['handover'] != null)
            .toList()..sort((a,b) => rank(a).compareTo(rank(b)));
          final groups = <String, List<_Room>>{};
          for (final row in rows) {
            final id = row.data()['listingId'] as String;
            (groups[id] ??= <_Room>[]).add(row);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container( // Handover banner
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(colors: [_blue, Color(0xFF1029BB)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  boxShadow: const [BoxShadow(color: Color(0x30143DF4),
                    blurRadius: 12, offset: Offset(0, 5))]),
                child: Row(children: [
                  const CircleAvatar(backgroundColor: Colors.white,
                    child: Icon(Icons.handshake_outlined, color: _blue)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(
                    groups.isEmpty
                      ? 'No handovers yet. Start a chat from a Found listing.'
                      : 'Confirm only after the item changes hands.',
                    style: const TextStyle(color: Colors.white, height: 1.4,
                      fontWeight: FontWeight.w600))),
                ])),

              for (final entry in groups.entries)
                buildGroup(entry.key, entry.value, eligible),
            ],
          );
        },
      ),
    ),
  );

  Widget buildGroup(String id, List<_Room> group, bool Function(_Room) eligible) {
    final first = group.first.data();
    final finder = first['ownerId'] == widget.uid;
    final pending = group.where((r) => r.data()['handover']?['state'] == 'pending').length;
    final count = group.length;
    final kind = finder ? (count == 1 ? 'chat' : 'chats') : (count == 1 ? 'request' : 'requests');
    return Card(
      key: ValueKey(id), margin: const EdgeInsets.only(bottom: 12), elevation: 0,
      clipBehavior: Clip.antiAlias, color: Colors.white,
      shape: RoundedRectangleBorder(side: const BorderSide(color: Color(0xFFD2DFFF)), borderRadius: BorderRadius.circular(22)),
      child: ExpansionTile(
        key: PageStorageKey<String>('handover-${widget.uid}-$id'),
        shape: const Border(), collapsedShape: const Border(),
        iconColor: _blue, collapsedIconColor: _blue,
        leading: CircleAvatar(backgroundColor: _blue,
          child: Icon(finder ? Icons.inventory_2_outlined : Icons.handshake_outlined, color: Colors.white)),
        title: Text(first['listingTitle'] as String, style: GoogleFonts.nunito(
          fontSize: 18, fontStyle: FontStyle.italic, fontWeight: FontWeight.w800, color: _ink)),
        subtitle: Text('${finder ? "I found" : "My item"} · $count $kind${pending > 0 ? " · $pending pending" : ""}',
          style: const TextStyle(color: _blue, fontSize: 13)),
        children: [
          for (final room in group) ...[
            const Divider(height: 1, indent: 16, endIndent: 16),
            tile(room, pending == 0 && eligible(room)),
          ],
        ],
      ),
    );
  }
}
