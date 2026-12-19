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
Future<void> _end(DocumentReference<_Map> ref) async {
  try {
    await ref.delete();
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
  if (ChatAudio.recording) {
    if (invite != null) await _end(invite.reference);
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
  _busy = true;
  try {
    try {
      await ChatAudio.pause();
    } catch (_) {}
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _Call(
          ref: invite?.reference ?? _calls.doc(),
          uid: uid,
          peer: peer,
          name: name,
          chat: chat,
          video: video,
          offer: invite?.data()?['offer'] as String?,
        ),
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
        _end(doc.reference);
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
  Timer? timeout, elapsed, disconnect;
  late String name = widget.name;
  bool get incoming => widget.offer != null;
  late bool waiting = incoming;
  late bool speaker = widget.video;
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
        leave('Call ended');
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
        await widget.ref.update({'state': 'accepted', 'answer': sdp});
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

  void leave([String? message, bool remove = true]) {
    if (finished) return;
    finished = true;
    if (remove) _end(widget.ref);
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (message != null)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    if (route != null && route.isActive)
      Navigator.of(context).removeRoute(route);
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
    if (!finished) _end(widget.ref);
    finished = true;
    auth?.cancel();
    sub?.cancel();
    timeout?.cancel();
    disconnect?.cancel();
    elapsed?.cancel();
    release();
    super.dispose();
  }

  Widget button(
    String title,
    IconData icon,
    VoidCallback action, [
    Color color = Colors.white24,
  ]) => IconButton.filled(
    tooltip: title,
    style: IconButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      minimumSize: const Size(52, 52),
    ),
    onPressed: action,
    icon: Icon(icon),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF091B63),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF143DF4), Color(0xFF08143F)],
            ),
          ),
        ),
        if (ready && connected)
          RTCVideoView(
            remote,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          ),
        SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 20),
              if (!connected || !widget.video) const Spacer(),
              if (!connected || !widget.video)
                const CircleAvatar(
                  radius: 45,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.person_outline,
                    size: 53,
                    color: Colors.white,
                  ),
                ),
              const SizedBox(height: 14),
              StreamBuilder<DocumentSnapshot<_Map>>(
                stream: profile,
                builder: (c, s) {
                  final n = s.data?.data()?['name']?.toString().trim() ?? '';
                  return Text(
                    n.isEmpty ? name : n,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(blurRadius: 5)],
                    ),
                  );
                },
              ),
              Text(
                connected
                    ? '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'
                    : '$label ${widget.video ? "video" : "voice"} call',
                style: const TextStyle(
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 4)],
                ),
              ),
              const Spacer(),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (waiting)
                    button('Answer', Icons.call, connect, Colors.green),
                  if (media != null) ...[
                    button(
                      muted ? 'Unmute' : 'Mute',
                      muted ? Icons.mic_off : Icons.mic,
                      () {
                        setState(() => muted = !muted);
                        for (final t in media!.getAudioTracks()) {
                          t.enabled = !muted;
                        }
                      },
                    ),
                    button(
                      'Speaker',
                      speaker ? Icons.volume_up : Icons.hearing,
                      () async {
                        await Helper.setSpeakerphoneOn(!speaker);
                        if (mounted) setState(() => speaker = !speaker);
                      },
                    ),
                    if (widget.video)
                      button(
                        'Toggle camera',
                        camera ? Icons.videocam : Icons.videocam_off,
                        () {
                          setState(() => camera = !camera);
                          for (final t in media!.getVideoTracks()) {
                            t.enabled = camera;
                          }
                        },
                      ),
                    if (widget.video)
                      button(
                        'Switch camera',
                        Icons.cameraswitch,
                        () =>
                            Helper.switchCamera(media!.getVideoTracks().first),
                      ),
                  ],
                  button(
                    waiting ? 'Decline' : 'End call',
                    Icons.call_end,
                    () => leave(),
                    Colors.red,
                  ),
                ],
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
        if (ready && media != null && camera)
          Positioned(
            right: 16,
            top: MediaQuery.paddingOf(context).top + 94,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 92,
                height: 130,
                child: RTCVideoView(
                  local,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
