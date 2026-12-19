import 'chat_audio.dart';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'chat_service.dart';
import 'custom_chat_card.dart';

const _blue = Color(0xFF143DF4);
String _duration(int n) => '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';

class ChatComposer extends StatefulWidget {
  final String chat;
  final ChatService service;
  final TextEditingController controller;
  final VoidCallback onSent;
  const ChatComposer({
    super.key,
    required this.chat,
    required this.service,
    required this.controller,
    required this.onSent,
  });
  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer>
    with WidgetsBindingObserver {
  final recorder = AudioRecorder();
  final clock = Stopwatch();
  Timer? timer;
  bool busy = false, recording = false;
  File? temp;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && recording && !busy) finish(false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    if (recording) ChatAudio.recording = false;
    cleanup();
    super.dispose();
  }

  Future<void> cleanup() async {
    try {
      if (recording) await recorder.cancel();
    } catch (_) {}
    await recorder.dispose();
    await removeFile();
  }

  Future<void> removeFile() async {
    final f = temp;
    temp = null;
    try {
      if (f != null && await f.exists()) await f.delete();
    } on FileSystemException catch (_) {}
  }

  void notice(String s) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('Chat action failed: $e');
      notice(
        e is ArgumentError
            ? e.message.toString()
            : 'Could not complete this action. Check permissions and connection.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void sendText() => run(() async {
    final value = widget.controller.text;
    if (value.trim().isEmpty) return;
    await widget.service.send(widget.chat, value);
    if (mounted) {
      if (widget.controller.text == value) widget.controller.clear();
      widget.onSent();
    }
  });
  void photo(ImageSource source) => run(() async {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 72,
      requestFullMetadata: false,
    );
    if (image == null || !mounted) return;
    if (await image.length() > 768000)
      throw ArgumentError('Choose a smaller photo (750 KiB maximum).');
    final data = await image.readAsBytes();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send photo?'),
        content: Image.memory(data, fit: BoxFit.contain),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.service.sendMedia(widget.chat, data);
    if (mounted) widget.onSent();
  });
  void record() => run(() async {
    ChatAudio.recording = true;
    try {
      await ChatAudio.pause();
      if (!await recorder.hasPermission()) {
        notice('Allow microphone access to record a voice message.');
        return;
      }
      final dir = await getTemporaryDirectory();
      if (!mounted) return;
      temp = File(
        '${dir.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a',
      );
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 48000,
          sampleRate: 24000,
          numChannels: 1,
        ),
        path: temp!.path,
      );
      if (!mounted) return;
      clock
        ..reset()
        ..start();
      setState(() => recording = true);
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (clock.elapsed.inSeconds >= 90) {
          finish(false, limit: true);
        } else if (mounted) {
          setState(() {});
        }
      });
    } finally {
      if (!recording) ChatAudio.recording = false;
    }
  });
  void finish(bool send, {bool limit = false}) => run(() async {
    timer?.cancel();
    clock.stop();
    final n = clock.elapsed.inSeconds.clamp(1, 90).toInt();
    try {
      final path = await recorder.stop();
      if (!mounted || path == null || (!send && !limit)) return;
      if (clock.elapsedMilliseconds < 600) {
        notice('Record a longer message.');
        return;
      }
      final bytes = await File(path).readAsBytes();
      if (!mounted) return;
      if (limit) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('90 second limit reached'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Discard'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Send'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
      await widget.service.sendMedia(widget.chat, bytes, seconds: n);
      if (mounted) widget.onSent();
    } finally {
      ChatAudio.recording = false;
      recording = false;
      await removeFile();
    }
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Material(
            color: Colors.white,
            elevation: 2,
            shadowColor: Colors.blue.shade100,
            borderRadius: BorderRadius.circular(25),
            child: Row(
              children: recording
                  ? [
                      IconButton(
                        tooltip: 'Discard',
                        onPressed: busy ? null : () => finish(false),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Recording   ${_duration(clock.elapsed.inSeconds)}',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    ]
                  : [
                      IconButton(
                        tooltip: 'Gallery',
                        icon: const Icon(Icons.image_outlined, color: _blue),
                        onPressed: busy
                            ? null
                            : () => photo(ImageSource.gallery),
                      ),
                      Expanded(
                        child: TextField(
                          controller: widget.controller,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 2000,
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText: 'Message',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Take photo',
                        icon: const Icon(
                          Icons.camera_alt_outlined,
                          color: _blue,
                        ),
                        onPressed: busy
                            ? null
                            : () => photo(ImageSource.camera),
                      ),
                    ],
            ),
          ),
        ),
        const SizedBox(width: 7),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.controller,
          builder: (context, value, _) {
            final mic = !recording && value.text.trim().isEmpty;
            return DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF358FFF), _blue],
                ),
              ),
              child: IconButton(
                tooltip: mic ? 'Record voice message' : 'Send',
                color: Colors.white,
                onPressed: busy
                    ? null
                    : recording
                    ? () => finish(true)
                    : mic
                    ? record
                    : sendText,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 19,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Icon(mic ? Icons.mic_rounded : Icons.send_rounded),
              ),
            );
          },
        ),
      ],
    ),
  );
}

