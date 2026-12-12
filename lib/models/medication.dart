import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum MedForm { tablet, capsule, drops, syrup, injection, powder, other }

extension MedFormInfo on MedForm {
  String get label => switch (this) {
        MedForm.tablet => 'Таблетки',
        MedForm.capsule => 'Капсулы',
        MedForm.drops => 'Капли',
        MedForm.syrup => 'Сироп',
        MedForm.injection => 'Инъекции',
        MedForm.powder => 'Порошок',
        MedForm.other => 'Другое',
      };

  IconData get icon => switch (this) {
        MedForm.tablet => Icons.medication_outlined,
        MedForm.capsule => Icons.medication_liquid_outlined,
        MedForm.drops => Icons.water_drop_outlined,
        MedForm.syrup => Icons.local_drink_outlined,
        MedForm.injection => Icons.vaccines_outlined,
        MedForm.powder => Icons.grain_outlined,
        MedForm.other => Icons.healing_outlined,
      };
}

const weekdayShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

String formatMinutes(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// Лекарство и его повторяющееся расписание.
///
/// Время приёма хранится как минуты от полуночи, дни недели — как 1..7
/// (понедельник..воскресенье), как в [DateTime.weekday].
class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.form,
    required this.minutes,
    required this.weekdays,
    required this.startDate,
    required this.createdAt,
    this.endDate,
    this.notes = '',
    this.active = true,
  });

  final String id;
  final String name;
  final String dosage;
  final MedForm form;
  final List<int> minutes;
  final Set<int> weekdays;
  final DateTime startDate;
  final DateTime? endDate;
  final String notes;
  final bool active;
  final DateTime createdAt;

  static String newId() =>
      'm${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';

  DateTime get firstAllowedDay {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final created = DateTime(createdAt.year, createdAt.month, createdAt.day);
    return start.isAfter(created) ? start : created;
  }

  /// Все приёмы в интервале [from]..[to], включая границы.
  /// Приёмы до момента создания лекарства не считаются.
  List<DateTime> occurrences(DateTime from, DateTime to) {
    final result = <DateTime>[];
    final last = DateTime(to.year, to.month, to.day);
    var day = DateTime(from.year, from.month, from.day);
    final first = firstAllowedDay;
    final lastAllowed = endDate == null
        ? null
        : DateTime(endDate!.year, endDate!.month, endDate!.day);

    while (!day.isAfter(last)) {
      if (!day.isBefore(first) &&
          (lastAllowed == null || !day.isAfter(lastAllowed)) &&
          weekdays.contains(day.weekday)) {
        for (final minute in minutes) {
          final at = DateTime(
            day.year,
            day.month,
            day.day,
            minute ~/ 60,
            minute % 60,
          );
          if (at.isBefore(createdAt)) continue;
          if (!at.isBefore(from) && !at.isAfter(to)) result.add(at);
        }
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }

    result.sort();
    return result;
  }

  String get timesLabel => (minutes.toList()..sort()).map(formatMinutes).join(', ');

  String get weekdaysLabel {
    if (weekdays.length == 7) return 'каждый день';
    if (weekdays.length == 5 &&
        weekdays.containsAll(const {1, 2, 3, 4, 5})) {
      return 'по будням';
    }
    if (weekdays.length == 2 && weekdays.containsAll(const {6, 7})) {
      return 'по выходным';
    }
    final sorted = weekdays.toList()..sort();
    return sorted.map((d) => weekdayShort[d - 1]).join(', ');
  }

  String get scheduleLabel {
    final base = '$timesLabel · $weekdaysLabel';
    if (endDate == null) return base;
    return '$base · до ${DateFormat('dd.MM.yyyy').format(endDate!)}';
  }

  Medication copyWith({
    String? name,
    String? dosage,
    MedForm? form,
    List<int>? minutes,
    Set<int>? weekdays,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? notes,
    bool? active,
  }) {
    return Medication(
      id: id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      form: form ?? this.form,
      minutes: minutes ?? this.minutes,
      weekdays: weekdays ?? this.weekdays,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      notes: notes ?? this.notes,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dosage': dosage,
        'form': form.name,
        'minutes': minutes,
        'weekdays': (weekdays.toList()..sort()),
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'notes': notes,
        'active': active,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Medication.fromJson(Map<String, dynamic> json) {
    return Medication(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Без названия',
      dosage: json['dosage'] as String? ?? '',
      form: MedForm.values.firstWhere(
        (f) => f.name == json['form'],
        orElse: () => MedForm.other,
      ),
      minutes: (json['minutes'] as List? ?? const [])
          .map((e) => (e as num).toInt())
          .toList()
        ..sort(),
      weekdays: (json['weekdays'] as List? ?? const [1, 2, 3, 4, 5, 6, 7])
          .map((e) => (e as num).toInt())
          .toSet(),
      startDate: DateTime.tryParse(json['startDate'] as String? ?? '') ??
          DateTime.now(),
      endDate: json['endDate'] == null
          ? null
          : DateTime.tryParse(json['endDate'] as String),
      notes: json['notes'] as String? ?? '',
      active: json['active'] as bool? ?? true,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
