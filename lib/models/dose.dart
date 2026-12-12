import 'medication.dart';

String doseKey(String medId, DateTime scheduledAt) =>
    '$medId@${scheduledAt.toIso8601String()}';

/// Конкретный приём конкретного лекарства в конкретное время.
class ScheduledDose {
  const ScheduledDose({required this.med, required this.scheduledAt});

  final Medication med;
  final DateTime scheduledAt;

  String get key => doseKey(med.id, scheduledAt);

  String get timeLabel => formatMinutes(scheduledAt.hour * 60 + scheduledAt.minute);

  Duration overdueBy(DateTime now) => now.difference(scheduledAt);
}
