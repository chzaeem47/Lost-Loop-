import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/app/app.dart';
import 'package:semes_project/services/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
      );
      if (kDebugMode) {
        debugPrint('LostLoop App Check debug provider activated');
      }
    } catch (error) {
      // Keep manual listing creation available if App Check fails to start.
      final reason = error is FirebaseException ? error.code : error.runtimeType;
      debugPrint('LostLoop App Check activation failed ($reason)');
    }
  }

  await GoogleSignIn.instance.initialize();

  runApp(const ProviderScope(child: LostLoop()));
}
