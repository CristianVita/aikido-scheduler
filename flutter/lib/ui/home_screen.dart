// Port of the Kotlin app's ui/HomeScreen.kt.
import 'package:flutter/material.dart';

import '../data/store.dart';
import '../domain/schedule.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  final Store store;
  final DateTime now;

  /// Today's "are you still going?", if it waits for an answer.
  final String? conflict;
  final ValueChanged<bool> onConflictAnswer;

  const HomeScreen({
    super.key,
    required this.store,
    required this.now,
    this.conflict,
    required this.onConflictAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final entries = store.entries.value;
    final today = LocalDate.fromDateTime(now);
    final program = store.program.value;
    final due = Schedule.due(entries, store.trackingStart, now, store.reminderTime, program);
    // Today's session, while it is still too early to ask about it.
    final laterToday = Schedule.pending(entries, store.trackingStart, today, program)
        .where((q) => q.date == today && !due.contains(q))
        .firstOrNull;
    final upcoming = Schedule.upcomingEvents(entries, today);

    return ListView(
      // The bottom space keeps the last rows clear of the add button.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        Text('Antrenamente', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        if (store.backupStatus.value.failed) ...[
          const Text('Copia automată nu s-a salvat. Verifică în Setări.', style: TextStyle(color: absentColor)),
          const SizedBox(height: 16),
        ],
        if (conflict != null) ...[
          _ConflictCard(text: conflict!, onAnswer: onConflictAnswer),
          const SizedBox(height: 16),
        ],
        for (final question in due) ...[
          _QuestionCard(
            key: ValueKey(question.date),
            question: question,
            today: today,
            onAnswer: (status) => store.setStatus(question.date, status),
          ),
          const SizedBox(height: 16),
        ],
        if (laterToday != null) ...[
          _InfoCard(
            title: laterToday.title != null ? 'Azi: ${laterToday.title}' : 'Azi ai antrenament',
            body: 'Te întreb cum a fost după ora ${Schedule.questionTimeOn(today, store.reminderTime, program)}.',
          ),
          const SizedBox(height: 16),
        ] else if (due.isEmpty) ...[
          _InfoCard(
            title: 'Ești la zi',
            body: 'Următorul antrenament: ${formatDay(Schedule.nextTraining(entries, today, program))}',
          ),
          const SizedBox(height: 16),
        ],
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(child: _StatCard('Luna asta', Schedule.monthStats(entries, YearMonth(today.year, today.month), program))),
              Expanded(child: _StatCard('În ${today.year}', Schedule.yearStats(entries, today.year, program))),
            ],
          ),
        ),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Urmează', style: text.titleMedium),
          for (final event in upcoming) ...[
            const SizedBox(height: 16),
            Text(event.title ?? '', style: const TextStyle(fontWeight: FontWeight.w500)),
            Text(formatDay(event.date), style: text.bodySmall),
          ],
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String body;

  const _InfoCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Text(title, style: Theme.of(context).textTheme.titleMedium), Text(body)],
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final Question question;
  final LocalDate today;
  final ValueChanged<Status> onAnswer;

  const _QuestionCard({super.key, required this.question, required this.today, required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget answer(String label, Color color, Status status) => Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
            onPressed: () => onAnswer(status),
            child: Text(label),
          ),
        );

    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (question.date == today.plusDays(-1)) ...[
              Text('Ieri', style: text.labelLarge),
              const SizedBox(height: 12),
            ],
            Text(question.text(today), style: text.titleMedium),
            const SizedBox(height: 12),
            Row(
              spacing: 8,
              children: [
                answer('Am fost', presentColor, Status.present),
                answer('N-am fost', absentColor, Status.absent),
              ],
            ),
            const SizedBox(height: 8),
            Center(child: TextButton(onPressed: () => onAnswer(Status.notHeld), child: const Text('Nu s-a ținut'))),
          ],
        ),
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  final String text;
  final ValueChanged<bool> onAnswer;

  const _ConflictCard({required this.text, required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    Widget answer(String label, Color color, bool going) => Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
            onPressed: () => onAnswer(going),
            child: Text(label),
          ),
        );

    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(spacing: 8, children: [answer('Merg', presentColor, true), answer('Nu merg', absentColor, false)]),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final Stats stats;

  const _StatCard(this.label, this.stats);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: text.labelLarge),
            Text('${stats.percent}%', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text('${stats.present} din ${trainingCount(stats.scheduled)}', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}
