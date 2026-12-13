// Port of the Kotlin app's ui/SettingsScreen.kt. The calendar check and the automatic backup arrive
// together with notifications, in the next stage of the port.
import 'package:flutter/material.dart';

import '../data/backup_files.dart';
import '../data/store.dart';
import '../domain/schedule.dart';

class SettingsScreen extends StatefulWidget {
  final Store store;
  final BackupFiles files;

  const SettingsScreen({super.key, required this.store, required this.files});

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
    if (mounted) setState(() {});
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
          Text('Copie manuală', style: text.titleMedium),
          const Text('Datele stau pe telefon. O copie te ajută să le recuperezi dacă schimbi telefonul.'),
          button('Salvează o copie', _export),
          button('Restaurează dintr-o copie', _restore),
        ],
      ),
    );
  }
}
