import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/medication.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class MedEditScreen extends StatefulWidget {
  const MedEditScreen({super.key, this.medication});

  final Medication? medication;

  @override
  State<MedEditScreen> createState() => _MedEditScreenState();
}

class _MedEditScreenState extends State<MedEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _notes;
  late MedForm _form;
  late List<int> _minutes;
  late Set<int> _weekdays;
  late DateTime _startDate;
  DateTime? _endDate;
  late bool _active;
  bool _saving = false;

  bool get _isNew => widget.medication == null;

  @override
  void initState() {
    super.initState();
    final med = widget.medication;
    _name = TextEditingController(text: med?.name ?? '');
    _dosage = TextEditingController(text: med?.dosage ?? '');
    _notes = TextEditingController(text: med?.notes ?? '');
    _form = med?.form ?? MedForm.tablet;
    _minutes = List.of(med?.minutes ?? const [8 * 60]);
    _weekdays = Set.of(med?.weekdays ?? const {1, 2, 3, 4, 5, 6, 7});
    final now = DateTime.now();
    _startDate = med?.startDate ?? DateTime(now.year, now.month, now.day);
    _endDate = med?.endDate;
    _active = med?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Время приёма',
      cancelText: 'Отмена',
      confirmText: 'Готово',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (_minutes.contains(minutes)) return;
    setState(() {
      _minutes = [..._minutes, minutes]..sort();
    });
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: start ? 'Начало курса' : 'Окончание курса',
      cancelText: 'Отмена',
      confirmText: 'Готово',
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
        if (_endDate != null && _endDate!.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = DateTime(picked.year, picked.month, picked.day);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_minutes.isEmpty) {
      _showError('Добавь хотя бы одно время приёма');
      return;
    }
    if (_weekdays.isEmpty) {
      _showError('Выбери хотя бы один день недели');
      return;
    }
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      _showError('Окончание курса не может быть раньше начала');
      return;
    }

    setState(() => _saving = true);
    final state = context.read<AppState>();
    final now = DateTime.now();

    final Medication medication;
    if (_isNew) {
      medication = Medication(
        id: Medication.newId(),
        name: _name.text.trim(),
        dosage: _dosage.text.trim(),
        form: _form,
        minutes: _minutes,
        weekdays: _weekdays,
        startDate: _startDate,
        endDate: _endDate,
        notes: _notes.text.trim(),
        active: _active,
        createdAt: now,
      );
    } else {
      medication = widget.medication!.copyWith(
        name: _name.text.trim(),
        dosage: _dosage.text.trim(),
        form: _form,
        minutes: _minutes,
        weekdays: _weekdays,
        startDate: _startDate,
        endDate: _endDate,
        clearEndDate: _endDate == null,
        notes: _notes.text.trim(),
        active: _active,
      );
    }

    await state.saveMedication(medication);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить препарат?'),
        content: Text(
          '«${widget.medication!.name}» исчезнет из расписания. '
          'История приёмов останется.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<AppState>().deleteMedication(widget.medication!.id);
    if (mounted) Navigator.of(context).pop();
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Новый препарат' : 'Изменить препарат'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Удалить',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Название',
                hintText: 'Например, Метформин',
                prefixIcon: Icon(Icons.medication_outlined),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Укажи название'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dosage,
              decoration: const InputDecoration(
                labelText: 'Дозировка',
                hintText: '500 мг, 1 таблетка, 10 капель…',
                prefixIcon: Icon(Icons.straighten),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<MedForm>(
              initialValue: _form,
              decoration: const InputDecoration(
                labelText: 'Форма выпуска',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: MedForm.values
                  .map((form) => DropdownMenuItem(
                        value: form,
                        child: Row(
                          children: [
                            Icon(form.icon, size: 20),
                            const SizedBox(width: 10),
                            Text(form.label),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _form = value);
              },
            ),
            const SectionTitle('Время приёма'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in _minutes)
                  InputChip(
                    label: Text(
                      formatMinutes(minutes),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onDeleted: () => setState(() {
                      _minutes = [..._minutes]..remove(minutes);
                    }),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('Добавить'),
                  onPressed: _addTime,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Можно добавить несколько времён в день.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SectionTitle('Дни недели'),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label: const Text('Каждый день'),
                  onPressed: () => setState(
                    () => _weekdays = {1, 2, 3, 4, 5, 6, 7},
                  ),
                ),
                ActionChip(
                  label: const Text('Будни'),
                  onPressed: () => setState(
                    () => _weekdays = {1, 2, 3, 4, 5},
                  ),
                ),
                ActionChip(
                  label: const Text('Выходные'),
                  onPressed: () => setState(() => _weekdays = {6, 7}),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(weekdayShort[day - 1]),
                    selected: _weekdays.contains(day),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _weekdays.add(day);
                      } else {
                        _weekdays.remove(day);
                      }
                    }),
                  ),
              ],
            ),
            const SectionTitle('Курс'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.event_available_outlined),
                    title: const Text('Начало курса'),
                    subtitle: Text(formatDate(_startDate)),
                    onTap: () => _pickDate(start: true),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.event_busy_outlined),
                    title: const Text('Ограничить датой окончания'),
                    subtitle: Text(
                      _endDate == null
                          ? 'Курс без окончания'
                          : formatDate(_endDate!),
                    ),
                    value: _endDate != null,
                    onChanged: (value) => setState(
                      () => _endDate =
                          value ? _startDate.add(const Duration(days: 30)) : null,
                    ),
                  ),
                  if (_endDate != null)
                    ListTile(
                      leading: const Icon(Icons.event_outlined),
                      title: const Text('Окончание курса'),
                      subtitle: Text(formatDate(_endDate!)),
                      onTap: () => _pickDate(start: false),
                    ),
                ],
              ),
            ),
            const SectionTitle('Заметки'),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Например: после еды, запивать водой',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Напоминать о приёме'),
              subtitle: const Text(
                'Выключение защищено PIN. Отложить будильник нельзя.',
              ),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            const SizedBox(height: 18),
            WarningBanner(
              text: 'Пока приём не подтверждён, приложение будет '
                  'спрашивать каждую минуту и не даст закрыть вопрос.',
              color: theme.colorScheme.primary,
              icon: Icons.alarm_on_outlined,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: const Text('Сохранить'),
        ),
      ),
    );
  }
}
