// Port of the Kotlin app's ui/SettingsScreen.kt.
import 'package:flutter/material.dart';

import '../data/auto_backup.dart';
import '../data/backup_files.dart';
import '../data/store.dart';
import '../domain/schedule.dart';
import '../reminder/reminders.dart';

class SettingsScreen extends StatefulWidget {
  final Store store;
  final BackupFiles files;

  final Reminders reminders;
  final AutoBackup? autoBackup;
  final Future<bool> Function()? requestCalendar;

  const SettingsScreen({
    super.key,
    required this.store,
    required this.files,
    required this.reminders,
    this.autoBackup,
    this.requestCalendar,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _say(ScaffoldMessengerState messenger, String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  Future<void> _pickTime() async {
    final current = widget.store.reminderTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    await widget.store.setReminderTime(LocalTime(picked.hour, picked.minute));
    await widget.reminders.schedule();
    if (mounted) setState(() {});
  }

  Future<void> _toggleCalendar() async {
    final messenger = ScaffoldMessenger.of(context);
    final turnOn = !widget.store.calendarCheck;
    if (turnOn && !await widget.requestCalendar!()) {
      _say(messenger, 'Fără acces la calendar, verificarea nu poate porni');
      return;
    }
    await widget.store.setCalendarCheck(turnOn);
    await widget.reminders.schedule();
    if (mounted) setState(() {});
  }

  Future<void> _startAutoBackup() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.autoBackup!.start();
    } catch (_) {
      _say(messenger, 'Locul ales nu permite copii automate');
    }
  }

  String _backupText(BackupStatus backup) {
    final last = backup.lastSuccess;
    if (backup.failed) {
      return 'Ultima încercare nu a reușit. Dacă mesajul rămâne, oprește copia automată și pornește-o din nou.';
    }
    if (last == null) return 'Se salvează prima copie…';
    return 'Ultima copie: ${formatDay(LocalDate.fromDateTime(last))}, ora ${formatTime(last)}';
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await widget.files.save('antrenamente-aikido.json', widget.store.exportBackup())) {
        _say(messenger, 'Copia a fost salvată');
      }
    } catch (_) {
      _say(messenger, 'Salvarea a eșuat');
    }
  }

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final text = await widget.files.pick();
      if (text == null || !mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restaurezi copia?'),
          content: const Text('Toate datele din aplicație vor fi înlocuite cu cele din fișier.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Renunță')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Înlocuiește')),
          ],
        ),
      );
      if (confirmed != true) return;
      await widget.store.importBackup(text);
      _say(messenger, 'Datele au fost restaurate');
    } catch (_) {
      _say(messenger, 'Fișierul nu este o copie validă');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget button(String label, VoidCallback onPressed) => OutlinedButton(onPressed: onPressed, child: Text(label));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text('Setări', style: text.headlineMedium),
          Text('Întrebarea zilnică', style: text.titleMedium),
          const Text('La ora asta te întreabă despre ziua de azi și despre zilele rămase fără răspuns.'),
          button('Ora: ${widget.store.reminderTime}', _pickTime),
          if (widget.requestCalendar != null) ...[
            Text('Evenimente din calendar', style: text.titleMedium),
            Text(
              'La ${Schedule.conflictCheckTime}, în zilele de antrenament, aplicația se uită în calendarul '
              'telefonului (inclusiv Google Calendar). Dacă ai un eveniment între ${Schedule.trainingStart} '
              'și ${Schedule.trainingEnd}, te întreabă dacă mai mergi. Calendarul doar se citește, pe telefon.',
            ),
            button(
              widget.store.calendarCheck ? 'Oprește verificarea calendarului' : 'Pornește verificarea calendarului',
              _toggleCalendar,
            ),
          ],
          if (widget.autoBackup != null) ...[
            Text('Copie automată', style: text.titleMedium),
            if (widget.store.backupStatus.value.uri == null) ...[
              const Text(
                'O dată pe săptămână, aplicația actualizează singură un fișier. '
                'Alege Google Drive când se deschide selectorul.',
              ),
              button('Pornește copia automată', _startAutoBackup),
            ] else ...[
              Text(_backupText(widget.store.backupStatus.value)),
              button('Oprește copia automată', widget.autoBackup!.stop),
            ],
          ],
          Text('Copie manuală', style: text.titleMedium),
          const Text('Datele stau pe telefon. O copie te ajută să le recuperezi dacă schimbi telefonul.'),
          button('Salvează o copie', _export),
          button('Restaurează dintr-o copie', _restore),
        ],
      ),
    );
  }
}
