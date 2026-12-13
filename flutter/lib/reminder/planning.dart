// When the next notifications are due. No Flutter imports, tested in test/planning_test.dart.
import '../domain/schedule.dart';

/// A notification prepared in advance, for iOS.
class Planned {
  final DateTime at;
  final LocalDate date;
  final String text;

  const Planned(this.at, this.date, this.text);
}

/// The first moment after [now] when the clock shows [time].
DateTime nextOccurrence(DateTime now, LocalTime time) {
  final today = LocalDate.fromDateTime(now);
  final at = today.atTime(time);
  return at.isAfter(now) ? at : today.plusDays(1).atTime(time);
}

/// The next calendar check on a training day.
DateTime nextConflictCheck(DateTime now) {
  var at = nextOccurrence(now, Schedule.conflictCheckTime);
  while (!Schedule.isTrainingDay(LocalDate.fromDateTime(at))) {
    at = LocalDate.fromDateTime(at).plusDays(1).atTime(Schedule.conflictCheckTime);
  }
  return at;
}

/// The question to show at [time] on each of the coming days, if nothing is answered until then:
/// the oldest one open on that day. iOS keeps at most 64 pending notifications per app.
List<Planned> plannedQuestions(
  List<Entry> entries,
  LocalDate trackingStart,
  DateTime now,
  LocalTime time, {
  int days = 30,
}) {
  final planned = <Planned>[];
  var at = nextOccurrence(now, time);
  for (var i = 0; i < days; i++) {
    final day = LocalDate.fromDateTime(at);
    final due = Schedule.due(entries, trackingStart, at, time);
    if (due.isNotEmpty) planned.add(Planned(at, due.first.date, due.first.text(day)));
    at = day.plusDays(1).atTime(time);
  }
  return planned;
}

/// The days of the next two weeks whose calendar check is still ahead.
List<LocalDate> plannedCheckDays(List<Entry> entries, DateTime now, {int days = 14}) {
  final today = LocalDate.fromDateTime(now);
  return [
    for (var i = 0; i < days; i++)
      if (Schedule.checksCalendar(entries, today.plusDays(i)) &&
          today.plusDays(i).atTime(Schedule.conflictCheckTime).isAfter(now))
        today.plusDays(i),
  ];
}
