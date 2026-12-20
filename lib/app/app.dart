import '../services/match_push.dart';
import 'package:flutter/material.dart';
import 'package:semes_project/app/router/app_router.dart';

class LostLoop extends StatelessWidget {
  const LostLoop({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: MatchPush.navigator,
      scaffoldMessengerKey: MatchPush.messenger,
      debugShowCheckedModeBanner: false,
      initialRoute: AppRouter.splashRoute,
      routes: AppRouter.routesData,
    );
  }
}


