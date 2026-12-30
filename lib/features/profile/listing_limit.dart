import 'package:cloud_firestore/cloud_firestore.dart';

const weeklyLimit = 5;
int pakistanWeek(DateTime time) {
  final local = time.toUtc().add(const Duration(hours: 5));
  final day = DateTime.utc(local.year, local.month, local.day);
  return day.subtract(Duration(days: local.weekday - 1)).millisecondsSinceEpoch;
}

int weeklyUsed(Map<String, dynamic>? data, DateTime now) {
  if (data == null) return 0;
  final stamp = data['at'];
  final count = data['count'];
  if (stamp is! Timestamp || count is! int || count < 0) {
    throw const FormatException('Invalid listing usage');
  }
  return pakistanWeek(stamp.toDate()) == pakistanWeek(now) ? count : 0;
}

int nextUsage(int used) {
  if (used >= weeklyLimit) {
    throw Exception('Weekly limit reached. You can post 5 Lost or Found listings per week.');
  }
  return used + 1;
}

Future<void> publishWithQuota(FirebaseFirestore db, String uid,
    DocumentReference<Map<String, dynamic>> listing, Map<String, dynamic> data) async {
  final quota = db.collection('llWeeklyUsage').doc(uid);
  await db.runTransaction<void>((tx) async {
    final snapshot = await tx.get(quota);
    final used = weeklyUsed(snapshot.data(), DateTime.now());
    tx.set(quota, {
      'count': nextUsage(used),
      'at': FieldValue.serverTimestamp(),
      'listingId': listing.id,
    });
    tx.set(listing, data);
  });
}
