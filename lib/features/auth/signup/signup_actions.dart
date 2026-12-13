import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:semes_project/features/auth/auth_service.dart';

class SignupActions {
  final AuthService _auth = AuthService();

  Future<void> register({required String name, required String email, required String password}) async {
    final credential = await _auth.signUp(email: email, password: password);
    final user = credential.user;
    if (user == null) throw StateError('Firebase user was not created!');
    await user.updateDisplayName(name.trim());
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'name': name.trim(),
      'email': user.email ?? email.trim(),
      'role': 'user',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signInWithGoogle() => _auth.signInWithGoogle();
}
