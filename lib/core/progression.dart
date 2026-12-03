import 'dart:math' as math;

String calendarDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

DateTime _date(String key) {
  final parsed = DateTime.parse(key);
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

String shiftDay(String key, int days) =>
    calendarDay(_date(key).add(Duration(days: days)));

String weekStart(String day) {
  final date = _date(day);
  return shiftDay(day, 1 - date.weekday);
}

int consecutiveDays(Iterable<String> dates, String end) {
  final seen = dates.toSet();
  var count = 0;
  var cursor = end;
  while (seen.contains(cursor)) {
    count++;
    cursor = shiftDay(cursor, -1);
  }
  return count;
}

int attendanceReward(int streak) => 25 + (streak % 7 == 0 ? 75 : 0);

class WeeklyActivity {
  const WeeklyActivity({required this.rounds, required this.wins});
  final int rounds, wins;
  bool get completed => rounds >= 15 && wins >= 5;
}

WeeklyActivity weeklyActivity(
  Map<String, int> rounds,
  Map<String, int> wins,
  String today,
) {
  final start = weekStart(today);
  var played = 0, won = 0;
  for (var i = 0; i < 7; i++) {
    final date = shiftDay(start, i);
    if (date.compareTo(today) > 0) break;
    played += rounds[date] ?? 0;
    won += wins[date] ?? 0;
  }
  return WeeklyActivity(rounds: played, wins: won);
}

int masteryLevel(int wins) => 1 + math.max(0, wins) ~/ 5;

int performancePercent(int played, int wins) =>
    played <= 0 ? 0 : (100 * wins / played).round().clamp(0, 100).toInt();
