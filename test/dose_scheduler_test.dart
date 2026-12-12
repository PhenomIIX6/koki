import 'package:flutter_test/flutter_test.dart';
import 'package:koki/models/dose.dart';
import 'package:koki/models/dose_log.dart';
import 'package:koki/models/medication.dart';
import 'package:koki/services/dose_scheduler.dart';
import 'package:koki/services/security.dart';

Medication medication({
  List<int> minutes = const [8 * 60],
  Set<int>? weekdays,
  DateTime? startDate,
  DateTime? endDate,
  bool active = true,
  DateTime? createdAt,
}) {
  return Medication(
    id: 'm1',
    name: 'Метформин',
    dosage: '500 мг',
    form: MedForm.tablet,
    minutes: minutes,
    weekdays: weekdays ?? {1, 2, 3, 4, 5, 6, 7},
    startDate: startDate ?? DateTime(2026, 5, 1),
    endDate: endDate,
    notes: '',
    active: active,
    createdAt: createdAt ?? DateTime(2026, 5, 1),
  );
}

DoseLog logFor(Medication med, DateTime at, {DateTime? confirmedAt}) {
  return DoseLog(
    medId: med.id,
    medName: med.name,
    dosage: med.dosage,
    scheduledAt: at,
    confirmedAt: confirmedAt ?? at.add(const Duration(minutes: 5)),
  );
}

