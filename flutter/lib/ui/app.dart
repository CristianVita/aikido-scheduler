// Port of the Kotlin app's ui/AikidoApp.kt: the theme, the three tabs and the add button.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/backup_files.dart';
import '../data/store.dart';
import '../domain/schedule.dart';
import 'calendar_screen.dart';
import 'dialogs.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

class AikidoApp extends StatelessWidget {
  final Store store;
  final BackupFiles files;

  /// The clock, replaced in tests.
  final DateTime Function() clock;

  const AikidoApp({super.key, required this.store, this.files = const PickerBackupFiles(), this.clock = DateTime.now});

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
      home: _Shell(store: store, files: files, clock: clock),
    );
  }
}

class _Shell extends StatefulWidget {
  final Store store;
  final BackupFiles files;
  final DateTime Function() clock;

  const _Shell({required this.store, required this.files, required this.clock});

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _tab = 0;
  late DateTime _now = widget.clock();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Re-read the clock when returning to the app (and when switching tabs, below).
    _lifecycle = AppLifecycleListener(onResume: () => setState(() => _now = widget.clock()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store.entries, store.backupStatus]),
          builder: (context, _) => switch (_tab) {
            0 => HomeScreen(store: store, now: _now),
            1 => CalendarScreen(store: store, now: _now),
            _ => SettingsScreen(store: store, files: widget.files),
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
          _now = widget.clock();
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
