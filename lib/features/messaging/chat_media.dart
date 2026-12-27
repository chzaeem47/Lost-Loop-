import 'package:semes_project/shared/loop_touch.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:audio_waveforms/audio_waveforms.dart' as waveforms;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'chat_audio.dart';
import 'chat_service.dart';
import 'custom_chat_card.dart';

const _blue = Color(0xff143df4), _ink = Color(0xff122044), _red = Color(0xffd92545);
String _duration(int n) => '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';

class _OnceButton extends StatelessWidget {
  final bool selected;
  final VoidCallback? toggle;
  const _OnceButton(this.selected, this.toggle);
  @override
  Widget build(BuildContext context) => IconButton(
    constraints: const BoxConstraints.tightFor(width: 40, height: 44),
    tooltip: selected ? 'Disable one-time access' : 'Send once',
    enableFeedback: false,
    onPressed: LoopTouch.bind(Cue.select, toggle),
    icon: CustomPaint(
      painter: _OnceRing(selected),
      child: SizedBox.square(
        dimension: 24,
        child: Center(
          child: Text(
            '1',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1,
              color: selected ? Colors.white : _ink,
            ),
          ),
        ),
      ),
    ),
  );
}

class _OnceRing extends CustomPainter {
  final bool on;
  const _OnceRing(this.on);
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(1.6);
    final p = Paint()
      ..color = on ? _blue : _ink
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9;
    if (on) {
      canvas.drawCircle(r.center, r.shortestSide / 2 + 1, p);
      return;
    }
    p.style = PaintingStyle.stroke;
    canvas.drawArc(r, math.pi * .5, math.pi, false, p);
    for (int i = 0; i < 6; i++) {
      canvas.drawArc(r, -math.pi * .5 + math.pi * (i + .4) / 6, math.pi * .065, false, p);
    }
  }

  @override
  bool shouldRepaint(_OnceRing old) => old.on != on;
}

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

