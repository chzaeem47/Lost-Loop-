import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

CollectionReference<Map<String, dynamic>> userEntries(String uid, String name) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection(name);

class Bookmark extends StatelessWidget {
  final String id;
  final Widget Function(bool, VoidCallback) builder;
  const Bookmark(this.id, this.builder, {super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    void error() => ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Could not update saved items. Try again.')));
    if (uid == null || id.isEmpty) return builder(false, error);
    final ref = userEntries(uid, 'savedItems').doc(id);
    return StreamBuilder(
      key: ValueKey(ref.path),
      stream: ref.snapshots(),
      builder: (_, snapshot) {
        final saved = snapshot.data?.exists ?? false;
        return builder(saved, () async {
          if (!snapshot.hasData || FirebaseAuth.instance.currentUser?.uid != uid) {
            error();
            return;
          }
          try {
            if (saved) {
              await ref.delete();
            } else {
              await ref.set({'savedAt': FieldValue.serverTimestamp()});
            }
          } catch (_) {
            if (context.mounted) error();
          }
        });
      },
    );
  }
}
