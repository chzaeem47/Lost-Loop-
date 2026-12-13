import 'package:semes_project/features/auth/auth_service.dart';

class ForgotPasswordActions {
  Future<void> sendResetLink(String email) => AuthService().resetPassword(email);
}
