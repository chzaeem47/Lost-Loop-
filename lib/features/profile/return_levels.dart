const returnLevels = [
  (name: 'Rising Hero', goal: 3),
  (name: 'Campus Guardian', goal: 7),
  (name: 'Campus Hero', goal: 15),
  (name: 'Campus Legend', goal: 30),
];
int returnLevel(int points) => returnLevels.lastIndexWhere((r) => points >= r.goal);
String badgePath(int index) => 'assets/images/ll_rank_${returnLevels[index].goal}.webp';