class _ChatComposerState extends State<ChatComposer> with WidgetsBindingObserver {
  final recorder = AudioRecorder();
  final clock = Stopwatch();
  final levels = <double>[];
  StreamSubscription<Amplitude>? meter;
  Timer? tick;
  File? file;
  // Only the pointer that started the note can lock, cancel or pause it.
  PointerDownEvent? _contact;
  static const _holdTime = Duration(milliseconds: 260);
  static const _limit = Duration(seconds: 90);
  bool get locked => _contact == null;
  bool get atLimit => clock.elapsed >= _limit;
  bool active = false,
      starting = false,
      paused = false,
      finalized = false,
      once = false,
      busy = false,
      pausePending = false,
      cancelPending = false;
  bool get unavailable => starting || busy;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tick?.cancel();
    clock.stop();
    meter?.cancel();
    if (active || starting) ChatAudio.recording = false;
    _clean();
    super.dispose();
  }

  Future<void> _clean() async {
    try {
      if ((active && !finalized) || starting) await recorder.cancel();
    } catch (_) {}
    try {
      await recorder.dispose();
    } finally {
      await _delete();
    }
  }

  Future<void> _delete() async {
    final path = file;
    file = null;
    try {
      if (path != null && await path.exists()) await path.delete();
    } on FileSystemException catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    _contact = null;
    if (starting) {
      cancelPending = true;
    } else if (active && !finalized) {
      if (busy) {
        pausePending = true;
      } else if (!paused) {
        _pause();
      }
    }
  }

  void _notice(String text) {
    if (!mounted) return;
    // Leave the microphone and the paused note's actions accessible on error.
    final voice = starting || active;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: voice ? SnackBarBehavior.floating : null,
          margin: voice ? EdgeInsets.fromLTRB(12, 0, 12, (context.size?.height ?? 88) + 8) : null,
        ),
      );
  }

  Future<void> _run(Future<void> Function() task, {bool single = false}) async {
    if (unavailable) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (e) {
      debugPrint('Chat action: $e');
      _notice(
        single
            ? 'One-time media could not be sent. Check the service and connection.'
            : e is ArgumentError
            ? e.message.toString()
            : 'Unable to complete the action. Check your permissions and connection.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _text() => _run(() async {
    final text = widget.controller.text;
    if (text.trim().isEmpty) return;
    await widget.service.send(widget.chat, text);
    if (!mounted) return;
    if (widget.controller.text == text) widget.controller.clear();
    widget.onSent();
  });
  void _photo(ImageSource source) => _run(() async {
    FocusScope.of(context).unfocus();
    final pic = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 72,
      requestFullMetadata: false,
    );
    if (pic == null || !mounted) return;
    if (await pic.length() > 768000)
      throw ArgumentError('Choose a smaller image. The limit is 750 KiB.');
    final bytes = await pic.readAsBytes();
    if (!mounted) return;
    var single = false;
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          backgroundColor: const Color(0xfff5f9ff),
          scrollable: true,
          title: const Text('Send photo?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(Icons.looks_one_outlined, color: single ? _blue : _ink),
                title: const Text('View once'),
                value: single,
                onChanged: LoopTouch.value(Cue.select, (v) => refresh(() => single = v)),
              ),
            ],
          ),
          actions: [
            TextButton(
              style: const ButtonStyle(enableFeedback: false),
              onPressed: LoopTouch.bind(Cue.tap, () => Navigator.pop(ctx)),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: const ButtonStyle(enableFeedback: false),
              onPressed: LoopTouch.bind(Cue.send, () => Navigator.pop(ctx, true)),
              child: Text(single ? 'Send once' : 'Send'),
            ),
          ],
        ),
      ),
    );
    if (send != true || !mounted) return;
    try {
      await widget.service.sendMedia(widget.chat, bytes, once: single);
    } catch (_) {
      if (!single) rethrow;
      _notice('View once unavailable. No ordinary photo was sent.');
      return;
    }
    if (mounted) widget.onSent();
  });
  Future<void> _emoji() async {
    final entry = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Wrap(
            children: [
              for (final emoji
                  in '😀 🙂 😄 😂 🥹 😊 😅 😍 🤔 😕 😢 😮 👍 👎 🙏 👋 🫶 ❤️ 💙 🎉 ✅ 📍 🔑 🎒'.split(
                    ' ',
                  ))
                InkWell(
                  enableFeedback: false,
                  onTap: LoopTouch.bind(Cue.select, () => Navigator.pop(c, emoji)),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || entry == null) return;
    final c = widget.controller;
    final sel = c.selection;
    final i = sel.isValid ? sel.start : c.text.length;
    final next = c.text.replaceRange(i, sel.isValid ? sel.end : i, entry);
    if (next.length <= 2000)
      c.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: i + entry.length),
      );
  }

  void _press(PointerDownEvent event) {
    if (unavailable || active || !locked || ChatAudio.recording) return;
    _contact = event;
    // Start on contact. Only the release decides between tap and hold.
    _begin();
  }

  void _move(PointerMoveEvent event) {
    final press = _contact;
    if (press == null || press.pointer != event.pointer) return;
    final delta = event.position - press.position;
    if (delta.dx <= -86) {
      _contact = null;
      if (starting) {
        cancelPending = true;
      } else {
        _discard();
      }
    } else if (delta.dy <= -48) {
      // Detach the finger so lifting it cannot pause this locked take.
      setState(() => _contact = null);
      LoopTouch.play(Cue.select);
    }
  }

  void _release(PointerEvent event) {
    final press = _contact;
    if (press == null || press.pointer != event.pointer) return;
    setState(() => _contact = null);
    if (event is PointerUpEvent && event.timeStamp - press.timeStamp < _holdTime) {
      return; // A quick tap keeps recording hands-free.
    }
    if (starting) {
      // A slow permission check or native start must not lose a held release.
      pausePending = true;
    } else {
      _pause();
    }
  }

  Future<void> _begin() async {
    if (active || unavailable || ChatAudio.recording) return;
    cancelPending = false;
    pausePending = false;
    FocusScope.of(context).unfocus();
    setState(() => starting = true);
    ChatAudio.recording = true;
    LoopTouch.play(Cue.call);
    try {
      await LoopTouch.silence();
      if (!mounted || cancelPending) return;
      await ChatAudio.pause();
      if (!mounted || cancelPending) return;
      if (!await recorder.hasPermission()) {
        _notice('Allow microphone access to record.');
        return;
      }
      if (!mounted || cancelPending) return;
      final dir = await getTemporaryDirectory();
      if (!mounted || cancelPending || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      file = File('${dir.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a');
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 48000,
          sampleRate: 24000,
          numChannels: 1,
        ),
        path: file!.path,
      );
      if (!mounted) return;
      if (cancelPending || ModalRoute.of(context)?.isCurrent != true) {
        await recorder.cancel();
        return;
      }
      levels.clear();
      once = false;
      paused = false;
      finalized = false;
      clock.reset();
      meter = recorder.onAmplitudeChanged(const Duration(milliseconds: 75)).listen((sample) {
        if (!mounted || !active || paused || busy) return;
        final level = sample.current.isFinite
            ? ((sample.current + 56) / 52).clamp(0.0, 1.0).toDouble()
            : 0.0;
        setState(() {
          levels.add(level);
          if (levels.length > 100) levels.removeAt(0);
        });
      }, onError: (Object e) => debugPrint('Meter: $e'));
      active = true;
      _startClock();
    } catch (e) {
      debugPrint('Voice recorder: $e');
      if (mounted && file != null) {
        try {
          await recorder.cancel();
        } catch (_) {}
      }
      _notice('Could not start recording. Check the microphone.');
    } finally {
      if (!active) {
        _contact = null;
        if (mounted) ChatAudio.recording = false;
        await _delete();
      }
      if (mounted) setState(() => starting = false);
    }
    if (mounted && active && pausePending) await _pause();
  }

  void _startClock() {
    clock.start();
    tick?.cancel();
    tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !active || paused || busy) return;
      if (atLimit) {
        _pause();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _pause() async {
    if (unavailable || !active || paused) return;
    _contact = null;
    pausePending = false;
    await _run(() async {
      try {
        await recorder.pause();
      } catch (_) {
        // If native pause is unavailable, keep the stopped file for a decision.
        await _finalizeFile();
      }
      tick?.cancel();
      clock.stop();
      paused = true;
    });
  }

  Future<void> _resume() async {
    if (unavailable || !active || !paused || atLimit || finalized) return;
    pausePending = false;
    await _run(() async {
      await recorder.resume();
      if (!mounted) return;
      paused = false;
      _startClock();
    });
    if (mounted && pausePending) await _pause();
  }

  Future<void> _finalizeFile() async {
    if (finalized) return;
    final path = await recorder.stop();
    if (!mounted) return;
    finalized = true;
    if (path != null) file = File(path);
    await meter?.cancel();
    meter = null;
  }

  Future<void> _clearDraft() async {
    _contact = null;
    tick?.cancel();
    clock.stop();
    active = false;
    paused = false;
    finalized = false;
    once = false;
    if (mounted) ChatAudio.recording = false;
    await meter?.cancel();
    meter = null;
    await _delete();
  }

  Future<void> _discard() async {
    if (unavailable || !active) return;
    _contact = null;
    await _run(() async {
      if (!finalized) await recorder.cancel();
      await _clearDraft();
    });
  }

  // Only the Send button in the paused composer can reach this method.
  Future<void> _sendVoice() async {
    if (unavailable || !active || !paused || _tooShort) return;
    final single = once;
    final seconds = (clock.elapsedMilliseconds / 1000).round().clamp(1, 90).toInt();
    await _run(() async {
      await _finalizeFile();
      if (!mounted) return;
      final bytes = await file!.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _notice('No audio was captured. Delete the note and try again.');
        return;
      }
      // Keep the file on upload failure so Send can retry without re-recording.
      await widget.service.sendMedia(widget.chat, bytes, seconds: seconds, once: single);
      await _clearDraft();
      if (mounted) widget.onSent();
    }, single: single);
  }

  Widget _circle(IconData icon, String label, VoidCallback? action, {bool primary = false}) =>
      Material(
        shape: CircleBorder(
          side: BorderSide(color: primary ? const Color(0xff619aff) : Colors.white),
        ),
        elevation: 2,
        shadowColor: const Color(0x45143df4),
        color: primary ? _blue : Colors.white,
        child: SizedBox.square(
          dimension: 44,
          child: IconButton(
            tooltip: label,
            enableFeedback: false,
            onPressed: LoopTouch.bind(icon == Icons.send_rounded ? Cue.send : Cue.tap, action),
            icon: Icon(icon, color: primary ? Colors.white : _ink, size: 24),
          ),
        ),
      );
  bool get _tooShort => !finalized && clock.elapsedMilliseconds < 600;

  String get _voiceHint {
    if (!locked) return '← Cancel     Release to pause     Lock ↑';
    if (!paused) return 'Recording • Tap pause when done';
    if (atLimit) return '90 seconds reached • Send or delete';
    if (_tooShort) return 'Too short • Tap the mic to continue';
    return once ? 'Paused • Send once or delete' : 'Paused • Send or delete';
  }

  Widget _recording() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(
          _voiceHint,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: _blue, fontWeight: FontWeight.w600),
        ),
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Delete recording',
            constraints: const BoxConstraints.tightFor(width: 38, height: 44),
            padding: EdgeInsets.zero,
            enableFeedback: false,
            onPressed: LoopTouch.bind(Cue.danger, unavailable ? null : _discard),
            icon: const Icon(Icons.delete_outline_rounded, color: _red),
          ),
          Icon(paused ? Icons.pause : Icons.circle, size: 10, color: _red),
          const SizedBox(width: 5),
          Text(
            _duration(clock.elapsed.inSeconds.clamp(0, 90).toInt()),
            style: const TextStyle(fontWeight: FontWeight.w600, color: _ink),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 32,
              child: CustomPaint(painter: _Wave(List.of(levels), paused)),
            ),
          ),
          if (paused && !atLimit && !finalized)
            IconButton(
              tooltip: 'Resume recording',
              constraints: const BoxConstraints.tightFor(width: 40, height: 44),
              padding: EdgeInsets.zero,
              enableFeedback: false,
              onPressed: LoopTouch.bind(Cue.call, unavailable ? null : _resume),
              icon: const Icon(Icons.mic_rounded, color: _red, size: 25),
            ),
          if (paused) _OnceButton(once, unavailable ? null : () => setState(() => once = !once)),
          if (unavailable)
            const SizedBox.square(
              dimension: 44,
              child: Padding(
                padding: EdgeInsets.all(10),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (!paused)
            _circle(Icons.pause_rounded, 'Pause recording', _pause, primary: true)
          else if (!_tooShort)
            _circle(
              Icons.send_rounded,
              once ? 'Send voice message once' : 'Send voice message',
              _sendVoice,
              primary: true,
            )
          else
            const SizedBox.square(
              dimension: 44,
              child: Icon(Icons.send_rounded, color: Colors.blueGrey),
            ),
        ],
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xffeff6ff),
      border: Border(top: BorderSide(color: Colors.white)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 10),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerMove: _move,
        onPointerUp: _release,
        onPointerCancel: _release,
        child: active
            ? _recording()
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _circle(
                    Icons.add_rounded,
                    'Choose photo',
                    unavailable ? null : () => _photo(ImageSource.gallery),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.only(left: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xffcbdcff)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: widget.controller,
                              maxLength: 2000,
                              minLines: 1,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Message',
                                isDense: true,
                                counterText: '',
                                contentPadding: EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Emoji',
                            enableFeedback: false,
                            onPressed: LoopTouch.bind(Cue.tap, unavailable ? null : _emoji),
                            icon: const Icon(Icons.sticky_note_2_outlined, size: 21, color: _ink),
                            constraints: const BoxConstraints.tightFor(width: 39, height: 42),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _circle(
                    Icons.camera_alt_outlined,
                    'Camera',
                    unavailable ? null : () => _photo(ImageSource.camera),
                  ),
                  const SizedBox(width: 6),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: widget.controller,
                    builder: (context, value, _) {
                      if (unavailable)
                        return const SizedBox.square(
                          dimension: 44,
                          child: Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      if (value.text.trim().isNotEmpty)
                        return _circle(Icons.send_rounded, 'Send', _text, primary: true);
                      return Semantics(
                        button: true,
                        label: 'Record a voice message',
                        hint: 'Tap to record, hold and release to pause, or slide up to lock.',
                        onTap: _begin,
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: _press,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xff298cff), _blue],
                              ),
                            ),
                            child: SizedBox.square(
                              dimension: 44,
                              child: Icon(Icons.mic_rounded, color: Colors.white),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
      ),
    ),
  );
}

