import 'chat_screen.dart' show ChatRoom;

import 'call_layout.dart';

import 'chat_audio.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'chat_service.dart';

typedef _Map = Map<String, dynamic>;
final _calls = FirebaseFirestore.instance.collection('calls');
bool _busy = false;
// Each call gets exactly one timeline entry. Transactions resolve racing
// answers, timeouts and cancellation from separate devices.
Future<void> _settle(
    DocumentReference<_Map> ref, {
      String? answer,
      bool decline = false,
      bool unansweredOnly = false,
    }) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  await ref.firestore.runTransaction((tx) async {
    final snap = await tx.get(ref);
    final d = snap.data();
    if (d == null || d['state'] != 'ringing') {
      if (answer != null) throw StateError('Call already handled');
      if (d != null && !unansweredOnly) tx.delete(ref);
      return;
    }
    // A block can arrive while the offer is ringing. Clear it quietly,
    // without adding an unread missed-call event after a block.
    final caller = d['caller'] as String, callee = d['callee'] as String;
    final users = ref.firestore.collection('users');
    final from = await tx.get(
      users.doc(caller).collection('blocked').doc(callee),
    );
    final to = await tx.get(
      users.doc(callee).collection('blocked').doc(caller),
    );
    if (from.exists || to.exists) {
      if (answer != null) throw StateError('Call unavailable');
      tx.delete(ref);
      return;
    }
    final outcome = answer != null
        ? 'answered'
        : decline && d['callee'] == uid
        ? 'declined'
        : 'missed';
    final record = ref.firestore
        .collection('conversations')
        .doc(d['chat'] as String)
        .collection('messages')
        .doc(ref.id);
    tx.set(record, {
      'kind': 'call',
      'outcome': outcome,
      'video': d['video'],
      'senderId': d['caller'],
      'text': outcome == 'missed'
          ? 'Missed call'
          : outcome == 'declined'
          ? 'Declined call'
          : d['video'] == true
          ? 'Video call'
          : 'Voice call',
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (answer != null) {
      tx.update(ref, {'state': 'accepted', 'answer': answer});
    } else {
      tx.delete(ref);
    }
  });
}

Future<void> _end(
    DocumentReference<_Map> ref, {
      bool decline = false,
      bool unansweredOnly = false,
    }) async {
  try {
    await _settle(ref, decline: decline, unansweredOnly: unansweredOnly);
  } catch (e) {
    debugPrint('Call cleanup: $e');
  }
}

Future<void> startLoopCall(
    BuildContext context,
    String chat,
    String peer,
    String name,
    bool video, {
      DocumentSnapshot<_Map>? invite,
    }) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (_busy || uid == null) return;
  _busy = true;
  try {
    final access = await ChatService(
      uid,
    ).checkAccess(peer).timeout(const Duration(seconds: 10));
    if (!access.allowed) {
      if (invite != null) {
        await _end(invite.reference, unansweredOnly: true);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              access.mine
                  ? 'Unblock this account to call.'
                  : 'Calls are unavailable.',
            ),
          ),
        );
      }
      return;
    }
    if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid)
      return;
    if (ChatAudio.recording) {
      if (invite != null) await _end(invite.reference, unansweredOnly: true);
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              invite == null
                  ? 'Finish your voice note first.'
                  : 'Missed call while recording a voice note.',
            ),
          ),
        );
      return;
    }
    try {
      await ChatAudio.pause();
    } catch (_) {}
    if (!context.mounted) return;
    final callRef = invite?.reference ?? _calls.doc();
    final response = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _Call(
          ref: callRef,
          uid: uid,
          peer: peer,
          name: name,
          chat: chat,
          video: video,
          offer: invite?.data()?['offer'] as String?,
        ),
      ),
    );
    if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid)
      return;
    void openChat() {
      if (context.mounted &&
          context.findAncestorWidgetOfExactType<ChatRoom>() != null)
        return;
      if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid)
        return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoom(
            service: ChatService(uid),
            title: name,
            conversationId: chat,
            otherUserId: peer,
          ),
        ),
      );
    }

    if (response == 'message') openChat();
    if (response == 'remind') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reminder in 10 minutes while LostLoop stays open.'),
        ),
      );
      Timer(const Duration(minutes: 10), () {
        if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid)
          return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Remember to return your call.'),
            duration: const Duration(seconds: 15),
            action: SnackBarAction(label: 'Chat', onPressed: openChat),
          ),
        );
      });
    }
  } catch (e) {
    debugPrint('Call access: $e');
    if (context.mounted && invite == null)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to start a call. Check your connection.'),
        ),
      );
  } finally {
    _busy = false;
  }
}

