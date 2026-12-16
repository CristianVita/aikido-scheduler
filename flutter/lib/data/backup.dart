// Port of the Kotlin app's data/Backup.kt. The file format must stay identical, so a backup made by
// the Kotlin app restores here and the other way round: enum names are written as Kotlin writes them
// (TRAINING, NOT_HELD …), not as Dart's camelCase names.
import 'dart:convert';

import '../domain/schedule.dart';

class Backup {
  final LocalDate trackingStart;
  final List<Entry> entries;
  final Program program;

  const Backup(this.trackingStart, this.entries, [this.program = Program.standard]);

  @override
  bool operator ==(Object other) =>
      other is Backup && other.trackingStart == trackingStart && other.program == program && _sameList(other.entries, entries);

  @override
  int get hashCode => Object.hash(trackingStart, program, Object.hashAll(entries));

  @override
  String toString() => 'Backup($trackingStart, $entries, $program)';
}

bool _sameList(List<Entry> a, List<Entry> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Names used in backups and in the database, shared with the Kotlin app.
const Map<Kind, String> kindNames = {
  Kind.training: 'TRAINING',
  Kind.stage: 'STAGE',
  Kind.exam: 'EXAM',
  Kind.vacation: 'VACATION',
};

const Map<Status, String> statusNames = {
  Status.present: 'PRESENT',
  Status.absent: 'ABSENT',
  Status.notHeld: 'NOT_HELD',
};

Kind kindFromName(String name) => _lookup(kindNames, name, 'kind');

Status statusFromName(String name) => _lookup(statusNames, name, 'status');

T _lookup<T>(Map<T, String> names, String name, String what) {
  for (final MapEntry(:key, :value) in names.entries) {
    if (value == name) return key;
  }
  throw FormatException('Unknown $what: $name');
}

/// The backup file format, also used by the bundled assets/history.json.
abstract final class BackupCodec {
  static String encode(Backup backup) {
    final rows = [...backup.entries]..sort((a, b) => a.date.compareTo(b.date));
    return const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'trackingStart': backup.trackingStart.toString(),
      'entries': [
        for (final entry in rows)
          {
            'date': entry.date.toString(),
            'kind': kindNames[entry.kind],
            'status': entry.status == null ? null : statusNames[entry.status],
            'title': entry.title,
          },
      ],
      // Left out while the program was never changed, so such a file is exactly what it used to be.
      // The Kotlin app ignores it.
      if (backup.program != Program.standard) 'program': programToJson(backup.program),
    });
  }

  static List<Object> programToJson(Program program) => [
        for (final period in program.periods)
          {
            'from': period.from?.toString(),
            'days': [
              for (final day in period.days.keys.toList()..sort())
                {'day': day, 'start': '${period.days[day]!.start}', 'end': '${period.days[day]!.end}'},
            ],
          },
      ];

  /// Null (no program in the file) means the standard one.
  static Program programFromJson(Object? json) {
    if (json == null) return Program.standard;
    if (json is! List) throw const FormatException('Program is not a list');
    return Program([for (final period in json) _period(period)]);
  }

  static Period _period(Object? json) {
    if (json is! Map<String, dynamic>) throw const FormatException('Program period is not a JSON object');
    final rows = json['days'];
    if (rows is! List) throw const FormatException('Program period has no days');
    final days = <int, Slot>{};
    for (final row in rows) {
      if (row is! Map<String, dynamic>) throw const FormatException('Program day is not a JSON object');
      final day = row['day'];
      if (day is! int || days.containsKey(day)) throw const FormatException('Invalid program day');
      days[day] = Slot(LocalTime.parse(_string(row, 'start')), LocalTime.parse(_string(row, 'end')));
    }
    return Period(json['from'] == null ? null : LocalDate.parse(_string(json, 'from')), days);
  }

  /// Throws on anything malformed, so a bad file never replaces existing data.
  static Backup decode(String text) {
    final root = jsonDecode(text);
    if (root is! Map<String, dynamic>) throw const FormatException('Backup is not a JSON object');
    final rows = root['entries'];
    if (rows is! List) throw const FormatException('Backup has no entries');
    final entries = [
      for (final row in rows)
        if (row is Map<String, dynamic>)
          Entry(
            LocalDate.parse(_string(row, 'date')),
            kindFromName(_string(row, 'kind')),
            row['status'] == null ? null : statusFromName(_string(row, 'status')),
            row['title'] == null ? null : _string(row, 'title'),
          )
        else
          throw const FormatException('Backup entry is not a JSON object'),
    ];
    return Backup(LocalDate.parse(_string(root, 'trackingStart')), entries, programFromJson(root['program']));
  }

  static String _string(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String) throw FormatException('Missing or invalid "$key"');
    return value;
  }
}
