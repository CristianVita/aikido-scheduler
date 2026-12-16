// Backup format and database tests. The first two are ported from the Kotlin ScheduleTest.kt; the
// rest check compatibility with the Kotlin app's backups and the Store rules from Store.kt.
import 'dart:io';

import 'package:antrenamente/data/backup.dart';
import 'package:antrenamente/data/store.dart';
import 'package:antrenamente/domain/schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final start = LocalDate(2026, 11, 3); // Tuesday
  final wed = LocalDate(2026, 11, 4);
  final thu = LocalDate(2026, 11, 5);
  final fri = LocalDate(2026, 11, 6);
  final sat = LocalDate(2026, 11, 7);
  final sun = LocalDate(2026, 11, 8);
  final mon = LocalDate(2026, 11, 9);

  Entry answered(LocalDate date) => Entry(date, Kind.training, Status.present, null);

  group('BackupCodec', () {
    test('backup round trip keeps every field', () {
      final backup = Backup(start, [
        answered(wed),
        Entry(fri, Kind.training, Status.notHeld, null),
        Entry(sat, Kind.stage, null, 'Stagiu „Dorin” Marchis'),
      ]);
      expect(BackupCodec.decode(BackupCodec.encode(backup)), backup);
    });

    test('malformed backup is rejected', () {
      expect(
        () => BackupCodec.decode('{"trackingStart":"2026-11-03","entries":[{"date":"nope"}]}'),
        throwsFormatException,
      );
    });

    test('reads a backup written by the Kotlin app', () {
      final text = File('test/fixtures/kotlin_backup.json').readAsStringSync();
      expect(
        BackupCodec.decode(text),
        Backup(start, [
          answered(wed),
          Entry(fri, Kind.training, Status.notHeld, null),
          Entry(sat, Kind.stage, null, 'Stagiu „Dorin” Marchis 1/2'),
          Entry(mon, Kind.exam, Status.absent, 'Examen'),
          Entry(LocalDate(2026, 11, 11), Kind.vacation, Status.notHeld, 'Vacanță'),
        ]),
      );
    });

    test('writes the same layout as the Kotlin app', () {
      final kotlin = File('test/fixtures/kotlin_backup.json').readAsStringSync();
      // Android's org.json escapes "/" as "\/"; both forms are the same JSON string.
      expect(BackupCodec.encode(BackupCodec.decode(kotlin)), kotlin.trim().replaceAll(r'\/', '/'));
    });

    test('entries are written sorted by date', () {
      final text = BackupCodec.encode(Backup(start, [answered(fri), answered(wed)]));
      expect(text.indexOf('2026-11-04') < text.indexOf('2026-11-06'), isTrue);
    });

    test('unknown kind, status or missing trackingStart are rejected', () {
      for (final bad in [
        '{"trackingStart":"2026-11-03","entries":[{"date":"2026-11-04","kind":"PARTY"}]}',
        '{"trackingStart":"2026-11-03","entries":[{"date":"2026-11-04","kind":"TRAINING","status":"notHeld"}]}',
        '{"entries":[]}',
        '{"trackingStart":"2026-11-03"}',
        '[]',
        'not json',
      ]) {
        expect(() => BackupCodec.decode(bad), throwsFormatException, reason: bad);
      }
    });

    test('the program is written only once changed, and reads back', () {
      const morning = Slot(LocalTime(9, 0), LocalTime(10, 30));
      final program = Program.standard.withPeriod(mon, {DateTime.tuesday: morning});
      final backup = Backup(start, [answered(wed)], program);
      final text = BackupCodec.encode(backup);
      expect(text, contains('"program"'));
      expect(BackupCodec.decode(text), backup);
      expect(BackupCodec.encode(Backup(start, [answered(wed)])), isNot(contains('"program"')));
    });

    test('a broken program is rejected', () {
      const usual = '{"from":null,"days":[{"day":1,"start":"20:00","end":"21:00"}]}';
      for (final bad in [
        '{}',
        '[]',
        '[{"from":"2026-11-09","days":[{"day":1,"start":"20:00","end":"21:00"}]}]',
        '[$usual,$usual]',
        '[{"from":null,"days":[]}]',
        '[{"from":null,"days":[{"day":8,"start":"20:00","end":"21:00"}]}]',
        '[{"from":null,"days":[{"day":1,"start":"21:00","end":"20:00"}]}]',
        '[{"from":null,"days":[{"day":1,"start":"20:00","end":"25:00"}]}]',
      ]) {
        expect(
          () => BackupCodec.decode('{"trackingStart":"2026-11-03","entries":[],"program":$bad}'),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('bundled history template is a valid backup', () {
      final backup = BackupCodec.decode(File('assets/history.json').readAsStringSync());
      expect(backup.entries, isEmpty);
    });
  });

  group('Store', () {
    sqfliteFfiInit();
    late Store store;

    Future<Store> openStore([String history = '{"trackingStart":"2026-11-03","entries":[]}']) =>
        Store.open(inMemoryDatabasePath, loadHistory: () async => history, factory: databaseFactoryFfiNoIsolate);

    setUp(() async => store = await openStore());
    tearDown(() => store.close());

    test('new database starts from the history file', () async {
      await store.close();
      store = await openStore(BackupCodec.encode(Backup(wed, [answered(fri)])));
      expect(store.trackingStart, wed);
      expect(store.entries.value, [answered(fri)]);
    });

    test('an empty bundled history starts on the day of the install', () {
      const template = '{"version":1,"trackingStart":"2026-11-03","entries":[]}';
      expect(BackupCodec.decode(Store.seed(template, fri)), Backup(fri, const []));
      final filled = BackupCodec.encode(Backup(wed, [answered(fri)]));
      expect(Store.seed(filled, thu), filled);
    });

    test('settings have defaults and are saved', () async {
      expect(store.reminderTime, const LocalTime(21, 0));
      expect(store.calendarCheck, isFalse);
      await store.setReminderTime(const LocalTime(20, 45));
      await store.setCalendarCheck(true);
      expect(store.reminderTime, const LocalTime(20, 45));
      expect(store.calendarCheck, isTrue);
    });

    test('clearing an answer removes a plain training row', () async {
      await store.setStatus(wed, Status.present);
      expect(store.entries.value, [answered(wed)]);
      await store.setStatus(wed, null);
      expect(store.entries.value, isEmpty);
    });

    test('clearing an answer keeps the event', () async {
      await store.putEvent(sat, sun, Kind.stage, 'Stagiu');
      await store.setStatus(sat, Status.present);
      await store.setStatus(sat, null);
      expect(store.entries.value, [
        Entry(sat, Kind.stage, null, 'Stagiu'),
        Entry(sun, Kind.stage, null, 'Stagiu'),
      ]);
    });

    test('putEvent keeps answers already given', () async {
      await store.setStatus(fri, Status.absent);
      await store.putEvent(thu, fri, Kind.exam, 'Examen');
      expect(store.entries.value, [
        Entry(thu, Kind.exam, null, 'Examen'),
        Entry(fri, Kind.exam, Status.absent, 'Examen'),
      ]);
    });

    test('removeEvent keeps the answer only on a regular training day', () async {
      await store.putEvent(fri, sat, Kind.stage, 'Stagiu');
      await store.setStatus(fri, Status.present);
      await store.setStatus(sat, Status.present);
      await store.removeEvent(fri);
      await store.removeEvent(sat);
      expect(store.entries.value, [answered(fri)]);
    });

    test('vacation overwrites days and is removed as a whole block', () async {
      await store.setStatus(wed, Status.present);
      await store.setVacation(wed, fri);
      await store.setVacation(mon, mon); // separate block, after a gap
      expect(store.entries.value.map((e) => e.kind).toSet(), {Kind.vacation});
      expect(store.entries.value.every((e) => e.status == Status.notHeld), isTrue);

      await store.removeVacation(thu);
      expect(store.entries.value, [Entry(mon, Kind.vacation, Status.notHeld, 'Vacanță')]);
    });

    test('removeVacation ignores other days', () async {
      await store.setStatus(wed, Status.present);
      await store.removeVacation(wed);
      expect(store.entries.value, [answered(wed)]);
    });

    test('import replaces everything, export gives the same backup back', () async {
      await store.setStatus(mon, Status.absent);
      final text = File('test/fixtures/kotlin_backup.json').readAsStringSync();
      await store.importBackup(text);
      expect(store.trackingStart, start);
      expect(BackupCodec.decode(store.exportBackup()), BackupCodec.decode(text));
    });

    test('the program is saved, exported, and replaced by a restore', () async {
      const morning = Slot(LocalTime(9, 0), LocalTime(10, 30));
      final changed = Program.standard.withPeriod(mon, {DateTime.tuesday: morning});
      expect(store.program.value, Program.standard);
      await store.setProgram(changed);
      await store.reload();
      expect(store.program.value, changed);
      final text = store.exportBackup();

      // A copy without a program, as the Kotlin app writes it, goes back to the usual one.
      await store.importBackup('{"trackingStart":"2026-11-03","entries":[]}');
      await store.reload();
      expect(store.program.value, Program.standard);

      await store.importBackup(text);
      expect(store.program.value, changed);
      await store.reload();
      expect(store.program.value, changed);
    });

    test('removeEvent follows the program of that day', () async {
      const morning = Slot(LocalTime(9, 0), LocalTime(10, 30));
      await store.setProgram(Program.standard.withPeriod(sat, {DateTime.saturday: morning}));
      await store.putEvent(sat, sat, Kind.stage, 'Stagiu');
      await store.setStatus(sat, Status.present);
      await store.removeEvent(sat);
      expect(store.entries.value, [answered(sat)]);
    });

    test('a bad backup changes nothing', () async {
      await store.setStatus(wed, Status.present);
      await expectLater(store.importBackup('{"entries":[]}'), throwsFormatException);
      expect(store.entries.value, [answered(wed)]);
      expect(store.trackingStart, start);
    });

    test('backup status follows target and results', () async {
      expect(store.backupStatus.value.uri, isNull);
      await store.setBackupTarget('content://file');
      await store.recordBackupResult(false);
      expect(store.backupStatus.value.failed, isTrue);
      await store.recordBackupResult(true);
      expect(store.backupStatus.value.failed, isFalse);
      expect(store.backupStatus.value.lastSuccess, isNotNull);
      await store.setBackupTarget(null);
      final status = store.backupStatus.value;
      expect([status.uri, status.lastSuccess, status.failed], [null, null, false]);
    });

    test('listeners hear about every change', () async {
      var calls = 0;
      store.entries.addListener(() => calls++);
      await store.setStatus(wed, Status.present);
      await store.setVacation(fri, fri);
      expect(calls, 2);
    });
  });

  test('an answer about a clashing event is remembered after a restart', () async {
    final folder = await Directory.systemTemp.createTemp('aikido');
    addTearDown(() => folder.delete(recursive: true));
    Future<Store> open() => Store.open('${folder.path}/a.db',
        loadHistory: () async => '{"version": 1, "trackingStart": "2026-11-02", "entries": []}',
        factory: databaseFactoryFfi);
    var store = await open();
    await store.answerConflict(LocalDate(2026, 11, 4), going: true);
    await store.close();
    store = await open();
    expect(store.conflictAnsweredOn.value, LocalDate(2026, 11, 4));
    expect(store.entries.value, isEmpty);
    await store.close();
  });
}