/// Mounted once by the authenticated shell, including before the inbox opens.
class ChatSession extends StatefulWidget {
  final Widget child;
  const ChatSession({super.key, required this.child});
  @override
  State<ChatSession> createState() => _ChatSessionState();
}

class _ChatSessionState extends State<ChatSession> with WidgetsBindingObserver {
  final subscriptions = <StreamSubscription<dynamic>>[];
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final db = FirebaseFirestore.instance;
  final names = <String, String>{};
  Set<String> rooms = {};
  _Map? identity;
  List<QueryDocumentSnapshot<_Map>> pending = [];
  final handled = <String>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    subscriptions.add(
      db.collection('users').doc(uid).snapshots().listen((doc) {
        final d = doc.data();
        if (d == null) return;
        final next = {
          'name': d['name']?.toString() ?? '',
          'photoURL': d['photoURL']?.toString() ?? '',
        };
        if (identity?['name'] == next['name'] &&
            identity?['photoURL'] == next['photoURL'])
          return;
        identity = next;
        names.clear();
        sync();
      }, onError: logError),
    );
    subscriptions.add(
      ChatService(uid).inbox().listen((snap) {
        rooms = snap.docs.map((d) => d.id).toSet();
        sync();
      }, onError: logError),
    );
    subscriptions.add(
      _calls
          .where('callee', isEqualTo: uid)
          .where('state', isEqualTo: 'ringing')
          .snapshots(includeMetadataChanges: true)
          .listen((snap) {
        if (snap.metadata.isFromCache) return;
        pending = snap.docs;
        check();
      }, onError: logError),
    );
  }

  void logError(Object e) => debugPrint('Chat session: $e');
  void sync() {
    final info = identity;
    if (info == null) return;
    for (final id in rooms) {
      if (names.containsKey(id)) continue;
      names[id] = id;
      db
          .collection('conversations')
          .doc(id)
          .collection('members')
          .doc(uid)
          .set(info, SetOptions(merge: true))
          .catchError((Object e) {
        names.remove(id);
        logError(e);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  void check() {
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    for (final doc in pending) {
      if (!handled.add(doc.id)) continue;
      final d = doc.data();
      final stamp = d['createdAt'];
      if (stamp is! Timestamp ||
          DateTime.now().difference(stamp.toDate()).inSeconds >= 45 ||
          _busy) {
        _end(doc.reference, unansweredOnly: true);
        continue;
      }
      startLoopCall(
        context,
        d['chat'],
        d['caller'],
        'LostLoop user',
        d['video'],
        invite: doc,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final sub in subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Call extends StatefulWidget {
  final DocumentReference<_Map> ref;
  final String uid, peer, name, chat;
  final bool video;
  final String? offer;
  const _Call({
    required this.ref,
    required this.uid,
    required this.peer,
    required this.name,
    required this.chat,
    required this.video,
    this.offer,
  });
  @override
  State<_Call> createState() => _CallState();
}

class _CallState extends State<_Call> with WidgetsBindingObserver {
  final local = RTCVideoRenderer(), remote = RTCVideoRenderer();
  RTCPeerConnection? pc;
  MediaStream? media;
  StreamSubscription<DocumentSnapshot<_Map>>? sub;
  StreamSubscription<User?>? auth;
  StreamSubscription<ChatAccess>? access;
  bool flipping = false, switchingOutput = false, frontCamera = true;
  Timer? timeout, elapsed, disconnect;
  late String name = widget.name;
  bool get incoming => widget.offer != null;
  late bool waiting = incoming;
  late bool speaker = widget.video;
  bool acceptedHere = false;
  bool connected = false,
      muted = false,
      camera = true,
      finished = false,
      answered = false,
      ready = false;
  int seconds = 0;
  late String label = incoming ? 'Incoming' : 'Calling';
  late final profile = ChatService(
    widget.uid,
  ).profile(widget.chat, widget.peer);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    auth = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u?.uid != widget.uid) leave();
    });
    access = ChatService(widget.uid)
        .watchAccess(widget.peer)
        .listen(
          (pair) {
        if (!pair.allowed && mounted && !finished) leave('Call ended');
      },
      onError: (Object e) {
        if (mounted && !finished) leave('Call unavailable.');
      },
    );
    arm(50);
    if (incoming) {
      watch();
    } else {
      connect();
    }
  }

  void arm(int n) {
    timeout?.cancel();
    timeout = Timer(
      Duration(seconds: n),
          () => leave('No connection. Try again.'),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) leave();
  }

  void watch() {
    sub = widget.ref.snapshots(includeMetadataChanges: true).listen((
        doc,
        ) async {
      if (!mounted || finished || doc.metadata.isFromCache) return;
      final d = doc.data();
      if (d == null) {
        leave('Call ended', false);
        return;
      }
      if (incoming && waiting && d['state'] == 'accepted') {
        leave(null, false);
        return;
      }
      if (!incoming && d['answer'] is String && !answered) {
        answered = true;
        arm(25);
        setState(() => label = 'Connecting');
        try {
          await pc!.setRemoteDescription(
            RTCSessionDescription(d['answer'], 'answer'),
          );
        } catch (_) {
          leave('Could not connect.');
        }
      }
    }, onError: (Object e) => leave('Unable to reach call service.'));
  }

  Future<void> connect() async {
    if (finished) return;
    if (incoming)
      setState(() {
        waiting = false;
        label = 'Connecting';
      });
    try {
      if (widget.video) {
        await local.initialize();
        await remote.initialize();
        if (finished) {
          await local.dispose();
          await remote.dispose();
          return;
        }
        ready = true;
      }
      if (finished) return;
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': widget.video ? {'facingMode': 'user'} : false,
      });
      if (finished) {
        for (final t in stream.getTracks()) {
          await t.stop();
        }
        await stream.dispose();
        return;
      }
      media = stream;
      if (widget.video) local.srcObject = stream;
      setState(() {});
      final conn = await createPeerConnection({
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          // Add short-lived TURN credentials from your authenticated backend here.
        ],
      });
      if (finished) {
        await conn.close();
        await conn.dispose();
        return;
      }
      pc = conn;
      conn.onTrack = (ev) {
        if (!finished && widget.video && ev.streams.isNotEmpty)
          remote.srcObject = ev.streams.first;
      };
      conn.onConnectionState = (state) {
        if (finished) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          timeout?.cancel();
          disconnect?.cancel();
          setState(() => connected = true);
          elapsed ??= Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() => seconds++);
          });
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          leave('Call connection failed.');
        } else if (state ==
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          disconnect?.cancel();
          disconnect = Timer(
            const Duration(seconds: 8),
                () => leave('Connection lost.'),
          );
        }
      };
      for (final t in stream.getTracks()) {
        await conn.addTrack(t, stream);
      }
      await Helper.setSpeakerphoneOn(speaker);
      if (incoming)
        await conn.setRemoteDescription(
          RTCSessionDescription(widget.offer, 'offer'),
        );
      final ice = Completer<void>();
      conn.onIceGatheringState = (s) {
        if (s == RTCIceGatheringState.RTCIceGatheringStateComplete &&
            !ice.isCompleted)
          ice.complete();
      };
      final desc = incoming
          ? await conn.createAnswer()
          : await conn.createOffer();
      await conn.setLocalDescription(desc);
      await ice.future.timeout(const Duration(seconds: 7), onTimeout: () {});
      if (finished) return;
      final sdp = (await conn.getLocalDescription())?.sdp;
      if (sdp == null || !sdp.contains('a=candidate:'))
        throw StateError('No network candidate');
      if (finished) return;
      if (incoming) {
        await _settle(widget.ref, answer: sdp);
        acceptedHere = true;
        if (finished) await _end(widget.ref);
      } else {
        await widget.ref.set({
          'caller': widget.uid,
          'callee': widget.peer,
          'video': widget.video,
          'chat': widget.chat,
          'offer': sdp,
          'createdAt': FieldValue.serverTimestamp(),
          'state': 'ringing',
        });
        if (finished) {
          await _end(widget.ref);
          return;
        }
        watch();
        arm(45);
      }
    } catch (e) {
      debugPrint('Call setup error: $e');
      leave('Call failed. Check microphone, camera and network.');
    }
  }

  void leave([String? message, bool remove = true, String? action]) {
    if (finished) return;
    finished = true;
    if (remove)
      _end(
        widget.ref,
        decline: action != null,
        unansweredOnly: incoming && !acceptedHere,
      );
    if (!mounted) return;
    final route = ModalRoute.of<String>(context);
    if (message != null)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    if (route != null && route.isActive)
      Navigator.of(context).removeRoute(route, action);
  }

  Future<void> release() async {
    for (final t in media?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await pc?.close();
    await pc?.dispose();
    await media?.dispose();
    if (ready) {
      await local.dispose();
      await remote.dispose();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!finished) _end(widget.ref, unansweredOnly: incoming && !acceptedHere);
    finished = true;
    access?.cancel();
    auth?.cancel();
    sub?.cancel();
    timeout?.cancel();
    disconnect?.cancel();
    elapsed?.cancel();
    release();
    super.dispose();
  }

  void _mute() {
    if (finished || media == null) return;
    setState(() => muted = !muted);
    for (final t in media!.getAudioTracks()) {
      t.enabled = !muted;
    }
  }

  void _camera() {
    if (finished || media == null || !widget.video) return;
    setState(() => camera = !camera);
    for (final t in media!.getVideoTracks()) {
      t.enabled = camera;
    }
  }

  Future<void> _speaker() async {
    if (finished || switchingOutput) return;
    switchingOutput = true;
    try {
      final next = !speaker;
      await Helper.setSpeakerphoneOn(next);
      if (mounted && !finished) setState(() => speaker = next);
    } catch (_) {
      _notice('Could not switch audio output.');
    } finally {
      switchingOutput = false;
    }
  }

  Future<void> _flip() async {
    if (finished || flipping || !camera || media == null) return;
    final tracks = media!.getVideoTracks();
    if (tracks.isEmpty) return;
    flipping = true;
    try {
      final front = await Helper.switchCamera(tracks.first);
      if (mounted && !finished) setState(() => frontCamera = front);
    } catch (_) {
      _notice('Unable to switch camera.');
    } finally {
      flipping = false;
    }
  }

  void _notice(String text) {
    if (mounted && !finished)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<_Map>>(
    stream: profile,
    builder: (context, snap) {
      final p = snap.data?.data();
      final n = p?['name']?.toString().trim() ?? '';
      final time =
          '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
      final status = waiting
          ? (widget.video ? 'Incoming video call' : 'Incoming voice call')
          : connected
          ? time
          : '$label…';
      final audioReady = media != null && !finished;
      final videoReady = audioReady && widget.video && ready;
      return LoopCallLayout(
        name: n.isEmpty ? name : n,
        status: status,
        photo: p?['photoURL']?.toString().trim() ?? '',
        incoming: waiting,
        video: widget.video,
        camera: camera,
        speaker: speaker,
        muted: muted,
        onEnd: () => leave(null, true, waiting ? 'decline' : null),
        onMessage: () => leave(null, true, 'message'),
        onRemind: () => leave(null, true, 'remind'),
        onAccept: () {
          if (waiting && !finished) connect();
        },
        onMute: audioReady ? _mute : null,
        onSpeaker: audioReady ? _speaker : null,
        onCamera: videoReady ? _camera : null,
        onFlip: videoReady && camera ? _flip : null,
        remoteView: connected && videoReady
            ? RTCVideoView(
          remote,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        )
            : null,
        selfView: videoReady && camera
            ? RTCVideoView(
          local,
          mirror: frontCamera,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        )
            : null,
      );
    },
  );
}
