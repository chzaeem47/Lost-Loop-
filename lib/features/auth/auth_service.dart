import '../../services/match_push.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/features/profile/user_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<UserCredential> signUp({required String email, required String password}) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  Future<void> signInWithGoogle() async {
    final account = await GoogleSignIn.instance.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('Google ID token is missing!');
    final credential = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
    final user = credential.user;
    if (user == null) throw StateError('Firebase user was not found!');
    await UserService().initializeGoogleProfile(user);
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() async {
    await MatchPush.unregister();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Firebase sign-out must still proceed.
    }
    await _auth.signOut();
  }
}

