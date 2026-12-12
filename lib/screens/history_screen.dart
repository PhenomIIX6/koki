import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/dose_scheduler.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final stats = state.stats(days: 7);
    final days = state.history(days: 14);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        AppCard(
          child: Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: stats.total == 0 ? 0 : stats.percent / 100,
                      strokeWidth: 8,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      color: stats.percent >= 90
                          ? AppColors.success
                          : stats.percent >= 60
                              ? AppColors.warning
                              : AppColors.danger,
                    ),
                    Text(
                      '${stats.percent}%',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Приверженность за 7 дней',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Выпито: ${stats.taken} · Пропущено: ${stats.missed}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stats.total == 0
                          ? 'Пока нет данных'
                          : stats.missed == 0
                              ? 'Отличный результат'
                              : 'Пропуски лучше обсудить с врачом',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: stats.missed == 0
                            ? AppColors.success
                            : AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('Журнал приёмов'),
        if (days.isEmpty)
          const AppCard(
            child: Text(
              'История появится после первого подтверждённого приёма.',
            ),
          )
        else
          for (final day in days) _HistoryDayCard(day: day),
        const SizedBox(height: 10),
        Text(
          'Пропуском считается приём, который не подтвердили в течение '
          '30 минут. Если приложение было выключено, запись всё равно '
          'появится в журнале.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _HistoryDayCard extends StatelessWidget {
  const _HistoryDayCard({required this.day});

  final HistoryDay day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = day.entries.where((e) => e.taken).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dayLabel(day.day),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '$taken из ${day.entries.length}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < day.entries.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 58),
                  _HistoryRow(entry: day.entries[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = entry.taken
        ? AppColors.success
        : entry.missed
            ? AppColors.danger
            : theme.colorScheme.onSurfaceVariant;
    final icon = entry.taken
        ? Icons.check_circle
        : entry.missed
            ? Icons.cancel
            : Icons.schedule;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.medName,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatTime(entry.scheduledAt)}'
                  '${entry.dosage.isEmpty ? '' : ' · ${entry.dosage}'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (entry.taken)
                  Text(
                    'подтверждено в ${formatTime(entry.confirmedAt!)}'
                    '${entry.delayMinutes != null && entry.delayMinutes! >= 1 ? ' (+${entry.delayMinutes} мин)' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.success,
                    ),
                  ),
              ],
            ),
          ),
          PillBadge(
            label: entry.taken
                ? 'Выпито'
                : entry.missed
                    ? 'Пропуск'
                    : 'Ожидается',
            color: color,
          ),
        ],
      ),
    );
  }
}
