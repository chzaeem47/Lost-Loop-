import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../listings/listing_model.dart';

class ChatService {
  final _db = FirebaseFirestore.instance;
  final String uid;
  ChatService(this.uid);

  void _checkAuth() {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Session changed. Sign in again.');
    }
  }

  CollectionReference<Map<String, dynamic>> get _chats =>
      _db.collection('conversations');

  Future<String> open(ListingModel listing) async {
    _checkAuth();
    if (listing.ownerId == uid || listing.status != 'active') {
      throw StateError('Cannot contact this listing.');
    }
    final id = '${listing.id}_$uid';
    final ref = _chats.doc(id);
    await _db.runTransaction((tx) async {
      _checkAuth();
      final existing = await tx.get(ref);
      if (existing.exists) return;
      tx.set(ref, {
        'listingId': listing.id,
        'listingTitle': listing.title,
        'ownerId': listing.ownerId,
        'requesterId': uid,
        'participants': [listing.ownerId, uid],
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    return id;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> inbox() {
    _checkAuth();
    return _chats.where('participants', arrayContains: uid).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> messages(
      String id,
      int limit, {
        Timestamp? after,
      }) {
    _checkAuth();
    Query<_Data> query = _chats.doc(id).collection('messages');
    if (after != null) query = query.where('createdAt', isGreaterThan: after);
    return query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true);
  }

  // The other participant, not the listing owner in every conversation.
  String? otherParticipant(Map<String, dynamic> data) {
    final owner = data['ownerId'];
    final requester = data['requesterId'];
    if (owner == uid &&
        requester is String &&
        requester != uid &&
        requester.isNotEmpty)
      return requester;
    if (requester == uid && owner is String && owner != uid && owner.isNotEmpty)
      return owner;
    final participants = data['participants'];
    if (participants is List && participants.contains(uid)) {
      for (final participant in participants) {
        if (participant is String &&
            participant.isNotEmpty &&
            participant != uid)
          return participant;
      }
    }
    return null;
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> profile(
      String chat,
      String otherUid,
      ) {
    _checkAuth();
    return _chats.doc(chat).collection('members').doc(otherUid).snapshots();
  }

  Future<void> acknowledge(
      String chat,
      Timestamp time, {
        bool read = false,
      }) async {
    _checkAuth();
    final ref = _chats.doc(chat).collection('members').doc(uid);
    await _db.runTransaction((tx) async {
      final old = (await tx.get(ref)).data();
      final changes = <String, dynamic>{};
      for (final key in ['delivered', if (read) 'seen']) {
        final previous = old?[key];
        if (previous is! Timestamp || previous.compareTo(time) < 0)
          changes[key] = time;
      }
      if (changes.isNotEmpty) tx.set(ref, changes, SetOptions(merge: true));
    });
  }

  Future<Uint8List> _request(Map<String, dynamic> data) async {
    _checkAuth();
    final user = FirebaseAuth.instance.currentUser!;
    final token = await user.getIdToken();
    _checkAuth();
    final project = Firebase.app().options.projectId;
    final response = await http
        .post(
      Uri.https('us-central1-$project.cloudfunctions.net', '/loopMedia'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    )
        .timeout(const Duration(seconds: 40));
    _checkAuth();
    if (response.statusCode == 410) throw StateError('Already opened');
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw StateError('One-time service returned ${response.statusCode}');
    }
    return response.bodyBytes;
  }

  Future<Uint8List> openOnce(String chat, String id) =>
      _request({'op': 'open', 'chat': chat, 'message': id});

  Future<void> sendMedia(
      String chat,
      Uint8List bytes, {
        int? seconds,
        bool once = false,
      }) async {
    _checkAuth();
    if (bytes.isEmpty || bytes.length > 768000) {
      throw ArgumentError('Choose a smaller photo or shorter recording.');
    }
    final room = _chats.doc(chat);
    final msg = room.collection('messages').doc();
    if (once) {
      await _request({
        'op': 'send',
        'chat': chat,
        'message': msg.id,
        'bytes': base64Encode(bytes),
        'kind': seconds == null ? 'photo' : 'voice',
        'seconds': seconds ?? 0,
      });
      return;
    }
    final batch = _db.batch();
    batch.set(room.collection('media').doc(msg.id), {
      'senderId': uid,
      'bytes': Blob(bytes),
    });
    batch.set(msg, {
      'senderId': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'kind': seconds == null ? 'photo' : 'voice',
      'text': seconds == null ? 'Photo' : 'Voice message',
      'seconds': seconds ?? 0,
    });
    await batch.commit();
  }

  Future<void> send(String id, String text) async {
    _checkAuth();
    final value = text.trim();
    if (value.isEmpty || value.length > 2000)
      throw ArgumentError('Invalid message');
    await _chats.doc(id).collection('messages').add({
      'senderId': uid,
      'text': value,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

/// A block belongs to the account, not to a listing. The other party can
/// check this pair, but cannot browse anyone else's list.
class ChatAccess {
  final bool mine, theirs;
  const ChatAccess(this.mine, this.theirs);
  bool get allowed => !mine && !theirs;
}

typedef _Data = Map<String, dynamic>;

extension ConversationControls on ChatService {
  CollectionReference<_Data> _blocks(String owner) =>
      _db.collection('users').doc(owner).collection('blocked');

  CollectionReference<_Data> get _deletions =>
      _db.collection('users').doc(uid).collection('clearedChats');

  Stream<QuerySnapshot<_Data>> blockedUsers() {
    _checkAuth();
    return _blocks(uid).orderBy('since', descending: true).snapshots();
  }

  Future<void> setBlocked(String peer, String chat, bool block) async {
    _checkAuth();
    if (peer == uid || peer.isEmpty) throw ArgumentError('Invalid user');
    final ref = _blocks(uid).doc(peer);
    if (block) {
      await ref.set({'chat': chat, 'since': FieldValue.serverTimestamp()});
    } else {
      await ref.delete();
    }
  }

  Future<ChatAccess> checkAccess(String peer) async {
    _checkAuth();
    const server = GetOptions(source: Source.server);
    final results = await Future.wait([
      _blocks(uid).doc(peer).get(server),
      _blocks(peer).doc(uid).get(server),
    ]);
    _checkAuth();
    return ChatAccess(results.first.exists, results.last.exists);
  }

  Stream<ChatAccess> watchAccess(String peer) {
    _checkAuth();
    final subs = <StreamSubscription<DocumentSnapshot<_Data>>>[];
    late final StreamController<ChatAccess> controller;
    bool? mine, theirs;
    void publish() {
      if (mine != null && theirs != null) {
        controller.add(ChatAccess(mine!, theirs!));
      }
    }

    controller = StreamController<ChatAccess>(
      onListen: () {
        subs.add(
          _blocks(uid).doc(peer).snapshots().listen((snap) {
            mine = snap.exists;
            publish();
          }, onError: controller.addError),
        );
        subs.add(
          _blocks(peer).doc(uid).snapshots().listen((snap) {
            theirs = snap.exists;
            publish();
          }, onError: controller.addError),
        );
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );
    return controller.stream;
  }

  // "Delete for me" stores a private server timestamp, never deletes the
  // room or the other participant's history. A new message reopens the row.
  Future<void> clearForMe(String chat) async {
    _checkAuth();
    await _deletions.doc(chat).set({'through': FieldValue.serverTimestamp()});
  }

  Stream<QuerySnapshot<_Data>> clearedChats() {
    _checkAuth();
    return _deletions.snapshots(includeMetadataChanges: true);
  }

  Stream<Timestamp?> clearedThrough(String chat) {
    _checkAuth();
    return _deletions
        .doc(chat)
        .snapshots(includeMetadataChanges: true)
        .where((d) => !d.metadata.hasPendingWrites)
        .map((d) => d.data()?['through'] as Timestamp?)
        .distinct();
  }
}

// Local-only per-account inbox preferences. No new Firestore fields or writes.
// A read watermark is based on the actual server timestamp of a viewed message.
class ChatInboxPreferences extends ChangeNotifier {
  static final Map<String, ChatInboxPreferences> _accounts = {};
  static Future<Database>? _opening;
  static ChatInboxPreferences forUser(String uid) =>
      _accounts.putIfAbsent(uid, () => ChatInboxPreferences._(uid));

  ChatInboxPreferences._(this.uid);
  final String uid;
  final Map<String, int> _readThrough = {};
  final Set<String> _archived = {};
  Future<void>? _loading;
  bool loaded = false;

  static Future<Database> _database() async {
    final future = _opening ??= _open();
    try {
      return await future;
    } catch (_) {
      if (identical(_opening, future)) _opening = null;
      rethrow;
    }
  }

  static Future<Database> _open() async {
    final path = await getDatabasesPath();
    return openDatabase(
      '$path/lostloop_chat_inbox.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE inbox_flags (uid TEXT NOT NULL, chat_id TEXT NOT NULL, read_through INTEGER NOT NULL DEFAULT 0, archived INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(uid, chat_id))',
        );
      },
    );
  }

  Future<void> load() async {
    if (loaded) return;
    final future = _loading ??= _load();
    try {
      await future;
    } finally {
      if (identical(_loading, future)) _loading = null;
    }
  }

  Future<void> _load() async {
    final db = await _database();
    final rows = await db.query(
      'inbox_flags',
      where: 'uid = ?',
      whereArgs: [uid],
    );
    _readThrough.clear();
    _archived.clear();
    for (final row in rows) {
      final id = row['chat_id'] as String;
      _readThrough[id] = row['read_through'] as int;
      if (row['archived'] == 1) _archived.add(id);
    }
    loaded = true;
    notifyListeners();
  }

  bool isArchived(String id) => _archived.contains(id);
  int readThrough(String id) => _readThrough[id] ?? 0;

  static int timestampMicros(Object? value) => value is Timestamp
      ? value.seconds * 1000000 + value.nanoseconds ~/ 1000
      : 0;

  Future<void> markRead(String id, int timestamp) async {
    if (timestamp <= 0) return;
    await load();
    if (timestamp <= readThrough(id)) return;
    final db = await _database();
    await db.transaction((txn) async {
      await txn.insert('inbox_flags', {
        'uid': uid,
        'chat_id': id,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.rawUpdate(
        'UPDATE inbox_flags SET read_through = MAX(read_through, ?) WHERE uid = ? AND chat_id = ?',
        [timestamp, uid, id],
      );
    });
    if (timestamp > readThrough(id)) {
      _readThrough[id] = timestamp;
      notifyListeners();
    }
  }

  Future<void> setArchived(String id, bool archived) async {
    await load();
    final db = await _database();
    await db.transaction((txn) async {
      await txn.insert('inbox_flags', {
        'uid': uid,
        'chat_id': id,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'inbox_flags',
        {'archived': archived ? 1 : 0},
        where: 'uid = ? AND chat_id = ?',
        whereArgs: [uid, id],
      );
    });
    if (archived) {
      _archived.add(id);
    } else {
      _archived.remove(id);
    }
    notifyListeners();
  }
}
