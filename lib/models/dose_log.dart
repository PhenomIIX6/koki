import 'dose.dart';

/// Факт подтверждённого приёма. Хранит снимок названия, чтобы история
/// не ломалась после редактирования или удаления лекарства.
class DoseLog {
  const DoseLog({
    required this.medId,
    required this.medName,
    required this.dosage,
    required this.scheduledAt,
    required this.confirmedAt,
  });

  final String medId;
  final String medName;
  final String dosage;
  final DateTime scheduledAt;
  final DateTime confirmedAt;

  String get key => doseKey(medId, scheduledAt);

  int get delayMinutes => confirmedAt.difference(scheduledAt).inMinutes;

  Map<String, dynamic> toJson() => {
        'medId': medId,
        'medName': medName,
        'dosage': dosage,
        'scheduledAt': scheduledAt.toIso8601String(),
        'confirmedAt': confirmedAt.toIso8601String(),
      };

  factory DoseLog.fromJson(Map<String, dynamic> json) {
    return DoseLog(
      medId: json['medId'] as String,
      medName: json['medName'] as String? ?? 'Лекарство',
      dosage: json['dosage'] as String? ?? '',
      scheduledAt: DateTime.parse(json['scheduledAt'] as String),
      confirmedAt: DateTime.parse(json['confirmedAt'] as String),
    );
  }
}
