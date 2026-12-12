import '../models/dose.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';

class HistoryEntry {
  const HistoryEntry({
    required this.scheduledAt,
    required this.medName,
    required this.dosage,
    this.confirmedAt,
    this.missed = false,
  });

  final DateTime scheduledAt;
  final String medName;
  final String dosage;
  final DateTime? confirmedAt;
  final bool missed;

  bool get taken => confirmedAt != null;

  int? get delayMinutes =>
      confirmedAt?.difference(scheduledAt).inMinutes;
}

class HistoryDay {
  const HistoryDay({required this.day, required this.entries});

  final DateTime day;
  final List<HistoryEntry> entries;
}

class AdherenceStats {
  const AdherenceStats({required this.taken, required this.missed});

  final int taken;
  final int missed;

  int get total => taken + missed;

  int get percent => total == 0 ? 100 : ((taken / total) * 100).round();
}

/// Чистая логика расписания: без Flutter, плагинов и побочных эффектов.
/// Именно её проверяют тесты.
class DoseScheduler {
  static const Duration dueLookback = Duration(hours: 24);
  static const Duration defaultHorizon = Duration(days: 7);
  static const Duration missedAfter = Duration(minutes: 30);

  static Set<String> confirmedKeys(List<DoseLog> logs) =>
      logs.map((l) => l.key).toSet();

  /// Приёмы, которые уже наступили, но ещё не подтверждены.
  /// Смотрим на сутки назад: более старые считаются пропущенными
  /// и не должны поднимать будильник бесконечно.
  static List<ScheduledDose> due(
    List<Medication> meds,
    List<DoseLog> logs, {
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final confirmed = confirmedKeys(logs);
    final from = n.subtract(dueLookback);
    final to = n.add(const Duration(seconds: 30));
    final result = <ScheduledDose>[];

    for (final med in meds) {
      if (!med.active) continue;
      for (final at in med.occurrences(from, to)) {
        if (confirmed.contains(doseKey(med.id, at))) continue;
        result.add(ScheduledDose(med: med, scheduledAt: at));
      }
    }

    result.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return result;
  }

  /// Ближайший будущий приём (просроченные сюда не попадают).
  static ScheduledDose? next(
    List<Medication> meds,
    List<DoseLog> logs, {
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final confirmed = confirmedKeys(logs);
    final from = n.add(const Duration(seconds: 1));
    final to = n.add(defaultHorizon);
    ScheduledDose? best;

    for (final med in meds) {
      if (!med.active) continue;
      for (final at in med.occurrences(from, to)) {
        if (confirmed.contains(doseKey(med.id, at))) continue;
        if (best == null || at.isBefore(best.scheduledAt)) {
          best = ScheduledDose(med: med, scheduledAt: at);
        }
      }
    }
    return best;
  }

  /// Полный план для нативного будильника: сначала всё просроченное
  /// (сработает сразу), затем будущие приёмы на [horizon].
  static List<ScheduledDose> alarmPlan(
    List<Medication> meds,
    List<DoseLog> logs, {
    DateTime? now,
    Duration horizon = defaultHorizon,
  }) {
    final n = now ?? DateTime.now();
    final result = <ScheduledDose>[];
    final seen = <String>{};

    for (final dose in due(meds, logs, now: n)) {
      if (seen.add(dose.key)) result.add(dose);
    }

    final confirmed = confirmedKeys(logs);
    final from = n.add(const Duration(seconds: 31));
    final to = n.add(horizon);
    for (final med in meds) {
      if (!med.active) continue;
      for (final at in med.occurrences(from, to)) {
        final key = doseKey(med.id, at);
        if (confirmed.contains(key) || seen.contains(key)) continue;
        seen.add(key);
        result.add(ScheduledDose(med: med, scheduledAt: at));
      }
    }

    result.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return result;
  }

  /// Все приёмы на конкретный день (включая уже подтверждённые).
  static List<HistoryEntry> dayEntries(
    List<Medication> meds,
    List<DoseLog> logs,
    DateTime day, {
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final from = DateTime(day.year, day.month, day.day);
    final to = DateTime(day.year, day.month, day.day, 23, 59, 59);
    final byKey = {for (final log in logs) log.key: log};
    final result = <HistoryEntry>[];
    final seen = <String>{};

    for (final med in meds) {
      for (final at in med.occurrences(from, to)) {
        final key = doseKey(med.id, at);
        final log = byKey[key];
        seen.add(key);
        result.add(HistoryEntry(
          scheduledAt: at,
          medName: med.name,
          dosage: med.dosage,
          confirmedAt: log?.confirmedAt,
          missed: log == null && n.difference(at) > missedAfter,
        ));
      }
    }

    // Подтверждения по удалённым/изменённым лекарствам не теряем.
    for (final log in logs) {
      if (log.scheduledAt.year != day.year ||
          log.scheduledAt.month != day.month ||
          log.scheduledAt.day != day.day) {
        continue;
      }
      if (seen.contains(log.key)) continue;
      result.add(HistoryEntry(
        scheduledAt: log.scheduledAt,
        medName: log.medName,
        dosage: log.dosage,
        confirmedAt: log.confirmedAt,
      ));
    }

    result.sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return result;
  }

  static List<HistoryDay> history(
    List<Medication> meds,
    List<DoseLog> logs, {
    int days = 14,
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final result = <HistoryDay>[];
    for (var i = 0; i < days; i++) {
      final day = DateTime(n.year, n.month, n.day - i);
      final entries = dayEntries(meds, logs, day, now: n);
      if (entries.isNotEmpty) {
        result.add(HistoryDay(day: day, entries: entries));
      }
    }
    return result;
  }

  static AdherenceStats adherence(
    List<Medication> meds,
    List<DoseLog> logs, {
    int days = 7,
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    var taken = 0;
    var missed = 0;
    for (var i = 0; i < days; i++) {
      final day = DateTime(n.year, n.month, n.day - i);
      for (final entry in dayEntries(meds, logs, day, now: n)) {
        if (entry.taken) {
          taken++;
        } else if (entry.missed) {
          missed++;
        }
      }
    }
    return AdherenceStats(taken: taken, missed: missed);
  }
}
