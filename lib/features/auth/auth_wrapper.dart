import 'package:flutter/material.dart';
import 'package:semes_project/features/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/features/home/home_screen.dart';
import 'package:semes_project/features/auth/splash/splash_screen.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService().authStateChanges(),

      builder: (context, snapshot) {

        // While Firebase checks authentication
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // If user is logged in
        if (snapshot.hasData) {
          return const Home();
        }

        // If user is logged out
        return const Splash();
      },
    );
  }
}
