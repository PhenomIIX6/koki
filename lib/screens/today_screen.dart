import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/dose.dart';
import '../services/dose_scheduler.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/navigation.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final entries = state.entriesForDay(now)
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final taken = entries.where((e) => e.taken).length;
    final due = state.dueDoses(now: now);
    final next = state.nextDose;
    final theme = Theme.of(context);

    if (!state.hasMeds) {
      return EmptyState(
        icon: Icons.medication_outlined,
        title: 'Пока нет лекарств',
        text: 'Добавь препарат, укажи время — и приложение станет '
            'будить до подтверждения приёма.',
        action: FilledButton.icon(
          onPressed: () => openMedEditor(context),
          icon: const Icon(Icons.add),
          label: const Text('Добавить препарат'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting(now),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    capitalize(DateFormat('d MMMM, EEEE', 'ru_RU').format(now)),
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (due.isNotEmpty) ...[
          WarningBanner(
            text: due.length == 1
                ? 'Есть непринятое лекарство. Нажми, чтобы ответить.'
                : 'Не принято приёмов: ${due.length}. Нажми, чтобы ответить.',
            onTap: state.raiseAlarmManually,
          ),
          const SizedBox(height: 14),
        ],
        _NextDoseCard(next: next, now: now),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Сегодня',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    entries.isEmpty ? 'нет приёмов' : '$taken из ${entries.length}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: entries.isEmpty ? 0 : taken / entries.length,
                  minHeight: 10,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          AppCard(
            child: Text(
              'На этот день приёмов нет. Расписание можно изменить во вкладке «Препараты».',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          )
        else
          ...entries.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DoseRow(
                  entry: entry,
                  now: now,
                  onOverdueTap: state.raiseAlarmManually,
                ),
              )),
        const SizedBox(height: 18),
        AppCard(
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
          child: Row(
            children: [
              Icon(Icons.shield_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Отложить приём нельзя. Будильник будет повторяться, '
                  'пока ты не подтвердишь, что выпила всё.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NextDoseCard extends StatelessWidget {
  const _NextDoseCard({required this.next, required this.now});

  final ScheduledDose? next;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dose = next;

    if (dose == null) {
      return AppCard(
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.success),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ближайших приёмов нет',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'На сегодня всё выполнено.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final until = dose.scheduledAt.difference(now);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primary,
            Color.lerp(theme.colorScheme.primary, Colors.black, 0.25)!,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: theme.colorScheme.onPrimary.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 8),
              Text(
                'СЛЕДУЮЩИЙ ПРИЁМ',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            dose.timeLabel,
            style: TextStyle(
              color: theme.colorScheme.onPrimary,
              fontSize: 44,
              height: 1,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${dose.med.name}${dose.med.dosage.isEmpty ? '' : ' · ${dose.med.dosage}'}',
            style: TextStyle(
              color: theme.colorScheme.onPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'через ${humanDuration(until)}',
            style: TextStyle(
              color: theme.colorScheme.onPrimary.withValues(alpha: 0.8),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.entry,
    required this.now,
    required this.onOverdueTap,
  });

  final HistoryEntry entry;
  final DateTime now;
  final VoidCallback onOverdueTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lateBy = now.difference(entry.scheduledAt);
    final isOverdue = !entry.taken && lateBy.inMinutes >= 0;

    final (label, color, icon) = entry.taken
        ? ('Выпито', AppColors.success, Icons.check_circle_outline)
        : isOverdue
            ? (lateBy.inMinutes > 30 ? 'Просрочено' : 'Пора', AppColors.danger,
                Icons.error_outline)
            : ('Ожидается', theme.colorScheme.onSurfaceVariant,
                Icons.schedule);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isOverdue ? onOverdueTap : null,
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    '${entry.scheduledAt.hour.toString().padLeft(2, '0')}:${entry.scheduledAt.minute.toString().padLeft(2, '0')}',
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.medName,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (entry.dosage.isNotEmpty)
                      Text(
                        entry.dosage,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (entry.taken)
                      Text(
                        'подтверждено в ${formatTime(entry.confirmedAt!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              PillBadge(label: label, color: color, icon: icon),
            ],
          ),
        ),
      ),
    );
  }
}
