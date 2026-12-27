import 'package:semes_project/shared/loop_touch.dart';
import 'package:audioplayers/audioplayers.dart';

class ChatAudio {
  ChatAudio._();

  static bool get recording => LoopTouch.recording;
  static set recording(bool value) => LoopTouch.recording = value;

  static AudioPlayer? active;

  static Future<void> pause() async {
    final current = active;

    if (current != null && current.state == PlayerState.playing) {
      await current.pause();
    }
  }
}
