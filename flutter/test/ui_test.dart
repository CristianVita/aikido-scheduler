// Widget tests for the screens, on a real Store over an in-memory database.
import 'package:antrenamente/data/backup_files.dart';
import 'package:antrenamente/data/store.dart';
import 'package:antrenamente/domain/schedule.dart';
import 'package:antrenamente/ui/app.dart';
import 'package:antrenamente/ui/calendar_screen.dart';
import 'package:antrenamente/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeFiles implements BackupFiles {
  String? toPick;
  String? saved;

  @override
  Future<bool> save(String name, String text) async {
    saved = text;
    return true;
  }

  @override
  Future<String?> pick() async => toPick;
}

// 2026-11-02 is a Monday, 11-04 a Wednesday, 11-06 a Friday.
const history = '{"version": 1, "trackingStart": "2026-11-02", "entries": []}';

void main() {
  sqfliteFfiInit();

  late Store store;
  late FakeFiles files;

  setUp(() async {
    store = await Store.open(inMemoryDatabasePath, loadHistory: () async => history, factory: databaseFactoryFfiNoIsolate);
    files = FakeFiles();
  });
  tearDown(() => store.close());

  Future<void> start(WidgetTester tester, DateTime now) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AikidoApp(store: store, files: files, clock: () => now));
    await tester.pumpAndSettle();
  }

  // Database writes finish outside the test's fake clock, one step per round.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    for (var round = 0; round < 5; round++) {
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await tester.pumpAndSettle();
  }

  Entry? entry(int day) => store.entries.value.where((e) => e.date == LocalDate(2026, 11, day)).firstOrNull;

  testWidgets('home asks about past days and waits until the set hour for today', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 10));
    expect(find.text('Ai fost la antrenament luni, 2 noiembrie?'), findsOneWidget);
    expect(find.text('Azi ai antrenament'), findsOneWidget);
    expect(find.text('Te întreb cum a fost după ora 21:00.'), findsOneWidget);

    await tap(tester, find.text('Am fost'));
    expect(entry(2)?.status, Status.present);
    expect(find.text('Ai fost la antrenament luni, 2 noiembrie?'), findsNothing);
    expect(find.text('100%'), findsNWidgets(2));
  });

  testWidgets('calendar day dialog answers and clears a day', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 10));
    await tap(tester, find.text('Calendar'));
    expect(find.text('Noiembrie 2026'), findsOneWidget);

    await tap(tester, find.byKey(ValueKey(LocalDate(2026, 11, 2))));
    await tap(tester, find.widgetWithText(FilterChip, 'N-am fost'));
    expect(entry(2)?.status, Status.absent);
    await tap(tester, find.text('Șterge răspunsul'));
    expect(entry(2), isNull);
  });

  testWidgets('an exam is added with the button, shown gold, and removed', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 10));
    await tap(tester, find.text('Calendar'));
    await tap(tester, find.byType(FloatingActionButton));
    await tap(tester, find.widgetWithText(FilterChip, 'Examen'));
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Salvează')).onPressed, isNull);
    await tester.enterText(find.byType(TextField), ' 5 kyu ');
    await tester.pump();
    await tap(tester, find.text('Salvează'));
    expect(entry(4), Entry(LocalDate(2026, 11, 4), Kind.exam, null, '5 kyu'));

    final cell = find.byKey(ValueKey(LocalDate(2026, 11, 4)));
    expect(tester.widget<Material>(find.descendant(of: cell, matching: find.byType(Material))).color, examColor);

    await tap(tester, cell);
    await tap(tester, find.text('Șterge stagiul sau examenul'));
    expect(entry(4), isNull);
  });

  testWidgets('a vacation is saved from the dialog and removed from its day', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 22));
    await tap(tester, find.byType(FloatingActionButton));
    await tap(tester, find.widgetWithText(FilterChip, 'Vacanță'));
    await tap(tester, find.text('Salvează'));
    expect(entry(4)?.kind, Kind.vacation);
    expect(find.text('Ai fost azi la antrenament?'), findsNothing);

    await tap(tester, find.text('Calendar'));
    final cell = find.byKey(ValueKey(LocalDate(2026, 11, 4)));
    expect(tester.widget<DayCell>(cell).entry?.kind, Kind.vacation);
    await tap(tester, cell);
    await tap(tester, find.text('Șterge vacanța'));
    expect(entry(4), isNull);
  });

  testWidgets('settings saves a copy and restores one only after confirmation', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 10));
    await tap(tester, find.text('Setări'));
    await tap(tester, find.text('Salvează o copie'));
    expect(files.saved, contains('"trackingStart": "2026-11-02"'));

    files.toPick = '{"version": 1, "trackingStart": "2026-11-03", "entries": '
        '[{"date": "2026-11-04", "kind": "TRAINING", "status": "PRESENT", "title": null}]}';
    await tap(tester, find.text('Restaurează dintr-o copie'));
    await tap(tester, find.text('Renunță'));
    expect(entry(4), isNull);

    await tap(tester, find.text('Restaurează dintr-o copie'));
    await tap(tester, find.text('Înlocuiește'));
    expect(entry(4)?.status, Status.present);
    expect(find.text('Datele au fost restaurate'), findsOneWidget);
  });

  testWidgets('an invalid copy changes nothing', (tester) async {
    await start(tester, DateTime(2026, 11, 4, 10));
    await tap(tester, find.text('Setări'));
    files.toPick = 'not json';
    await tap(tester, find.text('Restaurează dintr-o copie'));
    await tap(tester, find.text('Înlocuiește'));
    expect(find.text('Fișierul nu este o copie validă'), findsOneWidget);
    expect(store.trackingStart, LocalDate(2026, 11, 2));
  });
}
