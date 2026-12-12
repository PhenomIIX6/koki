import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/medication.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/navigation.dart';
import '../widgets/pin_dialog.dart';

class MedsScreen extends StatelessWidget {
  const MedsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);

    if (state.meds.isEmpty) {
      return EmptyState(
        icon: Icons.medication_outlined,
        title: 'Список пуст',
        text: 'Добавь препарат, дозировку и время приёма. '
            'Расписание защищено PIN-кодом.',
        action: FilledButton.icon(
          onPressed: () => openMedEditor(context),
          icon: const Icon(Icons.add),
          label: const Text('Добавить препарат'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(
          'Изменение расписания и отключение напоминаний защищены PIN.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        for (final med in state.meds)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MedCard(med: med),
          ),
      ],
    );
  }
}

class _MedCard extends StatelessWidget {
  const _MedCard({required this.med});

  final Medication med;

  Future<void> _toggle(BuildContext context, bool value) async {
    final state = context.read<AppState>();
    if (!value) {
      final allowed = await requirePin(
        context,
        state,
        title: 'PIN, чтобы отключить',
      );
      if (!allowed) return;
    }
    await state.setMedicationActive(med.id, value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ended = med.endDate != null && med.endDate!.isBefore(DateTime.now());

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => openMedEditor(context, medication: med),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: (med.active ? theme.colorScheme.primary : Colors.grey)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  med.form.icon,
                  color: med.active
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            med.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              decoration: ended ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        if (!med.active)
                          const PillBadge(
                            label: 'выкл',
                            color: Colors.grey,
                          ),
                        if (ended)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: PillBadge(
                              label: 'курс',
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                    if (med.dosage.isNotEmpty)
                      Text(
                        med.dosage,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      med.scheduleLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    if (med.notes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        med.notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Switch(
                value: med.active,
                onChanged: (value) => _toggle(context, value),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
