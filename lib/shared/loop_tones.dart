import 'dart:math';
import 'dart:typed_data';

/// Original, short, mono PCM tones. No network requests or asset registration.
enum Cue {
  tap(31, 810, 545),
  nav(43, 420, 620),
  select(26, 1170, 930),
  primary(67, 475, 585, 805),
  ai(93, 660, 745, 1109),
  send(48, 515, 1070),
  danger(74, 480, 300, 264),
  call(38, 350, 275);

  const Cue(this.ms, this.startHz, this.endHz, [this.accentHz]);
  final int ms;
  final double startHz, endHz;
  final double? accentHz;

  Uint8List wav() {
    const rate = 24000;
    final count = ms * 24;
    final bytes = ByteData(44 + count * 2);
    void word(int i, int x) => bytes.setUint16(i, x, Endian.little);
    void dword(int i, int x) => bytes.setUint32(i, x, Endian.little);
    void tag(int i, String s) =>
        bytes.buffer.asUint8List().setAll(i, s.codeUnits);
    tag(0, 'RIFF');
    dword(4, bytes.lengthInBytes - 8);
    tag(8, 'WAVEfmt ');
    dword(16, 16);
    word(20, 1);
    word(22, 1);
    dword(24, rate);
    dword(28, rate * 2);
    word(32, 2);
    word(34, 16);
    tag(36, 'data');
    dword(40, count * 2);
    double note(double t, double hz, double slope, double decay) {
      if (t <= 0) return 0;
      final phase = 2 * pi * t * (hz + slope * t / 2);
      return (1 - exp(-t * 1050)) *
          exp(-decay * t) *
          (sin(phase) + .09 * sin(phase * 2));
    }

    for (var i = 0; i < count; i++) {
      final t = i / rate;
      final duration = ms / 1000;
      var sample = note(t, startHz, (endHz - startHz) / duration, 4 / duration);
      if (accentHz != null) {
        sample += .68 * note(t - duration * .34, accentHz!, 0, 4.5 / duration);
      }
      final fade = min(1.0, (count - 1 - i) / 150);
      bytes.setInt16(
        44 + 2 * i,
        (sample * fade * 15600).round(),
        Endian.little,
      );
    }
    return bytes.buffer.asUint8List();
  }
}
