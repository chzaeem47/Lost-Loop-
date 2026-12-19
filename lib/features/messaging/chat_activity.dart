import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'chat_service.dart';

typedef ChatData = Map<String, dynamic>;
typedef ChatDoc = QueryDocumentSnapshot<ChatData>;

class ChatCounts {
  final int messages, missed;
  const ChatCounts([this.messages = 0, this.missed = 0]);
  bool get unread => messages + missed > 0;
  static ChatCounts count(Iterable<ChatData> events, String uid) {
    int messages = 0, missed = 0;
    for (final event in events) {
      if (event['senderId'] == uid) continue;
      if (event['kind'] == 'call') {
        if (event['outcome'] == 'missed') missed++;
      } else {
        messages++;
      }
    }
    return ChatCounts(messages, missed);
  }
}

/// One observer per signed-in shell. It starts even when the inbox tab is lazy.
class ChatActivity extends ChangeNotifier {
  final ChatService service;
  final ChatInboxPreferences prefs;
  final _rooms = <String, _RoomActivity>{};
  late final StreamSubscription<QuerySnapshot<ChatData>> _inbox;
  bool _closed = false, localFailed = false;
  final _through = <String, int>{};
  StreamSubscription<QuerySnapshot<ChatData>>? _cleared;
  bool clearsReady = false, clearsFailed = false;
  int clearedAt(String id) => _through[id] ?? 0;
  bool visible(String id, Object? latest) {
    final cut = clearedAt(id);
    return clearsReady &&
        (cut == 0 || ChatInboxPreferences.timestampMicros(latest) > cut);
  }

  void loadClears() {
    _cleared?.cancel();
    clearsFailed = false;
    _cleared = service.clearedChats().listen(
          (snap) {
        if (_closed) return;
        for (final d in snap.docs) {
          if (d.metadata.hasPendingWrites) continue;
          final t = ChatInboxPreferences.timestampMicros(d.data()['through']);
          if (t > clearedAt(d.id)) _through[d.id] = t;
        }
        clearsReady = true;
        clearsFailed = false;
        _refresh();
      },
      onError: (Object e) {
        if (_closed) return;
        clearsFailed = true;
        _error(e);
        _refresh();
      },
    );
  }

  ChatActivity(String uid)
      : service = ChatService(uid),
        prefs = ChatInboxPreferences.forUser(uid) {
    loadClears();
    prefs.addListener(_refresh);
    prefs.load().catchError((Object e) {
      localFailed = true;
      _error(e);
      _refresh();
    });
    _inbox = service.inbox().listen((snap) {
      if (_closed) return;
      final ids = snap.docs.map((d) => d.id).toSet();
      for (final id in _rooms.keys.toList()) {
        if (!ids.contains(id)) _rooms.remove(id)?.close();
      }
      for (final id in ids) {
        _rooms.putIfAbsent(id, () => _RoomActivity(this, id));
      }
      _refresh();
    }, onError: _error);
  }
  void _error(Object e) => debugPrint('Chat activity: $e');
  void _refresh() {
    if (_closed) return;
    for (final room in _rooms.values) {
      room.watchUnread();
    }
    notifyListeners();
  }

  int get total => _rooms.values
      .where((r) => r.counts.unread && !prefs.isArchived(r.id))
      .length;
  ChatCounts counts(String id) => _rooms[id]?.counts ?? const ChatCounts();
  List<ChatDoc> history(String id) => (_rooms[id]?.history ?? const <ChatDoc>[])
      .where((d) => visible(id, d.data()['createdAt']))
      .toList();

  @override
  void dispose() {
    _closed = true;
    prefs.removeListener(_refresh);
    _cleared?.cancel();
    _inbox.cancel();
    for (final r in _rooms.values) {
      r.close();
    }
    super.dispose();
  }
}

class _RoomActivity {
  final ChatActivity activity;
  final String id;
  late final CollectionReference<ChatData> messages;
  late final StreamSubscription<DocumentSnapshot<ChatData>> member;
  late final StreamSubscription<QuerySnapshot<ChatData>> calls;
  StreamSubscription<QuerySnapshot<ChatData>>? events;
  ChatCounts counts = const ChatCounts();
  List<ChatDoc> history = const [];
  int _remote = 0, _watch = -1, _delivered = 0;
  bool _closed = false, _loaded = false;
  _RoomActivity(this.activity, this.id) {
    final service = activity.service;
    messages = FirebaseFirestore.instance
        .collection('conversations')
        .doc(id)
        .collection('messages');
    member = service.profile(id, service.uid).listen((snap) {
      if (_closed) return;
      _loaded = true;
      _remote = ChatInboxPreferences.timestampMicros(snap.data()?['seen']);
      _delivered = ChatInboxPreferences.timestampMicros(
        snap.data()?['delivered'],
      );
      watchUnread();
    }, onError: activity._error);
    calls = messages.where('kind', isEqualTo: 'call').snapshots().listen((
        snap,
        ) {
      if (_closed) return;
      int time(ChatDoc d) =>
          ChatInboxPreferences.timestampMicros(d.data()['createdAt']);
      history = snap.docs.toList()..sort((a, b) => time(b).compareTo(time(a)));
      activity._refresh();
    }, onError: activity._error);
  }
  void watchUnread() {
    if (_closed ||
        !_loaded ||
        !activity.clearsReady ||
        (!activity.prefs.loaded && !activity.localFailed))
      return;
    final read = activity.prefs.readThrough(id);
    final clear = activity.clearedAt(id);
    final local = read > clear ? read : clear;
    final after = local > _remote ? local : _remote;
    if (after == _watch) return;
    _watch = after;
    counts = const ChatCounts();
    events?.cancel();
    events = messages
        .where(
      'createdAt',
      isGreaterThan: Timestamp.fromMicrosecondsSinceEpoch(after),
    )
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      if (_closed || _watch != after) return;
      final svc = activity.service;
      final records = snap.docs.where(
            (d) => d.data()['createdAt'] is Timestamp,
      );
      counts = ChatCounts.count(records.map((d) => d.data()), svc.uid);
      activity._refresh();
      if (snap.metadata.isFromCache) return;
      Timestamp? newest;
      for (final d in records) {
        if (d.data()['senderId'] == svc.uid) continue;
        final t = d.data()['createdAt'] as Timestamp;
        if (newest == null || t.compareTo(newest) > 0) newest = t;
      }
      if (newest != null &&
          ChatInboxPreferences.timestampMicros(newest) > _delivered) {
        _delivered = ChatInboxPreferences.timestampMicros(newest);
        svc.acknowledge(id, newest).catchError(activity._error);
      }
    }, onError: activity._error);
  }

  void close() {
    _closed = true;
    member.cancel();
    calls.cancel();
    events?.cancel();
  }
}
