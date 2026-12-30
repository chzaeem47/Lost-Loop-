import 'package:cloud_firestore/cloud_firestore.dart';
import 'listing_limit.dart';

// Read only. The final listing transaction still validates and consumes the slot.
Future<void> checkBeforePhotoUpload(String uid) async {
  final usage = await FirebaseFirestore.instance
      .collection('llWeeklyUsage')
      .doc(uid)
      .get(const GetOptions(source: Source.server));
  nextUsage(weeklyUsed(usage.data(), DateTime.now()));
}
