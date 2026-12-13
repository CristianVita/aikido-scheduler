import 'package:antrenamente/domain/schedule.dart';
import 'package:antrenamente/reminder/planning.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-11-02 is a Monday.
final monday = LocalDate(2026, 11, 2);
const time = LocalTime(21, 0);

void main() {
  test('the next occurrence is today before the time and tomorrow from it on', () {
    expect(nextOccurrence(DateTime(2026, 11, 2, 20, 59), time), DateTime(2026, 11, 2, 21));
    expect(nextOccurrence(DateTime(2026, 11, 2, 21), time), DateTime(2026, 11, 3, 21));
  });

  test('the calendar is checked on training days only', () {
    expect(nextConflictCheck(DateTime(2026, 11, 2, 12)), DateTime(2026, 11, 2, 19));
    expect(nextConflictCheck(DateTime(2026, 11, 2, 19)), DateTime(2026, 11, 4, 19));
  });

  test('planned questions ask for the oldest open day, as each day would see it', () {
    final planned = plannedQuestions(const [], monday, DateTime(2026, 11, 2, 10), time, days: 3);
    expect(planned.map((p) => p.at.day), [2, 3, 4]);
    expect(planned.map((p) => p.date), [monday, monday, monday]);
    expect(planned.first.text, 'Ai fost azi la antrenament?');
    expect(planned[1].text, 'Ai fost la antrenament luni, 2 noiembrie?');
  });

  test('no question is planned for a day with nothing left to ask', () {
    final answered = [Entry(monday, Kind.training, Status.present, null)];
    final planned = plannedQuestions(answered, monday, DateTime(2026, 11, 2, 10), time, days: 3);
    expect(planned.map((p) => p.at.day), [4]);
  });

  test('calendar checks skip recorded days and checks already past', () {
    final vacation = [Entry(LocalDate(2026, 11, 4), Kind.vacation, Status.notHeld, 'Vacanță')];
    expect(plannedCheckDays(vacation, DateTime(2026, 11, 2, 19, 30), days: 5), [LocalDate(2026, 11, 6)]);
  });
}
