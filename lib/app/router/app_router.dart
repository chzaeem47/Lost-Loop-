import 'package:flutter/material.dart';
import 'package:semes_project/features/auth/auth_wrapper.dart';
import 'package:semes_project/features/auth/signup/signup_screen.dart';
import 'package:semes_project/features/auth/signin/signin_screen.dart';
import 'package:semes_project/features/auth/forgot_password/forgot_password_screen.dart';
import 'package:semes_project/features/profile/profile_screen.dart';

class AppRouter {
  AppRouter._();

  static const String splashRoute = '/';
  static const String signinRoute = '/signin';
  static const String signupRoute = '/signup';
  static const String forgotRoute = '/forgot';
  static const String profileRoute = '/profile';

  static final Map<String, WidgetBuilder> routesData = {
    splashRoute: (context) => AuthWrapper(),
    signinRoute: (context) => Signin(),
    signupRoute: (context) => Signup(),
    forgotRoute: (context) => Forgot(),
    profileRoute: (context) => const Profile(),
  };
}