void main() {
  group('расписание', () {
    test('ежедневный приём создаёт приёмы на каждый день', () {
      final med = medication();
      final list = med.occurrences(
        DateTime(2026, 5, 10),
        DateTime(2026, 5, 12, 23, 59),
      );
      expect(list, [
        DateTime(2026, 5, 10, 8),
        DateTime(2026, 5, 11, 8),
        DateTime(2026, 5, 12, 8),
      ]);
    });

    test('учитывает дни недели', () {
      final med = medication(weekdays: {1, 3, 5});
      final list = med.occurrences(
        DateTime(2026, 5, 11),
        DateTime(2026, 5, 17, 23, 59),
      );
      expect(list, [
        DateTime(2026, 5, 11, 8), // понедельник
        DateTime(2026, 5, 13, 8), // среда
        DateTime(2026, 5, 15, 8), // пятница
      ]);
    });

    test('не выходит за дату окончания курса', () {
      final med = medication(endDate: DateTime(2026, 5, 10));
      final list = med.occurrences(
        DateTime(2026, 5, 9),
        DateTime(2026, 5, 12, 23, 59),
      );
      expect(list, [
        DateTime(2026, 5, 9, 8),
        DateTime(2026, 5, 10, 8),
      ]);
    });

    test('не создаёт приёмы раньше даты начала', () {
      final med = medication(startDate: DateTime(2026, 5, 15));
      final list = med.occurrences(
        DateTime(2026, 5, 14, 23, 59),
        DateTime(2026, 5, 16, 23, 59),
      );
      expect(list, [
        DateTime(2026, 5, 15, 8),
        DateTime(2026, 5, 16, 8),
      ]);
    });

    test('не считает приёмы до создания лекарства', () {
      final med = medication(
        minutes: [8 * 60, 20 * 60],
        createdAt: DateTime(2026, 5, 12, 10),
      );
      final list = med.occurrences(
        DateTime(2026, 5, 12),
        DateTime(2026, 5, 12, 23, 59),
      );
      expect(list, [DateTime(2026, 5, 12, 20)]);
    });

    test('поддерживает несколько приёмов в день', () {
      final med = medication(minutes: [8 * 60, 14 * 60, 21 * 60]);
      final list = med.occurrences(
        DateTime(2026, 5, 12),
        DateTime(2026, 5, 12, 23, 59),
      );
      expect(list.length, 3);
    });
  });

  group('просроченные приёмы', () {
    final now = DateTime(2026, 5, 12, 12);

    test('находит непринятый приём', () {
      final med = medication();
      final due = DoseScheduler.due([med], [], now: now);
      expect(due.length, 1);
      expect(due.first.scheduledAt, DateTime(2026, 5, 12, 8));
    });

    test('подтверждённый приём исчезает', () {
      final med = medication();
      final logs = [logFor(med, DateTime(2026, 5, 12, 8))];
      final due = DoseScheduler.due([med], logs, now: now);
      expect(due, isEmpty);
    });

    test('смотрит назад только на 24 часа', () {
      final med = medication(minutes: [13 * 60]);
      final due = DoseScheduler.due([med], [], now: now);
      // 11 мая 13:00 — 23 часа назад, попадает; 10 мая — уже нет.
      expect(due.length, 1);
      expect(due.first.scheduledAt, DateTime(2026, 5, 11, 13));
    });

    test('не учитывает выключенное лекарство', () {
      final med = medication(active: false);
      expect(DoseScheduler.due([med], [], now: now), isEmpty);
    });
  });

  group('следующий приём', () {
    test('выбирает ближайший будущий', () {
      final med = medication(minutes: [8 * 60, 20 * 60]);
      final next = DoseScheduler.next(
        [med],
        [],
        now: DateTime(2026, 5, 12, 12),
      );
      expect(next, isNotNull);
      expect(next!.scheduledAt, DateTime(2026, 5, 12, 20));
    });

    test('переносит на следующий день', () {
      final med = medication();
      final next = DoseScheduler.next(
        [med],
        [],
        now: DateTime(2026, 5, 12, 12),
      );
      expect(next!.scheduledAt, DateTime(2026, 5, 13, 8));
    });
  });

  group('план будильников', () {
    test('включает просроченный приём и будущие', () {
      final med = medication(
        minutes: [8 * 60, 20 * 60],
        startDate: DateTime(2026, 5, 12),
      );
      final plan = DoseScheduler.alarmPlan(
        [med],
        [],
        now: DateTime(2026, 5, 12, 12),
      );
      expect(plan.first.scheduledAt, DateTime(2026, 5, 12, 8));
      expect(
        plan.any((d) => d.scheduledAt == DateTime(2026, 5, 12, 20)),
        isTrue,
      );
      expect(plan.length, greaterThan(10));
    });
  });

  group('история', () {
    final now = DateTime(2026, 5, 12, 12);

    test('неподтверждённый старый приём считается пропуском', () {
      final med = medication();
      final entries = DoseScheduler.dayEntries(
        [med],
        [],
        DateTime(2026, 5, 11),
        now: now,
      );
      expect(entries.length, 1);
      expect(entries.first.missed, isTrue);
      expect(entries.first.taken, isFalse);
    });

    test('подтверждённый приём считается выпитым', () {
      final med = medication();
      final logs = [logFor(med, DateTime(2026, 5, 11, 8))];
      final entries = DoseScheduler.dayEntries(
        [med],
        logs,
        DateTime(2026, 5, 11),
        now: now,
      );
      expect(entries.first.taken, isTrue);
      expect(entries.first.missed, isFalse);
    });

    test('будущий приём сегодня не считается пропуском', () {
      final med = medication(minutes: [20 * 60]);
      final entries = DoseScheduler.dayEntries(
        [med],
        [],
        DateTime(2026, 5, 12),
        now: now,
      );
      expect(entries.first.taken, isFalse);
      expect(entries.first.missed, isFalse);
    });

    test('подтверждение удалённого лекарства остаётся в истории', () {
      final logs = [
        DoseLog(
          medId: 'deleted',
          medName: 'Удалённое лекарство',
          dosage: '1 таблетка',
          scheduledAt: DateTime(2026, 5, 11, 9),
          confirmedAt: DateTime(2026, 5, 11, 9, 2),
        ),
      ];
      final entries = DoseScheduler.dayEntries(
        [],
        logs,
        DateTime(2026, 5, 11),
        now: now,
      );
      expect(entries.length, 1);
      expect(entries.first.taken, isTrue);
    });

    test('процент приверженности считается по 7 дням', () {
      final med = medication();
      final logs = [
        logFor(med, DateTime(2026, 5, 12, 8)),
        logFor(med, DateTime(2026, 5, 11, 8)),
      ];
      final stats = DoseScheduler.adherence(
        [med],
        logs,
        days: 2,
        now: now,
      );
      expect(stats.taken, 2);
      expect(stats.missed, 0);
      expect(stats.percent, 100);
    });
  });

  group('PIN', () {
    test('хеш проверяется и не совпадает с другим PIN', () {
      final salt = Security.newSalt();
      final hash = Security.hashPin('1234', salt);
      expect(Security.verifyPin('1234', salt, hash), isTrue);
      expect(Security.verifyPin('4321', salt, hash), isFalse);
      expect(hash, isNot(contains('1234')));
    });

    test('соль уникальна', () {
      expect(Security.newSalt(), isNot(Security.newSalt()));
    });
  });

  group('ключ приёма', () {
    test('стабилен и различается по времени', () {
      final at = DateTime(2026, 5, 12, 8);
      expect(doseKey('m1', at), doseKey('m1', at));
      expect(
        doseKey('m1', at),
        isNot(doseKey('m1', at.add(const Duration(minutes: 1)))),
      );
    });
  });
}
