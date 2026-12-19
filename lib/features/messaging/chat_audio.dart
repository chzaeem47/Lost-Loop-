import 'package:audioplayers/audioplayers.dart';

class ChatAudio {
  ChatAudio._();

  static bool recording = false;

  static AudioPlayer? active;

  static Future<void> pause() async {
    final current = active;

    if (current != null &&
        current.state == PlayerState.playing) {
      await current.pause();
    }
  }
}