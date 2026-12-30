import 'package:firebase_messaging/firebase_messaging.dart';
import 'services/match_alert.dart';
import 'package:semes_project/shared/loop_touch.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/app/app.dart';
import 'package:semes_project/services/firebase_options.dart';
import 'package:semes_project/services/match_push.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  LoopTouch.init();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      );

      if (kDebugMode) {
        debugPrint('LostLoop App Check debug provider activated');
      }
    } catch (error) {
      final reason = error is FirebaseException ? error.code : error.runtimeType;

      debugPrint('LostLoop App Check activation failed ($reason)');
    }
  }

  if (MatchPush.supported) FirebaseMessaging.onBackgroundMessage(handleMatchBackground);
  await GoogleSignIn.instance.initialize();

  runApp(const ProviderScope(child: LostLoop()));

  // Start the notification service after the first frame.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    debugPrint('LostLoop match push enabled: ${MatchPush.enabled}');

    MatchPush.start();
  });
}

