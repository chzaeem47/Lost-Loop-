import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../listings/listing_model.dart';

class ChatService {
  final _db = FirebaseFirestore.instance;
  final String uid;
  ChatService(this.uid);
  void _checkAuth() {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Session changed. Sign in again.');
    }
  }
  CollectionReference<Map<String, dynamic>> get _chats => _db.collection('conversations');
  Future<String> open(ListingModel listing) async {
    _checkAuth();
    if (listing.ownerId == uid || listing.status != 'active') {
      throw StateError('Cannot contact this listing.');
    }
    final id = '${listing.id}_$uid';
    final ref = _chats.doc(id);
    await _db.runTransaction((tx) async {
      _checkAuth();
      final existing = await tx.get(ref);
      if (existing.exists) return;
      tx.set(ref, {
        'listingId': listing.id,
        'listingTitle': listing.title,
        'ownerId': listing.ownerId,
        'requesterId': uid,
        'participants': [listing.ownerId, uid],
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    return id;
  }
  Stream<QuerySnapshot<Map<String, dynamic>>> inbox() {
    _checkAuth();
    return _chats.where('participants', arrayContains: uid).snapshots();
  }
  Stream<QuerySnapshot<Map<String, dynamic>>> messages(String id, int limit) {
    _checkAuth();
    return _chats.doc(id).collection('messages').orderBy('createdAt', descending: true).limit(limit).snapshots();
  }
  Future<void> send(String id, String text) async {
    _checkAuth();
    final value = text.trim();
    if (value.isEmpty || value.length > 2000) throw ArgumentError('Invalid message');
    await _chats.doc(id).collection('messages').add({
      'senderId': uid, 'text': value, 'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
