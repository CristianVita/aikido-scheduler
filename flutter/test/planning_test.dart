import 'package:antrenamente/domain/schedule.dart';
import 'package:antrenamente/reminder/planning.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-11-02 is a Monday.
final monday = LocalDate(2026, 11, 2);
const time = LocalTime(21, 0);
const program = Program.standard;

void main() {
  test('the next question is today before the time and tomorrow from it on', () {
    expect(nextQuestionTime(DateTime(2026, 11, 2, 20, 59), time, program), DateTime(2026, 11, 2, 21));
    expect(nextQuestionTime(DateTime(2026, 11, 2, 21), time, program), DateTime(2026, 11, 3, 21));
  });

  test('the calendar is checked on training days only', () {
    expect(nextConflictCheck(DateTime(2026, 11, 2, 12), program), DateTime(2026, 11, 2, 19));
    expect(nextConflictCheck(DateTime(2026, 11, 2, 19), program), DateTime(2026, 11, 4, 19));
  });

  test('planned questions ask for the oldest open day, as each day would see it', () {
    final planned = plannedQuestions(const [], monday, DateTime(2026, 11, 2, 10), time, program, days: 3);
    expect(planned.map((p) => p.at.day), [2, 3, 4]);
    expect(planned.map((p) => p.date), [monday, monday, monday]);
    expect(planned.first.text, 'Ai fost azi la antrenament?');
    expect(planned[1].text, 'Ai fost la antrenament luni, 2 noiembrie?');
  });

  test('no question is planned for a day with nothing left to ask', () {
    final answered = [Entry(monday, Kind.training, Status.present, null)];
    final planned = plannedQuestions(answered, monday, DateTime(2026, 11, 2, 10), time, program, days: 3);
    expect(planned.map((p) => p.at.day), [4]);
  });

  test('notifications follow the days and hours of a changed program', () {
    const late = Slot(LocalTime(20, 30), LocalTime(22, 15));
    final changed = program.withPeriod(monday.plusDays(1), {DateTime.tuesday: late});
    final tuesday = monday.plusDays(1);
    expect(nextQuestionTime(DateTime(2026, 11, 3, 21, 30), time, changed), DateTime(2026, 11, 3, 22, 15));
    expect(nextConflictCheck(DateTime(2026, 11, 2, 19), changed), DateTime(2026, 11, 3, 19, 30));
    expect(plannedCheckDays(const [], DateTime(2026, 11, 2, 19), changed, days: 9),
        [tuesday, tuesday.plusDays(7)]);
    final planned = plannedQuestions(const [], tuesday, DateTime(2026, 11, 3, 10), time, changed, days: 2);
    expect(planned.map((p) => p.at), [DateTime(2026, 11, 3, 22, 15), DateTime(2026, 11, 4, 21)]);
  });

  group('every training day gets its notification', () {
    // Late hours, a training ending at the last minute, a morning one, then another week altogether.
    final changing = program
        .withPeriod(LocalDate(2026, 11, 9), {
          DateTime.tuesday: const Slot(LocalTime(22, 0), LocalTime(23, 59)),
          DateTime.saturday: const Slot(LocalTime(7, 0), LocalTime(8, 0)),
        })
        .withPeriod(LocalDate(2026, 11, 23), {
          DateTime.monday: const Slot(LocalTime(0, 30), LocalTime(1, 30)),
          DateTime.sunday: const Slot(LocalTime(20, 0), LocalTime(22, 30)),
        });
    final end = LocalDate(2026, 12, 14);
    final trainingDays = [
      for (var day = monday; day.isBefore(end); day = day.plusDays(1))
        if (changing.isTrainingDay(day)) day,
    ];

    // Android: each alarm arms the next one from the moment it actually rang.
    Set<LocalDate> askedByTheAlarms(Duration delay) {
      final asked = <LocalDate>{};
      final answers = <Entry>[];
      var now = monday.atTime(const LocalTime(0, 0));
      while (true) {
        final rang = nextQuestionTime(now, time, changing).add(delay);
        if (!LocalDate.fromDateTime(rang).isBefore(end.plusDays(1))) return asked;
        for (final question in Schedule.due(answers, monday, rang, time, changing)) {
          asked.add(question.date);
          answers.add(Entry(question.date, Kind.training, Status.present, null));
        }
        now = rang;
      }
    }

    test('on Android, with the alarm on time or up to an hour late', () {
      for (final delay in [Duration.zero, const Duration(minutes: 30), const Duration(hours: 1)]) {
        expect(askedByTheAlarms(delay).containsAll(trainingDays), isTrue, reason: '$delay');
      }
    });

    test('on iOS, planned ahead: one each training day, even with older days open', () {
      final now = DateTime(2026, 11, 2, 10);
      final planned = plannedQuestions(const [], monday, now, time, changing);
      final days = {for (final p in planned) LocalDate.fromDateTime(p.at)};
      expect(days.containsAll(trainingDays.where((d) => d.isBefore(monday.plusDays(30)))), isTrue);
      expect(planned.length, 30);
      for (final p in planned) {
        final day = LocalDate.fromDateTime(p.at);
        expect(p.at, day.atTime(Schedule.questionTimeOn(day, time, changing)));
      }
    });

    test('a moment that passed without a notification is noticed', () {
      final late = changing.slotOn(LocalDate(2026, 11, 10))!;
      final day = LocalDate(2026, 11, 10);
      bool missed(DateTime now, LocalDate? askedOn) => missedQuestion(now, time, changing, askedOn);
      expect(late.end, const LocalTime(23, 59));
      expect(missed(day.atTime(const LocalTime(23, 58)), day.plusDays(-1)), isFalse);
      expect(missed(day.atTime(const LocalTime(23, 59)), day.plusDays(-1)), isTrue);
      // Opened just after midnight, before the late alarm rang.
      expect(missed(day.plusDays(1).atTime(const LocalTime(0, 10)), day.plusDays(-1)), isTrue);
      expect(missed(day.plusDays(1).atTime(const LocalTime(0, 10)), day), isFalse);
      expect(missed(day.atTime(const LocalTime(12, 0)), null), isTrue);
    });
  });

  test('calendar checks skip recorded days and checks already past', () {
    final vacation = [Entry(LocalDate(2026, 11, 4), Kind.vacation, Status.notHeld, 'Vacanță')];
    expect(plannedCheckDays(vacation, DateTime(2026, 11, 2, 19, 30), program, days: 5), [LocalDate(2026, 11, 6)]);
  });
}