class _Wave extends CustomPainter {
  final List<double> levels;
  final bool paused;
  const _Wave(this.levels, this.paused);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = paused ? Colors.blueGrey : _blue;
    final n = (size.width / 4.6).floor();
    for (int i = 0; i < n; i++) {
      final j = levels.length - n + i;
      final amp = j < 0 ? 0.0 : levels[j];
      final half = 0.5 + amp * (size.height * .43);
      final x = 2.0 + 4.6 * i;
      canvas.drawLine(Offset(x, size.height / 2 - half), Offset(x, size.height / 2 + half), paint);
    }
  }

  @override
  bool shouldRepaint(_Wave old) => old.levels != levels || old.paused != paused;
}

class MessageBubble extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final ChatService service;
  final bool mine;
  final ChatMessageStatus status;
  const MessageBubble({
    super.key,
    required this.doc,
    required this.service,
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
    final photo = d['kind'] == 'photo' && d['once'] != true;
    final call = d['kind'] == 'call';
    final color = mine || photo ? Colors.white : _ink;
    final footer = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: TextStyle(
            fontSize: 10.5,
            height: 1.12,
            color: mine || photo ? Colors.white70 : Colors.blueGrey,
          ),
        ),
        if (mine && !call) ...[
          const SizedBox(width: 3),
          Icon(
            switch (status) {
              ChatMessageStatus.pending => Icons.schedule,
              ChatMessageStatus.sent => Icons.done,
              _ => Icons.done_all,
            },
            size: 14,
            color: status == ChatMessageStatus.seen ? const Color(0xff73faff) : Colors.white70,
            semanticLabel: status.name,
          ),
        ],
      ],
    );
    const big = Radius.circular(17), small = Radius.circular(4);
    final shape = BorderRadius.only(
      topLeft: big,
      topRight: big,
      bottomLeft: mine ? big : small,
      bottomRight: mine ? small : big,
    );
    final media = _Attachment(doc: doc, service: service, ink: color, mine: mine);
    final missed = call && !mine && d['outcome'] == 'missed';
    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * (photo ? 0.66 : 0.77),
      ),
      clipBehavior: Clip.antiAlias,
      padding: photo ? EdgeInsets.zero : const EdgeInsets.fromLTRB(11, 5, 10, 4),
      decoration: BoxDecoration(
        color: mine ? null : Colors.white,
        gradient: mine
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff1c6dea), _blue],
              )
            : null,
        borderRadius: shape,
        boxShadow: const [BoxShadow(color: Color(0x150540aa), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: photo
          ? Stack(
              children: [
                media,
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(9, 21, 9, 7),
                      alignment: Alignment.bottomRight,
                      child: footer,
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (call)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        missed
                            ? Icons.call_missed_rounded
                            : d['video'] == true
                            ? Icons.videocam_rounded
                            : mine
                            ? Icons.call_made_rounded
                            : Icons.call_received_rounded,
                        color: missed
                            ? _red
                            : mine
                            ? Colors.white
                            : _blue,
                        size: 18,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          mine && d['outcome'] == 'missed'
                              ? 'Unanswered call'
                              : d['text'] as String,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: missed ? _red : color,
                          ),
                        ),
                      ),
                    ],
                  )
                else if (d['kind'] == null)
                  _MessageText(d['text'] as String, color)
                else
                  media,
                const SizedBox(height: 1),
                footer,
              ],
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (mine && photo) _forward(context),
          Flexible(child: bubble),
          if (!mine && photo) _forward(context),
        ],
      ),
    );
  }

  Widget _forward(BuildContext context) => IconButton(
    tooltip: 'Forward photo',
    icon: const CircleAvatar(
      radius: 16,
      backgroundColor: Color(0x300b4abf),
      child: Icon(Icons.forward_rounded, color: _blue, size: 21),
    ),
    enableFeedback: false,
    onPressed: LoopTouch.bind(Cue.tap, () async {
      try {
        final chosen = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: service.inbox(),
              builder: (context, snap) {
                if (snap.hasError) return const Center(child: Text('Unable to load chats'));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final rooms = snap.data!.docs;
                return ListView(
                  shrinkWrap: true,
                  children: [
                    const ListTile(
                      title: Text(
                        'Forward photo to',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    for (final r in rooms)
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: service.profile(r.id, service.otherParticipant(r.data())!),
                        builder: (context, p) => ListTile(
                          leading: ChatCardAvatar(
                            url: p.data?.data()?['photoURL'] as String?,
                            size: 36,
                          ),
                          title: Text(p.data?.data()?['name'] ?? 'LostLoop user'),
                          subtitle: Text(r.data()['listingTitle'] ?? ''),
                          enableFeedback: false,
                          onTap: LoopTouch.bind(Cue.tap, () => Navigator.pop(c, r.id)),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        if (chosen == null || !context.mounted) return;
        final accept = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Forward this photo?'),
            actions: [
              TextButton(
                style: const ButtonStyle(enableFeedback: false),
                onPressed: LoopTouch.bind(Cue.tap, () => Navigator.pop(c)),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: const ButtonStyle(enableFeedback: false),
                onPressed: LoopTouch.bind(Cue.send, () => Navigator.pop(c, true)),
                child: const Text('Forward'),
              ),
            ],
          ),
        );
        if (accept != true) return;
        final snap = await doc.reference.parent.parent!.collection('media').doc(doc.id).get();
        await service.sendMedia(chosen, (snap.data()!['bytes'] as Blob).bytes);
        if (context.mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Photo forwarded')));
      } catch (_) {
        if (context.mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Unable to forward photo')));
      }
    }),
  );
}

class _MessageText extends StatefulWidget {
  final String text;
  final Color color;
  const _MessageText(this.text, this.color);
  @override
  State<_MessageText> createState() => _MessageTextState();
}

class _MessageTextState extends State<_MessageText> {
  bool more = false;
  @override
  Widget build(BuildContext context) {
    final long = widget.text.characters.length > 380;
    final value = long && !more ? widget.text.characters.take(380).toString() : widget.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(value, style: TextStyle(color: widget.color, fontSize: 15, height: 1.23)),
        if (long)
          InkWell(
            enableFeedback: false,
            onTap: LoopTouch.bind(Cue.tap, () => setState(() => more = !more)),
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                more ? 'Show less' : 'Read more',
                style: TextStyle(
                  color: widget.color == Colors.white ? const Color(0xff95f6ff) : _blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Attachment extends StatefulWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final ChatService service;
  final Color ink;
  final bool mine;
  const _Attachment({
    required this.doc,
    required this.service,
    required this.ink,
    required this.mine,
  });
  @override
  State<_Attachment> createState() => _AttachmentState();
}

class _AttachmentState extends State<_Attachment> {
  // The lazy initializer is never evaluated for a one-time attachment.
  late Future<Uint8List> data = load();
  bool fetching = false;
  Future<Uint8List> load() async {
    final ref = widget.doc.reference.parent.parent!.collection('media').doc(widget.doc.id);
    final snap = await ref.get();
    return (snap.data()!['bytes'] as Blob).bytes;
  }

  Future<void> _open(bool voice) async {
    if (fetching || widget.mine || ChatAudio.recording) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(voice ? 'Listen once?' : 'View once?'),
        content: const Text(
          'Opening uses your one access. If the connection drops or you leave, the attachment may be gone.',
        ),
        actions: [
          TextButton(
            style: const ButtonStyle(enableFeedback: false),
            onPressed: LoopTouch.bind(Cue.tap, () => Navigator.pop(c)),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: const ButtonStyle(enableFeedback: false),
            onPressed: LoopTouch.bind(Cue.tap, () => Navigator.pop(c, true)),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true || fetching) return;
    setState(() => fetching = true);
    try {
      final bytes = await widget.service.openOnce(
        widget.doc.reference.parent.parent!.id,
        widget.doc.id,
      );
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
        return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _SingleViewer(bytes: bytes, voice: voice),
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Already opened or unavailable.')));
    } finally {
      if (mounted) setState(() => fetching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doc.data();
    final voice = d['kind'] == 'voice';
    if (d['once'] == true) {
      final opened = d['openedAt'] != null;
      return InkWell(
        enableFeedback: false,
        onTap: LoopTouch.bind(
          Cue.tap,
          widget.mine || opened || fetching ? null : () => _open(voice),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                opened ? Icons.check_circle_outline : Icons.looks_one_outlined,
                color: widget.ink,
                size: 22,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  fetching
                      ? 'Opening…'
                      : opened
                      ? 'Opened'
                      : voice
                      ? 'Listen once'
                      : 'View once',
                  style: TextStyle(fontWeight: FontWeight.w600, color: widget.ink),
                ),
              ),
              const SizedBox(width: 7),
              Icon(voice ? Icons.mic_none : Icons.photo_outlined, color: widget.ink, size: 18),
            ],
          ),
        ),
      );
    }
    return FutureBuilder<Uint8List>(
      future: data,
      builder: (context, snap) {
        if (snap.hasError)
          return TextButton(
            style: const ButtonStyle(enableFeedback: false),
            onPressed: LoopTouch.bind(Cue.tap, () => setState(() => data = load())),
            child: Text('Retry attachment', style: TextStyle(color: widget.ink)),
          );
        if (!snap.hasData)
          return const SizedBox(
            width: 160,
            height: 38,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        final bytes = snap.data!;
        if (voice) return _AudioClip(bytes: bytes, ink: widget.ink, seconds: d['seconds'] as int);
        return GestureDetector(
          onTap: LoopTouch.bind(
            Cue.tap,
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  backgroundColor: Colors.black,
                  appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                  body: Center(child: InteractiveViewer(maxScale: 5, child: Image.memory(bytes))),
                ),
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: Image.memory(
              bytes,
              width: 265,
              fit: BoxFit.cover,
              cacheWidth: 780,
              errorBuilder: (_, __, ___) =>
                  const SizedBox(height: 85, child: Center(child: Text('Photo unavailable'))),
            ),
          ),
        );
      },
    );
  }
}

class _AudioClip extends StatefulWidget {
  final Uint8List bytes;
  final int seconds;
  final Color ink;
  const _AudioClip({required this.bytes, required this.seconds, required this.ink});
  @override
  State<_AudioClip> createState() => _AudioClipState();
}

class _AudioClipState extends State<_AudioClip> {
  final player = AudioPlayer();
  bool playing = false;
  int elapsed = 0;
  int? actualDurationMs;
  List<double> _samples = const [];
  bool _extracting = true;
  // Extract one visible note at a time, avoiding dozens of native decoders.
  static Future<void> _extractionQueue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => playing = s == PlayerState.playing);
    });
    player.onPositionChanged.listen((d) {
      if (mounted) setState(() => elapsed = d.inMilliseconds);
    });
    player.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) {
        setState(() => actualDurationMs = d.inMilliseconds);
      }
    });
    player.onPlayerComplete.listen((_) {
      if (mounted)
        setState(() {
          elapsed = 0;
          playing = false;
        });
    });
    _extractionQueue = _extractionQueue.then((_) => _loadWaveform());
  }

  Future<void> _loadWaveform() async {
    if (!mounted) return;
    Directory? scratch;
    waveforms.WaveformExtractionController? extractor;
    List<double> samples = const [];
    try {
      // The native waveform extractor reads paths. Use an isolated temporary
      // file only for ordinary (not listen-once) voice messages.
      if (!Platform.isAndroid && !Platform.isIOS) return;
      final cache = await getTemporaryDirectory();
      if (!mounted) return;
      scratch = await cache.createTemp('loop_wave_');
      final note = File('${scratch.path}/note.m4a');
      await note.writeAsBytes(widget.bytes, flush: true);
      if (!mounted) return;
      extractor = waveforms.WaveformExtractionController();
      final data = await extractor
          .extractWaveformData(path: note.path, noOfSamples: 64)
          .timeout(const Duration(seconds: 15));

      // Scale the measured envelope, not random decorative bars. Keep silence
      // at zero and preserve the relative magnitude of the measured peaks.
      final finite = data.map((v) => v.isFinite ? v.abs() : 0.0).toList();
      final peak = finite.fold<double>(0, (a, b) => math.max(a, b));
      if (finite.isNotEmpty) {
        samples = peak == 0
            ? List<double>.filled(finite.length, 0)
            : finite.map((v) => (v / peak).clamp(0.0, 1.0).toDouble()).toList();
      }
    } catch (_) {
      // Preserve playback if the waveform decoder cannot handle a file.
      try {
        await extractor?.stopWaveformExtraction().timeout(const Duration(seconds: 3));
      } catch (_) {}
    } finally {
      if (scratch != null) {
        try {
          await scratch.delete(recursive: true);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _samples = samples;
          _extracting = false;
        });
      }
    }
  }

  @override
  void dispose() {
    if (ChatAudio.active == player) ChatAudio.active = null;
    player.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (ChatAudio.recording) return;
    try {
      if (ChatAudio.active != player) {
        await ChatAudio.pause();
        if (!mounted) return;
        ChatAudio.active = player;
      }
      if (playing) {
        await player.pause();
      } else if (player.state == PlayerState.paused) {
        await player.resume();
      } else {
        await player.play(BytesSource(widget.bytes, mimeType: 'audio/mp4'));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to play recording.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = actualDurationMs ?? math.max(1, widget.seconds * 1000);
    final progress = (elapsed / total).clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: 215,
      child: Row(
        children: [
          SizedBox(
            width: 38,
            height: 37,
            child: IconButton(
              constraints: const BoxConstraints.tightFor(width: 38, height: 37),
              padding: EdgeInsets.zero,
              tooltip: playing ? 'Pause' : 'Play',
              enableFeedback: false,
              onPressed: LoopTouch.bind(Cue.select, toggle),
              icon: Icon(
                playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                color: widget.ink,
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Semantics(
              label: _samples.isEmpty
                  ? (_extracting ? 'Loading audio waveform' : 'Playback progress')
                  : 'Voice message amplitude waveform',
              value: '${(progress * 100).round()} percent played',
              child: SizedBox(
                height: 26,
                child: _samples.isEmpty
                    ? Center(
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          value: progress,
                          color: widget.ink,
                          backgroundColor: widget.ink.withValues(alpha: .32),
                        ),
                      )
                    : CustomPaint(painter: _PlaybackWaveform(_samples, progress, widget.ink)),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            _duration(playing || elapsed > 0 ? elapsed ~/ 1000 : widget.seconds),
            style: TextStyle(color: widget.ink, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Paint the extracted amplitude envelope with played/unplayed segments.
class _PlaybackWaveform extends CustomPainter {
  final List<double> samples;
  final double progress;
  final Color ink;
  const _PlaybackWaveform(this.samples, this.progress, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;
    final bars = math.max(1, math.min(samples.length, (size.width / 3.8).floor()));
    final step = size.width / bars;
    final paint = Paint()
      ..strokeWidth = math.min(2.4, step * .66)
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < bars; i++) {
      final start = (i * samples.length / bars).floor();
      final end = math.min(samples.length, ((i + 1) * samples.length / bars).ceil());
      double amplitude = 0;
      for (int j = start; j < end; j++) {
        amplitude = math.max(amplitude, samples[j]);
      }
      final half = 1.0 + amplitude * (size.height * .44 - 1.0);
      final x = (i + .5) * step;
      paint.color = (i + .5) / bars <= progress ? ink : ink.withValues(alpha: .58);
      canvas.drawLine(Offset(x, size.height / 2 - half), Offset(x, size.height / 2 + half), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PlaybackWaveform old) =>
      old.samples != samples || old.progress != progress || old.ink != ink;
}

class _SingleViewer extends StatefulWidget {
  final Uint8List bytes;
  final bool voice;
  const _SingleViewer({required this.bytes, required this.voice});
  @override
  State<_SingleViewer> createState() => _SingleViewerState();
}

class _SingleViewerState extends State<_SingleViewer> with WidgetsBindingObserver {
  AudioPlayer? player;
  bool failed = false, closing = false;
  late final MemoryImage photo = MemoryImage(widget.bytes);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.voice) play();
  }

  Future<void> play() async {
    try {
      await ChatAudio.pause();
      if (!mounted || closing) return;
      final p = player = AudioPlayer();
      ChatAudio.active = p;
      p.onPlayerComplete.listen((_) {
        close();
      });
      await p.play(BytesSource(widget.bytes, mimeType: 'audio/mp4'));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void close() {
    if (!mounted || closing) return;
    closing = true;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) close();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context)?.isCurrent == false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        close();
      });
    }
  }

  @override
  void dispose() {
    closing = true;
    WidgetsBinding.instance.removeObserver(this);
    if (ChatAudio.active == player) ChatAudio.active = null;
    player?.dispose();
    if (!widget.voice) photo.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.voice ? 'Listen once' : 'View once'),
    ),
    body: Center(
      child: widget.voice
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 52),
                const SizedBox(height: 18),
                Text(
                  failed ? 'Playback failed' : 'Playing voice message',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            )
          : InteractiveViewer(
              maxScale: 5,
              child: Image(
                image: photo,
                errorBuilder: (_, __, ___) =>
                    const Text('Image unavailable', style: TextStyle(color: Colors.white)),
              ),
            ),
    ),
  );
}
