import 'package:flutter/material.dart';
import 'package:semes_project/Auth_Functions/AuthWrapper.dart';
import 'package:semes_project/screens/ForgotPassword.dart';
import 'package:semes_project/screens/Profile.dart';
import 'package:semes_project/screens/Signin.dart';
import 'package:semes_project/screens/Signup.dart';

class ApppageRoutes {
  static const String SplashRoute = '/';
  static const String SigninRoute = '/signin';
  static const String SignupRoute = '/signup';
  static const String ForgotRoute = '/forgot';
  static const String ProfileRoute = '/profile';

  static final Map<String, WidgetBuilder> routesData = {
    SplashRoute: (context) => AuthWrapper(),
    SigninRoute: (context) => Signin(),
    SignupRoute: (context) => Signup(),
    ForgotRoute: (context) => Forgot(),
    ProfileRoute: (context) => const Profile(),
  };
}