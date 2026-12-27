import 'dart:async';
import 'dart:io';
import 'package:vibration/vibration.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'loop_tones.dart';
export 'loop_tones.dart' show Cue;

class LoopTouch {
  LoopTouch._();
  static const volume = .60;
  static bool _sound = true, _haptics = true;
  static bool recording = false;
  static int _calls = 0;
  static final _players = <Cue, AudioPlayer>{};
  static final _tokens = <Cue, int>{};
  static File? _preferences;
  static Future<void>? _ready;
  static Future<void> _write = Future.value();
  static bool get _audible => _sound && !recording && _calls == 0;
  static void init() {
    _ready ??= _prepare();
  }

  static Future<void> _prepare() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = _preferences = File('${dir.path}/loop-touch-v1.txt');
      if (await file.exists()) {
        final value = await file.readAsString();
        if (value.length == 2) {
          _sound = value[0] == '1';
          _haptics = value[1] == '1';
        }
      }
    } catch (e) {
      debugPrint('Touch preferences unavailable: $e');
    }
    unawaited(_preload());
  }

  static Future<void> _preload() async {
    try {
      final dir = await getTemporaryDirectory();
      for (final cue in Cue.values) {
        final p = AudioPlayer()..positionUpdater = null;
        try {
          final file = File('${dir.path}/loop-${cue.name}-v2.wav');
          await file.writeAsBytes(cue.wav(), flush: true);
          await p.setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                audioFocus: AndroidAudioFocus.none,
                contentType: AndroidContentType.sonification,
                usageType: AndroidUsageType.assistanceSonification,
              ),
              iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
            ),
          );
          if (Platform.isAndroid) await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setVolume(volume);
          await p.setSourceDeviceFile(file.path);
          _players[cue] = p;
        } catch (e) {
          debugPrint('Could not preload ${cue.name}: $e');
          await p.dispose();
        }
      }
    } catch (e) {
      debugPrint('Tap sounds unavailable: $e');
    }
  }

  static VoidCallback? bind(Cue cue, VoidCallback? action) {
    if (action == null) return null;
    return () {
      play(cue);
      action();
    };
  }

  static ValueChanged<T> value<T>(Cue cue, ValueChanged<T> action) => (v) {
    play(cue);
    action(v);
  };

  static void play(Cue cue) {
    if (_haptics) unawaited(_pulse(cue));
    if (_audible) unawaited(_soundFor(cue));
  }

  static Future<void> _pulse(Cue cue) async {
    if (Platform.isAndroid) {
      try {
        if (cue == Cue.ai && !recording && _calls == 0) {
          await Vibration.vibrate(
            pattern: const [0, 32, 37, 28],
            intensities: const [0, 255, 0, 240],
          );
        } else {
          final duration = switch (cue) {
            Cue.select => 26,
            Cue.tap => 32,
            Cue.nav => 39,
            Cue.send => 34,
            Cue.primary => 48,
            Cue.danger => 58,
            Cue.call => 36,
            Cue.ai => 42,
          };
          await Vibration.vibrate(duration: duration, amplitude: 255);
        }
        return;
      } catch (error) {
        debugPrint('Using platform haptics: $error');
      }
    }
    try {
      switch (cue) {
        case Cue.select:
        case Cue.nav:
          await HapticFeedback.selectionClick();
        case Cue.tap:
        case Cue.send:
          await HapticFeedback.lightImpact();
        case Cue.ai:
          await HapticFeedback.lightImpact();
          await Future<void>.delayed(const Duration(milliseconds: 68));
          if (_haptics && !recording && _calls == 0)
            await HapticFeedback.selectionClick();
        case Cue.primary:
        case Cue.call:
          await HapticFeedback.mediumImpact();
        case Cue.danger:
          await HapticFeedback.heavyImpact();
      }
    } catch (e) {
      debugPrint('Haptics unavailable: $e');
    }
  }

  static Future<void> _soundFor(Cue cue) async {
    final p = _players[cue];
    if (p == null) return;
    final ticket = _tokens[cue] = (_tokens[cue] ?? 0) + 1;
    try {
      if (p.state == PlayerState.playing) {
        await p.stop();
      }
      if (!_audible || ticket != _tokens[cue]) return;
      await p.resume();
      await Future<void>.delayed(Duration(milliseconds: cue.ms + 12));
      if (ticket == _tokens[cue]) await p.stop();
    } catch (e) {
      debugPrint('Tap sound unavailable: $e');
    }
  }

  static void enterCall() {
    _calls++;
    unawaited(silence());
  }

  static void leaveCall() {
    if (_calls > 0) _calls--;
  }

  static Future<void> silence() async {
    await Future.wait(
      _players.entries.map((e) async {
        _tokens[e.key] = (_tokens[e.key] ?? 0) + 1;
        try {
          await e.value.stop();
        } catch (_) {}
      }),
    );
  }

  static void _save() {
    final flags = "${_sound ? 1 : 0}${_haptics ? 1 : 0}";
    _write = _write.then((_) async {
      try {
        await _preferences?.writeAsString(flags, flush: true);
      } catch (e) {
        debugPrint('Unable to save feedback preferences: $e');
      }
    });
  }

  static Future<void> settings(BuildContext context) async {
    init();
    await _ready;
    if (!context.mounted) return;
    const blue = Color(0xff143df4);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xfff5f9ff),
      builder: (_) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, refresh) {
            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Sounds & haptics',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff0a1641),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile(
                      title: const Text('Button sounds'),
                      secondary: const Icon(
                        Icons.volume_up_rounded,
                        color: blue,
                      ),
                      activeThumbColor: blue,
                      value: _sound,
                      onChanged: (v) {
                        refresh(() => _sound = v);
                        _save();
                        if (v) {
                          play(Cue.nav);
                        } else {
                          unawaited(silence());
                        }
                      },
                    ),
                    SwitchListTile(
                      title: const Text('Touch vibration'),
                      secondary: const Icon(
                        Icons.vibration_rounded,
                        color: blue,
                      ),
                      activeThumbColor: blue,
                      value: _haptics,
                      onChanged: (v) {
                        refresh(() => _haptics = v);
                        _save();
                        play(Cue.select);
                      },
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: blue,
                        enableFeedback: false,
                      ),
                      onPressed: _haptics || _sound
                          ? () => play(Cue.primary)
                          : null,
                      icon: const Icon(Icons.touch_app_rounded),
                      label: const Text('Test feedback'),
                    ),
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Button sounds pause during calls and voice recording.',
                        style: TextStyle(color: Color(0xff475673)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Use only on fixed controls. A cancelled press can produce feedback but
/// never triggers the action. Accessibility activation uses the tap fallback.
class PressInk extends StatefulWidget {
  const PressInk({
    super.key,
    required this.cue,
    required this.onTap,
    required this.child,
    this.borderRadius,
    this.customBorder,
    this.splashColor,
    this.highlightColor,
    this.focusColor,
    this.onHighlightChanged,
  });
  final Cue cue;
  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;
  final Color? splashColor, highlightColor, focusColor;
  final ValueChanged<bool>? onHighlightChanged;
  @override
  State<PressInk> createState() => _PressInkState();
}

class _PressInkState extends State<PressInk> {
  int? pointer;
  @override
  Widget build(BuildContext context) {
    final action = widget.onTap;
    return Listener(
      onPointerDown: (e) {
        if (action == null || e.buttons != 1 || pointer != null) return;
        pointer = e.pointer;
        LoopTouch.play(widget.cue);
      },
      onPointerCancel: (e) {
        if (pointer == e.pointer) pointer = null;
      },
      onPointerUp: (e) {
        if (pointer == e.pointer) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (pointer == e.pointer) pointer = null;
          });
        }
      },
      child: InkWell(
        enableFeedback: false,
        onTap: action == null
            ? null
            : () {
                if (pointer == null) LoopTouch.play(widget.cue);
                pointer = null;
                action();
              },
        onTapCancel: () {
          pointer = null;
        },
        borderRadius: widget.borderRadius,
        customBorder: widget.customBorder,
        splashColor: widget.splashColor,
        highlightColor: widget.highlightColor,
        focusColor: widget.focusColor,
        onHighlightChanged: widget.onHighlightChanged,
        child: widget.child,
      ),
    );
  }
}
