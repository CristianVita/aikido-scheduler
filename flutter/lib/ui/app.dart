// Port of the Kotlin app's ui/AikidoApp.kt: the theme, the three tabs and the add button.
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/auto_backup.dart';
import '../data/backup_files.dart';
import '../data/store.dart';
import '../domain/schedule.dart';
import '../reminder/reminders.dart';
import 'calendar_screen.dart';
import 'dialogs.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

class AikidoApp extends StatelessWidget {
  final Store store;
  final BackupFiles files;
  final Reminders reminders;

  /// Null where there is no automatic backup (iOS).
  final AutoBackup? autoBackup;

  /// Asks for access to the phone's calendar. Null hides the calendar check.
  final Future<bool> Function()? requestCalendar;

  /// The clock, replaced in tests.
  final DateTime Function() clock;

  const AikidoApp({
    super.key,
    required this.store,
    this.files = const PickerBackupFiles(),
    this.reminders = const NoReminders(),
    this.autoBackup,
    this.requestCalendar,
    this.clock = DateTime.now,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Antrenamente Aikido',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      locale: const Locale('ro'),
      supportedLocales: const [Locale('ro')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _Shell(this),
    );
  }
}

class _Shell extends StatefulWidget {
  final AikidoApp app;

  const _Shell(this.app);

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _tab = 0;
  late DateTime _now = widget.app.clock();
  late final AppLifecycleListener _lifecycle;
  final _background = ReceivePort();

  @override
  void initState() {
    super.initState();
    // Re-read the clock and the database when returning to the app.
    _lifecycle = AppLifecycleListener(onResume: _resume);
    // An answer given from a notification while the app is open arrives through this port.
    IsolateNameServer.removePortNameMapping(storeChangedPort);
    IsolateNameServer.registerPortWithName(_background.sendPort, storeChangedPort);
    _background.listen((_) => widget.app.store.reload());
    widget.app.store.entries.addListener(_dataChanged);
    widget.app.store.program.addListener(_programChanged);
  }

  @override
  void dispose() {
    widget.app.store.entries.removeListener(_dataChanged);
    widget.app.store.program.removeListener(_programChanged);
    IsolateNameServer.removePortNameMapping(storeChangedPort);
    _background.close();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _resume() async {
    await widget.app.store.reload();
    await widget.app.reminders.schedule();
    if (mounted) setState(() => _now = widget.app.clock());
  }

  void _dataChanged() => widget.app.reminders.syncActive();

  /// Other days or hours: the alarms move, and what is being shown may no longer apply.
  Future<void> _programChanged() async {
    await widget.app.reminders.schedule();
    await widget.app.reminders.syncActive();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.app.store;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store.entries, store.program, store.backupStatus]),
          builder: (context, _) => switch (_tab) {
            0 => HomeScreen(store: store, now: _now),
            1 => CalendarScreen(store: store, now: _now),
            _ => SettingsScreen(
                store: store,
                today: LocalDate.fromDateTime(_now),
                files: widget.app.files,
                reminders: widget.app.reminders,
                autoBackup: widget.app.autoBackup,
                requestCalendar: widget.app.requestCalendar,
              ),
          },
        ),
      ),
      floatingActionButton: _tab == 2
          ? null
          : FloatingActionButton(
              tooltip: 'Adaugă stagiu sau examen',
              onPressed: () => showEventDialog(context, store, LocalDate.fromDateTime(_now)),
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (tab) => setState(() {
          _tab = tab;
          _now = widget.app.clock();
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Acasă'),
          NavigationDestination(icon: Icon(Icons.date_range), label: 'Calendar'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Setări'),
        ],
      ),
    );
  }
}
