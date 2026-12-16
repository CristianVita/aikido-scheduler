// Port of the Kotlin app's data/Store.kt: same database schema (tables `entries` and `meta`), same
// stored values, same rules for what each change does to the rows.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/schedule.dart';
import 'backup.dart';

class BackupStatus {
  final String? uri;
  final DateTime? lastSuccess;
  final bool failed;

  const BackupStatus(this.uri, this.lastSuccess, this.failed);
}

/// Single store shared by the whole app. [entries], [program] and [backupStatus] notify listeners on
/// every change, so the UI redraws as soon as an answer is saved.
///
/// Meta values are cached in memory, so the settings read synchronously; every write is async.
class Store {
  static const _keyTrackingStart = 'tracking_start';
  static const _keyReminderTime = 'reminder_time';
  static const _keyBackupUri = 'backup_uri';
  static const _keyBackupLast = 'backup_last';
  static const _keyBackupFailed = 'backup_failed';
  static const _keyCalendarCheck = 'calendar_check';
  static const _keyProgram = 'program';
  static const _keyAskedOn = 'asked_on';
  static const _keyConflictAnswered = 'conflict_answered_on';
  static const defaultReminderTime = LocalTime(21, 0);

  final Database _db;
  final Map<String, String> _meta;
  final ValueNotifier<List<Entry>> entries;
  final ValueNotifier<BackupStatus> backupStatus;
  final ValueNotifier<Program> program;

  Store._(this._db, this._meta, List<Entry> initial)
      : entries = ValueNotifier(initial),
        backupStatus = ValueNotifier(const BackupStatus(null, null, false)),
        program = ValueNotifier(_readProgram(_meta)) {
    backupStatus.value = _readBackupStatus();
    _readConflictAnswered();
  }

  static Future<Store>? _instance;

  /// What a new database starts from: the bundled history, or, when that is the empty template, a
  /// history that begins on [today], so nobody is asked about days before they installed the app.
  static String seed(String bundled, LocalDate today) {
    final history = BackupCodec.decode(bundled);
    return history.entries.isEmpty ? BackupCodec.encode(Backup(today, const [])) : bundled;
  }

  /// The app's store, in `aikido.db`, filled from [seed] the first time.
  static Future<Store> get instance => _instance ??= () async {
        final path = p.join(await getDatabasesPath(), 'aikido.db');
        return open(
          path,
          loadHistory: () async =>
              seed(await rootBundle.loadString('assets/history.json'), LocalDate.fromDateTime(DateTime.now())),
        );
      }();

