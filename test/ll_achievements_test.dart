import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:semes_project/features/profile/return_levels.dart';
import 'package:semes_project/features/profile/listing_limit.dart';

void main() {
  test('Only the highest qualifying badge is current', () {
    expect([0,1,2,3,6,7,14,15,29,30,99].map(returnLevel).toList(),
      [-1,-1,-1,0,0,1,1,2,2,3,3]);
  });
  test('Five posts and Pakistan midnight rollover', () {
    final time = DateTime.utc(2027,1,3,18,59,59);
    final data = {'at': Timestamp.fromDate(time), 'count': 5};
    expect(nextUsage(4), 5);
    expect(pakistanWeek(DateTime.utc(2026,12,31)), pakistanWeek(time));
    expect(weeklyUsed(data, time.add(const Duration(days: 7))), 0);
    expect(() => nextUsage(weeklyUsed(data,time)), throwsException);
    expect(nextUsage(weeklyUsed(data,time.add(const Duration(seconds: 1)))), 1);
    expect(weeklyUsed(null,time), 0);
  });
}
