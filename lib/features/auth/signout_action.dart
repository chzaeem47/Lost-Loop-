import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:semes_project/features/auth/auth_service.dart';
import 'package:semes_project/app/router/app_router.dart';

/// Sign out from Google and Firebase.
Future<void> signOutUser(BuildContext context) async {
  try {
    await AuthService().signOut();

    if (!context.mounted) return;

    // 3. Clear navigation stack and return to AuthWrapper
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRouter.splashRoute,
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
