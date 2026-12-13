import 'package:flutter/material.dart';
import 'package:semes_project/Auth_Functions/AuthWrapper.dart';
import 'package:semes_project/screens/ForgotPassword.dart';
import 'package:semes_project/screens/Profile.dart';
import 'package:semes_project/screens/Signin.dart';
import 'package:semes_project/screens/Signup.dart';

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
