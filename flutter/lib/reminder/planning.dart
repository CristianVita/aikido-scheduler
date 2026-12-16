// When the next notifications are due. No Flutter imports, tested in test/planning_test.dart.
import '../domain/schedule.dart';

/// A notification prepared in advance, for iOS.
class Planned {
  final DateTime at;
  final LocalDate date;
  final String text;

  const Planned(this.at, this.date, this.text);
}

/// The first moment after [now] at which the daily question is due.
DateTime nextQuestionTime(DateTime now, LocalTime reminderTime, Program program) {
  var day = LocalDate.fromDateTime(now);
  while (true) {
    final at = day.atTime(Schedule.questionTimeOn(day, reminderTime, program));
    if (at.isAfter(now)) return at;
    day = day.plusDays(1);
  }
}

/// The day of the latest question moment at or before [now].
LocalDate lastQuestionDay(DateTime now, LocalTime reminderTime, Program program) {
  final today = LocalDate.fromDateTime(now);
  return today.atTime(Schedule.questionTimeOn(today, reminderTime, program)).isAfter(now) ? today.plusDays(-1) : today;
}

/// Whether a question moment passed without its notification: the alarm was dropped (the app was
/// killed or updated) or replaced by the next one before it rang, which opening the app does.
bool missedQuestion(DateTime now, LocalTime reminderTime, Program program, LocalDate? askedOn) =>
    askedOn == null || askedOn.isBefore(lastQuestionDay(now, reminderTime, program));

/// The next calendar check on a training day.
DateTime nextConflictCheck(DateTime now, Program program) {
  var day = LocalDate.fromDateTime(now);
  while (true) {
    final slot = program.slotOn(day);
    if (slot != null) {
      final at = day.atTime(Schedule.conflictCheckTime(slot));
      if (at.isAfter(now)) return at;
    }
    day = day.plusDays(1);
  }
}

/// The question to show on each of the coming days, if nothing is answered until then: the oldest
/// one open on that day. iOS keeps at most 64 pending notifications per app.
List<Planned> plannedQuestions(
  List<Entry> entries,
  LocalDate trackingStart,
  DateTime now,
  LocalTime reminderTime,
  Program program, {
  int days = 30,
}) {
  final planned = <Planned>[];
  var day = LocalDate.fromDateTime(nextQuestionTime(now, reminderTime, program));
  for (var i = 0; i < days; i++, day = day.plusDays(1)) {
    final at = day.atTime(Schedule.questionTimeOn(day, reminderTime, program));
    final due = Schedule.due(entries, trackingStart, at, reminderTime, program);
    if (due.isNotEmpty) planned.add(Planned(at, due.first.date, due.first.text(day)));
  }
  return planned;
}

/// The days of the next two weeks whose calendar check is still ahead.
List<LocalDate> plannedCheckDays(List<Entry> entries, DateTime now, Program program, {int days = 14}) {
  final today = LocalDate.fromDateTime(now);
  return [
    for (var i = 0; i < days; i++)
      if (Schedule.checksCalendar(entries, today.plusDays(i), program) &&
          today.plusDays(i).atTime(Schedule.conflictCheckTime(program.slotOn(today.plusDays(i))!)).isAfter(now))
        today.plusDays(i),
  ];
}
