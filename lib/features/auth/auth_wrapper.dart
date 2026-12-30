import 'package:flutter/material.dart';
import 'onboarding/onboarding_status.dart';
import 'package:semes_project/services/match_push.dart';
import 'package:semes_project/features/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/app/main_shell.dart';
import 'package:semes_project/features/auth/splash/splash_screen.dart';
import 'package:semes_project/shared/widgets/custom_loader.dart';

class AuthWrapper extends StatelessWidget {
  final int initialIndex;
  const AuthWrapper({super.key, this.initialIndex = 0});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService().authStateChanges(),

      builder: (context, snapshot) {

        // While Firebase checks authentication
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CustomLoader(size: 100),
            ),
          );
        }

        // If user is logged in
        if (snapshot.hasData) {
          final uid = snapshot.data!.uid;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && FirebaseAuth.instance.currentUser?.uid == uid) {
              OnboardingStatus.complete();
              MatchPush.homeReady(uid);
            }
          });
          return MainShell(key: ValueKey(uid), initialIndex: initialIndex);
        }

        // If user is logged out
        return const Splash();
      },
    );
  }
}
