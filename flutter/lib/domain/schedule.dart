// Port of the Kotlin app's domain/Schedule.kt. Keep the two in step: rules about days and questions
// live here, without Flutter imports, and are tested in test/schedule_test.dart.
import 'dates.dart';

export 'dates.dart';

enum Kind { training, stage, exam, vacation }

enum Status { present, absent, notHeld }

/// One recorded day. A row with no status is a planned stage or exam waiting for an answer.
class Entry {
  final LocalDate date;
  final Kind kind;
  final Status? status;
  final String? title;

  const Entry(this.date, this.kind, this.status, this.title);

  @override
  bool operator ==(Object other) =>
      other is Entry && other.date == date && other.kind == kind && other.status == status && other.title == title;

  @override
  int get hashCode => Object.hash(date, kind, status, title);

  @override
  String toString() => 'Entry($date, $kind, $status, $title)';
}

class Question {
  final LocalDate date;
  final Kind kind;
  final String? title;

  const Question(this.date, this.kind, this.title);

  String text(LocalDate today) {
    final what = title != null ? 'la „$title”' : 'la antrenament';
    return date == today ? 'Ai fost azi $what?' : 'Ai fost $what ${formatDay(date)}?';
  }

  @override
  bool operator ==(Object other) =>
      other is Question && other.date == date && other.kind == kind && other.title == title;

  @override
  int get hashCode => Object.hash(date, kind, title);
}

/// A timed event from the phone's calendar. [start] and [end] are local times.
class CalendarEvent {
  final String title;
  final DateTime start;
  final DateTime end;

  const CalendarEvent(this.title, this.start, this.end);
}

/// [scheduled] counts every session in the period, past and future, so the user sees how many they
/// attended out of all of them. [percent] only uses answered days, so it stays fair mid-month.
class Stats {
  final int present;
  final int absent;
  final int scheduled;

  const Stats(this.present, this.absent, this.scheduled);

  int get answered => present + absent;
  int get percent => answered == 0 ? 0 : (present * 100 / answered).round();
}

/// "1 antrenament", "13 antrenamente", "20 de antrenamente" (Romanian needs "de" from 20 up).
String trainingCount(int n) {
  if (n == 1) return '1 antrenament';
  if (n % 100 >= 20 || (n >= 100 && n % 100 == 0)) return '$n de antrenamente';
  return '$n antrenamente';
}

abstract final class Schedule {
  static const trainingStart = LocalTime(20, 0);
  static const trainingEnd = LocalTime(21, 0);

  /// The calendar is checked one hour before training starts.
  static final conflictCheckTime = trainingStart.minusHours(1);

  static bool isTrainingDay(LocalDate date) =>
      date.weekday == DateTime.monday || date.weekday == DateTime.wednesday || date.weekday == DateTime.friday;

  /// Only a plain training day with nothing recorded yet is checked: a vacation, an answer or a
  /// stage/exam (whose hours aren't known) all skip it.
  static bool checksCalendar(List<Entry> entries, LocalDate day) =>
      isTrainingDay(day) && !entries.any((e) => e.date == day);

  /// Events that overlap [day]'s training, earliest first.
  static List<CalendarEvent> conflicts(List<CalendarEvent> events, LocalDate day) {
    final start = day.atTime(trainingStart);
    final end = day.atTime(trainingEnd);
    return events.where((e) => e.start.isBefore(end) && e.end.isAfter(start)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  static String conflictQuestion(List<CalendarEvent> conflicts, LocalDate day) {
    final first = conflicts.first;
    final time = LocalDate.fromDateTime(first.start) == day ? ' la ${formatTime(first.start)}' : '';
    final n = conflicts.length - 1;
    final others = switch (n) {
      0 => '',
      1 => ' și încă un eveniment',
      _ => ' și încă $n evenimente',
    };
    return 'Ai „${first.title}”$time$others. Mai mergi la antrenament azi?';
  }

  /// Everything still unanswered up to and including [today], oldest first: planned events, plus
  /// every training day since [trackingStart] with no row. A day stays here until it is answered,
  /// which is what makes a missed Monday come back on Tuesday (and later, if still ignored).
  static List<Question> pending(List<Entry> entries, LocalDate trackingStart, LocalDate today) {
    final recorded = {for (final e in entries) e.date};
    final questions = [
      for (final e in entries)
        if (e.status == null && !e.date.isAfter(today)) Question(e.date, e.kind, e.title),
    ];
    for (var day = trackingStart; !day.isAfter(today); day = day.plusDays(1)) {
      if (isTrainingDay(day) && !recorded.contains(day)) questions.add(Question(day, Kind.training, null));
    }
    // List.sort isn't stable, unlike Kotlin's sortedBy; that's fine because each date appears once.
    questions.sort((a, b) => a.date.compareTo(b.date));
    return questions;
  }

  /// The questions to actually ask at [now]. Today's only counts from [questionTime] onwards,
  /// because before that the training may not have happened yet.
  static List<Question> due(List<Entry> entries, LocalDate trackingStart, DateTime now, LocalTime questionTime) {
    final today = LocalDate.fromDateTime(now);
    final todayIsDue = !LocalTime.fromDateTime(now).isBefore(questionTime);
    return pending(entries, trackingStart, today).where((q) => q.date != today || todayIsDue).toList();
  }

  /// Stages and exams after [today], soonest first.
  static List<Entry> upcomingEvents(List<Entry> entries, LocalDate today) =>
      entries.where((e) => e.kind != Kind.training && e.kind != Kind.vacation && e.date.isAfter(today)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  /// The next regular training after [today], skipping days already marked as not held (vacation included).
  static LocalDate nextTraining(List<Entry> entries, LocalDate today) {
    final byDate = {for (final e in entries) e.date: e};
    var day = today.plusDays(1);
    while (!isTrainingDay(day) || byDate[day]?.status == Status.notHeld) {
      day = day.plusDays(1);
    }
    return day;
  }

  /// Statistics for [from]..[to] inclusive. A day is a session when it is a regular training day or
  /// has a stage, exam or answer, unless it was not held. Days before the first recorded day are
  /// left out, since there is no data for them.
  static Stats stats(List<Entry> entries, LocalDate from, LocalDate to) {
    final byDate = {for (final e in entries) e.date: e};
    final firstKnown = entries.isEmpty ? from : entries.map((e) => e.date).reduce((a, b) => a.isBefore(b) ? a : b);
    var present = 0;
    var absent = 0;
    var scheduled = 0;
    for (var day = from.isAfter(firstKnown) ? from : firstKnown; !day.isAfter(to); day = day.plusDays(1)) {
      final entry = byDate[day];
      if (entry?.status == Status.present) present++;
      if (entry?.status == Status.absent) absent++;
      final isSession = entry?.status != Status.notHeld && (entry != null || isTrainingDay(day));
      if (isSession) scheduled++;
    }
    return Stats(present, absent, scheduled);
  }

  static Stats monthStats(List<Entry> entries, YearMonth month) =>
      stats(entries, month.atDay(1), month.atEndOfMonth());

  static Stats yearStats(List<Entry> entries, int year) => stats(entries, LocalDate(year, 1, 1), LocalDate(year, 12, 31));
}
