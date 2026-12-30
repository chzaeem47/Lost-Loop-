import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AccountData extends StatelessWidget {
  final Widget Function(String, Map<String, dynamic>) builder;
  const AccountData({super.key, required this.builder});

  Widget message(String text) => Scaffold(appBar: AppBar(), body: Center(child: Text(text)));

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (_, auth) {
      if (auth.hasError) return message('Could not load account.');
      if (auth.connectionState == ConnectionState.waiting) return message('Loading…');
      final uid = auth.data?.uid;
      if (uid == null) return message('Please sign in.');
      return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        key: ValueKey(uid),
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (_, snapshot) {
          if (snapshot.hasError) return message('Could not load profile.');
          if (!snapshot.hasData) return message('Loading…');
          final data = snapshot.data!.data();
          return data == null ? message('Profile unavailable.') : builder(uid, data);
        },
      );
    },
  );
}