class MessageBubble extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final bool mine;
  final ChatMessageStatus status;
  const MessageBubble({
    super.key,
    required this.doc,
    required this.mine,
    required this.status,
  });
  @override
  Widget build(BuildContext context) {
    final d = doc.data();
    final stamp = d['createdAt'];
    final time = stamp is Timestamp
        ? MaterialLocalizations.of(
            context,
          ).formatTimeOfDay(TimeOfDay.fromDateTime(stamp.toDate().toLocal()))
        : '';
    final ink = mine ? Colors.white : const Color(0xFF10143D);
    const big = Radius.circular(20), small = Radius.circular(5);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .77,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(13, 9, 12, 7),
        decoration: BoxDecoration(
          color: mine ? null : Colors.white,
          gradient: mine
              ? const LinearGradient(
                  colors: [Color(0xFF146DEF), _blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          borderRadius: BorderRadius.only(
            topLeft: big,
            topRight: big,
            bottomLeft: mine ? big : small,
            bottomRight: mine ? small : big,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140E4FBD),
              blurRadius: 7,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (d['kind'] == null)
              Text(
                d['text'] as String,
                style: TextStyle(fontSize: 16, color: ink, height: 1.3),
              )
            else
              _Attachment(doc: doc, ink: ink),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: mine ? Colors.white70 : Colors.blueGrey,
                  ),
                ),
                if (mine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    switch (status) {
                      ChatMessageStatus.pending => Icons.schedule,
                      ChatMessageStatus.sent => Icons.done,
                      _ => Icons.done_all,
                    },
                    size: 16,
                    color: status == ChatMessageStatus.seen
                        ? const Color(0xFF65F3FF)
                        : Colors.white70,
                    semanticLabel: status.name,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Attachment extends StatefulWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final Color ink;
  const _Attachment({required this.doc, required this.ink});
  @override
  State<_Attachment> createState() => _AttachmentState();
}

class _AttachmentState extends State<_Attachment> {
  late Future<Uint8List> data = load();
  AudioPlayer? player;
  bool playing = false;
  int elapsed = 0;
  Future<Uint8List> load() async {
    final ref = widget.doc.reference.parent.parent!
        .collection('media')
        .doc(widget.doc.id);
    final snap = await ref.get();
    return (snap.data()!['bytes'] as Blob).bytes;
  }

  @override
  void dispose() {
    if (ChatAudio.active == player) ChatAudio.active = null;
    player?.dispose();
    super.dispose();
  }

  Future<void> toggle(Uint8List bytes) async {
    try {
      if (player == null) {
        final p = player = AudioPlayer();
        p.onPlayerStateChanged.listen((s) {
          if (mounted) setState(() => playing = s == PlayerState.playing);
        });
        p.onPositionChanged.listen((d) {
          if (mounted) setState(() => elapsed = d.inSeconds);
        });
        p.onPlayerComplete.listen((_) {
          if (mounted) setState(() => elapsed = 0);
        });
      }
      final p = player!;
      if (ChatAudio.recording) return;
      if (ChatAudio.active != p) {
        await ChatAudio.pause();
        if (!mounted) return;
        ChatAudio.active = p;
      }
      if (playing) {
        await p.pause();
      } else if (p.state == PlayerState.paused) {
        await p.resume();
      } else {
        await p.play(BytesSource(bytes, mimeType: 'audio/mp4'));
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to play recording.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: data,
    builder: (context, snap) {
      if (snap.hasError)
        return TextButton(
          onPressed: () => setState(() => data = load()),
          child: Text('Retry attachment', style: TextStyle(color: widget.ink)),
        );
      if (!snap.hasData)
        return const SizedBox.square(
          dimension: 26,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      final bytes = snap.data!;
      final d = widget.doc.data();
      if (d['kind'] == 'photo')
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                ),
                body: Center(
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Image.memory(bytes),
                  ),
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image.memory(
              bytes,
              width: 220,
              height: 180,
              fit: BoxFit.cover,
              cacheWidth: 600,
              errorBuilder: (_, __, ___) => Text(
                'Image unavailable',
                style: TextStyle(color: widget.ink),
              ),
            ),
          ),
        );
      final n = d['seconds'] as int;
      return SizedBox(
        width: 210,
        child: Row(
          children: [
            IconButton(
              tooltip: playing ? 'Pause' : 'Play',
              onPressed: () => toggle(bytes),
              icon: Icon(
                playing ? Icons.pause_circle : Icons.play_circle,
                color: widget.ink,
                size: 30,
              ),
            ),
            Expanded(
              child: LinearProgressIndicator(
                value: (elapsed / n).clamp(0.0, 1.0).toDouble(),
                color: widget.ink,
                backgroundColor: widget.ink.withValues(alpha: .25),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _duration(playing ? elapsed : n),
              style: TextStyle(color: widget.ink),
            ),
          ],
        ),
      );
    },
  );
}
