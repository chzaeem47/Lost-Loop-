
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/routes/appPage_routes.dart';

/// Sign out from Google and Firebase.
Future<void> signOutUser(BuildContext context) async {
  try {
    // 1. Sign out from Google
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Google sign out error: $e');
    }

    // 2. Sign out from Firebase
    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    // 3. Clear navigation stack and return to AuthWrapper
    Navigator.pushNamedAndRemoveUntil(
      context,
      ApppageRoutes.SplashRoute,
          (route) => false,
    );

  } on FirebaseAuthException catch (e) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(e.message ?? 'Sign out failed!'),
        backgroundColor: Colors.red,
      ),
    );
  } catch (e) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Something went wrong!'),
        backgroundColor: Colors.red,
      ),
    );
  }
}
