import 'package:firebase_auth/firebase_auth.dart';

/// User-facing authentication messages. Never expose raw Firebase errors.
String authFeedbackMessage(FirebaseAuthException error, String fallback) {
  return switch (error.code) {
    'invalid-email' => 'Please enter a valid email address.',
    'invalid-credential' || 'wrong-password' || 'user-not-found' =>
      'Incorrect email or password.',
    'email-already-in-use' => 'Unable to create an account with this email. Try signing in.',
    'weak-password' => 'Please choose a stronger password.',
    'user-disabled' => 'This account is unavailable.',
    'network-request-failed' => 'Check your internet connection and try again.',
    'too-many-requests' => 'Too many attempts. Please try again later.',
    'operation-not-allowed' => 'This sign-in method is currently unavailable.',
    _ => '$fallback Please try again.',
  };
}
