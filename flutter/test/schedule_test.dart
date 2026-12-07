// Port of the Kotlin app's ScheduleTest.kt. The two backup tests move over with the data layer.
import 'package:antrenamente/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = LocalDate(2026, 11, 3); // Tuesday
  final wed = LocalDate(2026, 11, 4);
  final thu = LocalDate(2026, 11, 5);
  final fri = LocalDate(2026, 11, 6);
  final sat = LocalDate(2026, 11, 7);
  final sun = LocalDate(2026, 11, 8);
  final mon = LocalDate(2026, 11, 9);

  List<LocalDate> pendingDays(List<Entry> entries, LocalDate today) =>
      Schedule.pending(entries, start, today).map((q) => q.date).toList();

  Entry answered(LocalDate date) => Entry(date, Kind.training, Status.present, null);

  test('training days are Monday, Wednesday, Friday', () {
    expect(
      [for (var i = 0; i < 7; i++) Schedule.isTrainingDay(mon.plusDays(i))],
      [true, false, true, false, true, false, false],
    );
  });

  test('asks about today on a training day', () {
    expect(pendingDays([answered(wed)], fri), [fri]);
  });

  test('unanswered day is asked again on the next day', () {
    expect(pendingDays([], thu), [wed]);
  });

  test('Friday still open on the weekend and Monday is added', () {
    final entries = [answered(wed)];
    expect(pendingDays(entries, sat), [fri]);
    expect(pendingDays(entries, sun), [fri]);
    expect(pendingDays(entries, mon), [fri, mon]);
  });

  test('today is not asked before the question time', () {
    const questionTime = LocalTime(21, 0);
    List<LocalDate> days(int hour, int minute) => Schedule.due([], start, fri.atTime(LocalTime(hour, minute)), questionTime)
        .map((q) => q.date)
        .toList();
    expect(days(1, 23), [wed]);
    expect(days(20, 59), [wed]);
    expect(days(21, 0), [wed, fri]);
  });

  test('yesterday is asked from midnight', () {
    final questions = Schedule.due([answered(wed)], start, sat.atTime(const LocalTime(0, 5)), const LocalTime(21, 0));
    expect(questions.map((q) => q.date), [fri]);
  });

  test('stage today also waits for the question time', () {
    final stage = Entry(sat, Kind.stage, null, 'Stagiu');
    final entries = [answered(wed), answered(fri), stage];
    const time = LocalTime(21, 0);
    expect(Schedule.due(entries, start, sat.atTime(const LocalTime(10, 0)), time), isEmpty);
    expect(Schedule.due(entries, start, sat.atTime(const LocalTime(21, 30)), time).map((q) => q.date), [sat]);
  });

  test('nothing asked on a rest day when everything is answered', () {
    expect(pendingDays([answered(wed), answered(fri)], sat), isEmpty);
  });

  test('days before tracking start are never asked', () {
    expect(pendingDays([], start), isEmpty);
  });

  test('stage on a random day is asked only once it arrives', () {
    final stage = Entry(sat, Kind.stage, null, 'Stagiu Perpelici');
    final entries = [answered(wed), answered(fri), stage];
    expect(pendingDays(entries, fri), isEmpty);
    final question = Schedule.pending(entries, start, sat).single;
    expect(question.date, sat);
    expect(question.text(sat), contains('Stagiu Perpelici'));
  });

  test('question says "azi" only for today', () {
    final training = Question(fri, Kind.training, null);
    expect(training.text(fri), 'Ai fost azi la antrenament?');
    expect(training.text(sat), 'Ai fost la antrenament vineri, 6 noiembrie?');
    final stage = Question(sat, Kind.stage, 'Stagiu');
    expect(stage.text(sat), 'Ai fost azi la „Stagiu”?');
    expect(stage.text(mon), 'Ai fost la „Stagiu” sâmbătă, 7 noiembrie?');
  });

  test('stage on a training day produces one question', () {
    final stage = Entry(fri, Kind.stage, null, 'Stagiu');
    final questions = Schedule.pending([answered(wed), stage], start, fri);
    expect(questions.single.title, 'Stagiu');
  });

  test('not held counts as answered but not in stats', () {
    final entries = [
      answered(wed),
      Entry(fri, Kind.training, Status.notHeld, null),
      Entry(mon, Kind.training, Status.absent, null),
    ];
    expect(pendingDays(entries, mon), isEmpty);
    final stats = Schedule.stats(entries, start, mon);
    expect(stats.present, 1);
    expect(stats.absent, 1);
    expect(stats.percent, 50);
    // Friday was not held, so only Wednesday and Monday are sessions.
    expect(stats.scheduled, 2);
  });

  test('month counts every session including future ones', () {
    // September 2026 has 13 Mondays, Wednesdays and Fridays; only the first week is answered.
    const sep = YearMonth(2026, 9);
    final entries = [
      Entry(sep.atDay(2), Kind.training, Status.present, null),
      Entry(sep.atDay(4), Kind.training, Status.absent, null),
    ];
    final stats = Schedule.monthStats(entries, sep);
    expect(stats.scheduled, 13);
    expect(stats.present, 1);
    expect(stats.percent, 50);
  });

  test('stage on a rest day counts and not held does not', () {
    const feb = YearMonth(2026, 2); // 12 Mondays, Wednesdays and Fridays
    final entries = [
      Entry(feb.atDay(2), Kind.training, Status.present, null),
      Entry(feb.atDay(14), Kind.stage, Status.present, 'Stagiu'), // Saturday
      Entry(feb.atDay(27), Kind.training, Status.notHeld, null), // Friday
    ];
    expect(Schedule.monthStats(entries, feb).scheduled, 12);
  });

  test('days before the first recorded day are not counted', () {
    final entries = [Entry(LocalDate(2026, 2, 2), Kind.training, Status.present, null)];
    expect(Schedule.monthStats(entries, const YearMonth(2026, 1)).scheduled, 0);
    // Mondays, Wednesdays and Fridays from 2 February to 31 December 2026.
    expect(Schedule.yearStats(entries, 2026).scheduled, 143);
  });

  test('Romanian count wording', () {
    expect(trainingCount(1), '1 antrenament');
    expect(trainingCount(13), '13 antrenamente');
    expect(trainingCount(20), '20 de antrenamente');
    expect(trainingCount(101), '101 antrenamente');
    expect(trainingCount(120), '120 de antrenamente');
  });

  test('next training skips rest days', () {
    expect(Schedule.nextTraining([], fri), mon);
    expect(Schedule.nextTraining([], wed), fri);
    expect(Schedule.isTrainingDay(sat), isFalse);
  });

  test('next training skips days marked not held', () {
    final vacationMonday = Entry(mon, Kind.vacation, Status.notHeld, 'Vacanță');
    // Monday (the vacation day) is skipped, landing on Wednesday instead.
    expect(Schedule.nextTraining([vacationMonday], fri), mon.plusDays(2));
  });

  test('vacation days are never asked about, even later', () {
    final vacation = [
      Entry(fri, Kind.vacation, Status.notHeld, 'Vacanță'),
      Entry(mon, Kind.vacation, Status.notHeld, 'Vacanță'),
    ];
    // Other unanswered training days in the window are expected to stay pending; only the
    // vacation days themselves must never show up, whether checked right away or much later.
    expect(pendingDays(vacation, mon).where((d) => d == fri || d == mon), isEmpty);
    expect(pendingDays(vacation, mon.plusDays(14)).where((d) => d == fri || d == mon), isEmpty);
  });

  test('vacation is excluded from stats and upcoming events', () {
    const feb = YearMonth(2026, 2); // 12 Mondays, Wednesdays and Fridays
    final entries = [
      Entry(feb.atDay(2), Kind.training, Status.present, null),
      Entry(feb.atDay(4), Kind.vacation, Status.notHeld, 'Vacanță'),
      Entry(feb.atDay(6), Kind.vacation, Status.notHeld, 'Vacanță'),
    ];
    final stats = Schedule.monthStats(entries, feb);
    expect(stats.scheduled, 10); // 12 sessions minus the two vacation days
    expect(stats.present, 1);

    final upcoming = Schedule.upcomingEvents(entries, feb.atDay(1));
    expect(upcoming.where((e) => e.kind == Kind.vacation), isEmpty);
  });

  CalendarEvent event(String title, String from, String to, [LocalDate? day]) {
    final d = day ?? mon;
    return CalendarEvent(title, d.atTime(LocalTime.parse(from)), d.atTime(LocalTime.parse(to)));
  }

  test('only events overlapping the training hour conflict', () {
    final events = [
      event('Înainte', '18:00', '20:00'), // ends exactly when training starts
      event('Ședință', '19:30', '20:30'),
      event('Cină', '20:45', '22:00'),
      event('După', '21:00', '22:00'), // starts exactly when training ends
    ];
    expect(Schedule.conflicts(events, mon).map((e) => e.title), ['Ședință', 'Cină']);
  });

  test('event covering the whole training conflicts', () {
    expect(Schedule.conflicts([event('Concert', '19:00', '23:00')], mon).length, 1);
  });

  test('calendar is checked only on plain unanswered training days', () {
    expect(Schedule.checksCalendar([], mon), isTrue);
    expect(Schedule.checksCalendar([], sat), isFalse);
    expect(Schedule.checksCalendar([answered(mon)], mon), isFalse);
    expect(Schedule.checksCalendar([Entry(mon, Kind.vacation, Status.notHeld, 'Vacanță')], mon), isFalse);
    expect(Schedule.checksCalendar([Entry(mon, Kind.stage, null, 'Stagiu')], mon), isFalse);
  });

  test('conflict question wording', () {
    final meeting = event('Ședință', '19:30', '20:30');
    expect(Schedule.conflictQuestion([meeting], mon), 'Ai „Ședință” la 19:30. Mai mergi la antrenament azi?');
    expect(
      Schedule.conflictQuestion([meeting, meeting, meeting], mon),
      'Ai „Ședință” la 19:30 și încă 2 evenimente. Mai mergi la antrenament azi?',
    );
    final trip = CalendarEvent('Deplasare', sun.atTime(const LocalTime(10, 0)), mon.atTime(const LocalTime(23, 0)));
    expect(Schedule.conflictQuestion([trip], mon), 'Ai „Deplasare”. Mai mergi la antrenament azi?');
  });

  // Extra checks for the Dart-only date helpers that replace java.time.
  test('dates cross month and year ends and parse strictly', () {
    expect(LocalDate(2026, 12, 31).plusDays(1), LocalDate(2027, 1, 1));
    expect(const YearMonth(2028, 2).atEndOfMonth(), LocalDate(2028, 2, 29));
    expect(LocalDate.parse('2026-11-03'), start);
    expect(start.toString(), '2026-11-03');
    expect(() => LocalDate.parse('nope'), throwsFormatException);
    expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
    // A daylight saving change (last Sunday of October in Romania) doesn't skip or repeat a day.
    expect(LocalDate(2026, 10, 25).plusDays(1), LocalDate(2026, 10, 26));
  });

  test('month formatting is capitalized Romanian', () {
    expect(formatMonth(LocalDate(2026, 11, 9)), 'Noiembrie 2026');
    expect(formatMonthName(LocalDate(2026, 3, 1)), 'Martie');
    expect(formatDay(LocalDate(2026, 12, 7)), 'luni, 7 decembrie');
  });
}
