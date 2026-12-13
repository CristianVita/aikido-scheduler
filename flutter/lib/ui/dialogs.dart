// Port of the Kotlin app's ui/Dialogs.kt.
import 'package:flutter/material.dart';

import '../data/store.dart';
import '../domain/schedule.dart';

Future<void> showDayDialog(BuildContext context, Store store, LocalDate date) =>
    showDialog(context: context, builder: (_) => DayDialog(store: store, date: date));

/// The add/edit dialog. With [existing] it renames that one day; otherwise it covers a date range.
Future<void> showEventDialog(BuildContext context, Store store, LocalDate initialDate, {Entry? existing}) =>
    showDialog(context: context, builder: (_) => EventDialog(store: store, initialDate: initialDate, existing: existing));

/// One day: its answer and its stage, exam or vacation. Redraws as the store changes.
class DayDialog extends StatelessWidget {
  final Store store;
  final LocalDate date;

  const DayDialog({super.key, required this.store, required this.date});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: store.entries,
      builder: (context, entries, _) {
        final entry = entries.where((e) => e.date == date).firstOrNull;
        return AlertDialog(
          title: Text(formatDay(date)),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: entry?.kind == Kind.vacation ? _vacation(context) : _answers(context, entry),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Gata'))],
        );
      },
    );
  }

  List<Widget> _vacation(BuildContext context) => [
        const Text('Vacanță — nu primești întrebări în această perioadă.'),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            store.removeVacation(date);
          },
          child: const Text('Șterge vacanța'),
        ),
      ];

  List<Widget> _answers(BuildContext context, Entry? entry) {
    final title = entry?.title;
    Widget chip(String label, Status status) => FilterChip(
          label: Text(label),
          selected: entry?.status == status,
          onSelected: (_) => store.setStatus(date, status),
        );

    return [
      if (title != null) Text(title),
      Wrap(spacing: 6, runSpacing: 6, children: [chip('Am fost', Status.present), chip('N-am fost', Status.absent)]),
      chip('Nu s-a ținut', Status.notHeld),
      if (entry?.status != null)
        TextButton(onPressed: () => store.setStatus(date, null), child: const Text('Șterge răspunsul')),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () => showEventDialog(context, store, date, existing: title != null ? entry : null),
          child: Text(
            title != null ? 'Editează stagiul sau examenul' : 'Adaugă stagiu sau examen',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      if (title != null)
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            store.removeEvent(date);
          },
          child: const Text('Șterge stagiul sau examenul'),
        ),
    ];
  }
}

class EventDialog extends StatefulWidget {
  final Store store;
  final LocalDate initialDate;
  final Entry? existing;

  const EventDialog({super.key, required this.store, required this.initialDate, this.existing});

  @override
  State<EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<EventDialog> {
  late Kind _kind = switch (widget.existing?.kind) {
    null || Kind.training => Kind.stage,
    final kind => kind,
  };
  late final _title = TextEditingController(text: widget.existing?.title);
  late LocalDate _from = widget.initialDate;
  late LocalDate _to = widget.initialDate;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop(context);
    if (_kind == Kind.vacation) {
      widget.store.setVacation(_from, _to);
    } else {
      widget.store.putEvent(_from, _to, _kind, _title.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    Widget chip(String label, Kind kind) => FilterChip(
          label: Text(label),
          selected: _kind == kind,
          onSelected: (_) => setState(() => _kind = kind),
        );

    return AlertDialog(
      title: Text(isNew ? 'Adaugă' : 'Editează'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  chip('Stagiu', Kind.stage),
                  chip('Examen', Kind.exam),
                  if (isNew) chip('Vacanță', Kind.vacation),
                ],
              ),
              if (_kind != Kind.vacation)
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nume, de ex. Stagiu Perpelici',
                    border: OutlineInputBorder(),
                  ),
                )
              else
                const Text('Nu primești întrebări zilnice în acest interval. Reîncepe automat după ultima zi.'),
              if (isNew) ...[
                _DateButton('De la', _from, (date) {
                  setState(() {
                    _from = date;
                    if (_to.isBefore(date)) _to = date;
                  });
                }),
                _DateButton('Până la', _to, (date) {
                  setState(() => _to = date.isBefore(_from) ? _from : date);
                }),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Renunță')),
        ValueListenableBuilder(
          valueListenable: _title,
          builder: (context, title, _) => TextButton(
            onPressed: _kind == Kind.vacation || title.text.trim().isNotEmpty ? _save : null,
            child: const Text('Salvează'),
          ),
        ),
      ],
    );
  }
}

class _DateButton extends StatelessWidget {
  final String label;
  final LocalDate date;
  final ValueChanged<LocalDate> onPicked;

  const _DateButton(this.label, this.date, this.onPicked);

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime(date.year, date.month, date.day),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100, 12, 31),
        );
        if (picked != null) onPicked(LocalDate.fromDateTime(picked));
      },
      child: Text('$label: ${formatDay(date)} ${date.year}', textAlign: TextAlign.center),
    );
  }
}