  /// Opens (or creates) the database at [path]. [loadHistory] gives the backup-format JSON that a
  /// new database starts from. [factory] is only for tests, which run without a device.
  static Future<Store> open(
    String path, {
    required Future<String> Function() loadHistory,
    DatabaseFactory? factory,
  }) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE entries (date TEXT PRIMARY KEY, kind TEXT NOT NULL, status TEXT, title TEXT)',
          );
          await db.execute('CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
          await _writeBackup(db, BackupCodec.decode(await loadHistory()));
        },
      ),
    );
    return Store._(db, await _readMeta(db), await _readEntries(db));
  }

  static Future<Map<String, String>> _readMeta(Database db) async => {
        for (final row in await db.query('meta')) row['key'] as String: row['value'] as String,
      };

  Future<void> close() => _db.close();

  /// Reads the database again, after another isolate (a notification button, an alarm) changed it.
  Future<void> reload() async {
    _meta
      ..clear()
      ..addAll(await _readMeta(_db));
    program.value = _readProgram(_meta);
    _readConflictAnswered();
    await _refresh();
    backupStatus.value = _readBackupStatus();
  }

  LocalDate get trackingStart => LocalDate.parse(_meta[_keyTrackingStart]!);

  LocalTime get reminderTime {
    final text = _meta[_keyReminderTime];
    return text == null ? defaultReminderTime : LocalTime.parse(text);
  }

  Future<void> setReminderTime(LocalTime value) => _setMeta(_keyReminderTime, value.toString());

  /// Whether to look for calendar events that clash with training. Off until the user turns it on.
  bool get calendarCheck => _meta[_keyCalendarCheck] == '1';

  Future<void> setCalendarCheck(bool value) => _setMeta(_keyCalendarCheck, value ? '1' : '0');

  Future<void> setProgram(Program value) async {
    await _setMeta(_keyProgram, jsonEncode(BackupCodec.programToJson(value)));
    program.value = value;
  }

  static Program _readProgram(Map<String, String> meta) {
    final text = meta[_keyProgram];
    return text == null ? Program.standard : BackupCodec.programFromJson(jsonDecode(text));
  }

  /// The day whose question moment was last handled by a notification. Not part of the backup.
  LocalDate? get askedOn {
    final text = _meta[_keyAskedOn];
    return text == null ? null : LocalDate.parse(text);
  }

  Future<void> setAskedOn(LocalDate value) => _setMeta(_keyAskedOn, value.toString());

  /// The last day whose "are you still going?" got an answer. Not part of the backup.
  final ValueNotifier<LocalDate?> conflictAnsweredOn = ValueNotifier(null);

  /// "Merg" records nothing about the day, the usual question still comes; "Nu merg" is an absence.
  Future<void> answerConflict(LocalDate date, {required bool going}) async {
    await _setMeta(_keyConflictAnswered, date.toString());
    conflictAnsweredOn.value = date;
    if (!going) await setStatus(date, Status.absent);
  }

  void _readConflictAnswered() {
    final text = _meta[_keyConflictAnswered];
    conflictAnsweredOn.value = text == null ? null : LocalDate.parse(text);
  }

  /// Records or clears the answer for a day. A plain training row with no answer is removed.
  Future<void> setStatus(LocalDate date, Status? status) async {
    final current = _entry(date);
    final kind = current?.kind ?? Kind.training;
    if (status == null && kind == Kind.training) {
      await _delete(_db, date);
    } else {
      await _insert(_db, Entry(date, kind, status, current?.title));
    }
    await _refresh();
  }

  /// Adds or edits a stage or exam on each day of a range, keeping answers already given.
  Future<void> putEvent(LocalDate from, LocalDate to, Kind kind, String title) async {
    await _db.transaction((txn) async {
      for (var day = from; !day.isAfter(to); day = day.plusDays(1)) {
        await _insert(txn, Entry(day, kind, _entry(day)?.status, title));
      }
    });
    await _refresh();
  }

  /// Removes the event label. An answer stays only if the day is a regular training anyway.
  Future<void> removeEvent(LocalDate date) async {
    final current = _entry(date);
    if (current == null) return;
    if (current.status != null && program.value.isTrainingDay(date)) {
      await _insert(_db, Entry(date, Kind.training, current.status, null));
    } else {
      await _delete(_db, date);
    }
    await _refresh();
  }

  /// Marks every day in [from]..[to] as vacation: no question is ever asked about these days (not
  /// even later), and they don't count in statistics. Overwrites any existing answer or event on
  /// those days.
  Future<void> setVacation(LocalDate from, LocalDate to) async {
    await _db.transaction((txn) async {
      for (var day = from; !day.isAfter(to); day = day.plusDays(1)) {
        await _insert(txn, Entry(day, Kind.vacation, Status.notHeld, 'Vacanță'));
      }
    });
    await _refresh();
  }

  /// Clears the whole vacation block that [date] belongs to (every contiguous vacation day around
  /// it), so those days can be asked about normally again.
  Future<void> removeVacation(LocalDate date) async {
    if (_entry(date)?.kind != Kind.vacation) return;
    var start = date;
    while (_entry(start.plusDays(-1))?.kind == Kind.vacation) {
      start = start.plusDays(-1);
    }
    var end = date;
    while (_entry(end.plusDays(1))?.kind == Kind.vacation) {
      end = end.plusDays(1);
    }
    await _db.transaction((txn) async {
      for (var day = start; !day.isAfter(end); day = day.plusDays(1)) {
        await _delete(txn, day);
      }
    });
    await _refresh();
  }

  String exportBackup() => BackupCodec.encode(Backup(trackingStart, entries.value, program.value));

  /// Replaces every entry, the tracking start and the program with the backup's. Throws, changing nothing, if
  /// [text] is not a valid backup.
  Future<void> importBackup(String text) async {
    final backup = BackupCodec.decode(text);
    await _db.transaction((txn) async {
      await txn.delete('entries');
      await txn.delete('meta', where: 'key = ?', whereArgs: [_keyProgram]);
      await _writeBackup(txn, backup);
    });
    _meta
      ..clear()
      ..addAll(await _readMeta(_db));
    program.value = backup.program;
    await _refresh();
  }

  /// Sets the automatic backup file, or turns automatic backups off when null.
  Future<void> setBackupTarget(String? uri) async {
    await _db.delete(
      'meta',
      where: 'key IN (?, ?, ?)',
      whereArgs: [_keyBackupUri, _keyBackupLast, _keyBackupFailed],
    );
    _meta
      ..remove(_keyBackupUri)
      ..remove(_keyBackupLast)
      ..remove(_keyBackupFailed);
    if (uri != null) await _setMeta(_keyBackupUri, uri);
    backupStatus.value = _readBackupStatus();
  }

  Future<void> recordBackupResult(bool success) async {
    if (success) {
      await _setMeta(_keyBackupLast, DateTime.now().toIso8601String());
      await _db.delete('meta', where: 'key = ?', whereArgs: [_keyBackupFailed]);
      _meta.remove(_keyBackupFailed);
    } else {
      await _setMeta(_keyBackupFailed, '1');
    }
    backupStatus.value = _readBackupStatus();
  }

  BackupStatus _readBackupStatus() {
    final last = _meta[_keyBackupLast];
    return BackupStatus(
      _meta[_keyBackupUri],
      last == null ? null : DateTime.parse(last),
      _meta.containsKey(_keyBackupFailed),
    );
  }

  Entry? _entry(LocalDate date) {
    for (final e in entries.value) {
      if (e.date == date) return e;
    }
    return null;
  }

  Future<void> _refresh() async {
    entries.value = await _readEntries(_db);
  }

  Future<void> _setMeta(String key, String value) async {
    await _db.insert('meta', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    _meta[key] = value;
  }

  static Future<void> _writeBackup(DatabaseExecutor db, Backup backup) async {
    for (final entry in backup.entries) {
      await _insert(db, entry);
    }
    await db.insert(
      'meta',
      {'key': _keyTrackingStart, 'value': backup.trackingStart.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (backup.program != Program.standard) {
      await db.insert(
        'meta',
        {'key': _keyProgram, 'value': jsonEncode(BackupCodec.programToJson(backup.program))},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  static Future<void> _insert(DatabaseExecutor db, Entry entry) => db.insert(
        'entries',
        {
          'date': entry.date.toString(),
          'kind': kindNames[entry.kind],
          'status': entry.status == null ? null : statusNames[entry.status],
          'title': entry.title,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  static Future<void> _delete(DatabaseExecutor db, LocalDate date) =>
      db.delete('entries', where: 'date = ?', whereArgs: [date.toString()]);

  static Future<List<Entry>> _readEntries(DatabaseExecutor db) async => [
        for (final row in await db.rawQuery('SELECT date, kind, status, title FROM entries ORDER BY date'))
          Entry(
            LocalDate.parse(row['date'] as String),
            kindFromName(row['kind'] as String),
            row['status'] == null ? null : statusFromName(row['status'] as String),
            row['title'] as String?,
          ),
      ];
}
