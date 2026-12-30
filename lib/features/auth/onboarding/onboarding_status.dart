import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class OnboardingStatus {
  static bool _completed = false;

  static Future<File> _marker() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/lostloop_intro_v1.done');
  }

  static Future<bool> shouldShow() async {
    if (_completed) return false;
    try {
      _completed = await (await _marker()).exists();
    } catch (error) {
      debugPrint('Onboarding status unavailable: $error');
    }
    return !_completed;
  }

  static Future<void> complete() async {
    if (_completed) return;
    _completed = true;
    try {
      await (await _marker()).create(recursive: true);
    } catch (error) {
      debugPrint('Could not persist onboarding completion: $error');
    }
  }
}
