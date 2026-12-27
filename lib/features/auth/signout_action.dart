import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'package:semes_project/features/auth/auth_feedback_message.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:semes_project/features/auth/auth_service.dart';
import 'package:semes_project/app/router/app_router.dart';

/// Sign out from Google and Firebase.
Future<void> signOutUser(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await AuthService().signOut();

    // The auth stream can already have removed the Profile route.
    AppFeedback.showOnMessenger(
      messenger,
      'Signed out successfully.',
      tone: FeedbackTone.success,
    );
    if (!context.mounted) return;

    Navigator.pushNamedAndRemoveUntil(
      context, AppRouter.splashRoute, (route) => false,
    );
  } on FirebaseAuthException catch (e) {
    if (!context.mounted) return;
    AppFeedback.error(context, authFeedbackMessage(e, 'Unable to sign out.'));
  } catch (_) {
    if (!context.mounted) return;
    AppFeedback.error(context, 'Unable to sign out. Please try again.');
  }
}
