import 'package:semes_project/features/auth/auth_service.dart';

class SigninActions {
  final AuthService _auth = AuthService();

  Future<void> signIn({required String email, required String password}) =>
      _auth.signIn(email: email, password: password);

  Future<void> signInWithGoogle() => _auth.signInWithGoogle();
}
