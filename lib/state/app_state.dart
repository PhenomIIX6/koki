import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../data/local_store.dart';
import '../models/dose.dart';
import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/settings.dart';
import '../services/alarm_platform.dart';
import '../services/dose_scheduler.dart';
import '../services/security.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({required this.store, required this.platform});

  final LocalStore store;
  final AlarmPlatform platform;

  List<Medication> meds = [];
  List<DoseLog> logs = [];
  AppSettings settings = const AppSettings();

  bool _ready = false;
  bool locked = false;
  DateTime? alarmRaisedAt;
  bool testAlarmActive = false;

  Timer? _watchTimer;
  DateTime? _pausedAt;

  bool get ready => _ready;
  bool get hasMeds => meds.isNotEmpty;

  Future<void> init() async {
    meds = await store.loadMeds();
    logs = await store.loadLogs();
    settings = await store.loadSettings();
    locked = settings.onboardingDone && settings.hasPin;

    WidgetsBinding.instance.addObserver(this);
    await platform.init(onAlarm: _handleAlarmPayload);

    final launchPayload = await platform.consumeLaunchPayload();
    if (launchPayload != null) {
      _handleAlarmPayload(launchPayload);
    }

    if (settings.onboardingDone) {
      await _scheduleAlarms();
    }

    _watchTimer =
        Timer.periodic(const Duration(seconds: 15), (_) => _tick());
    _ready = true;
    _tick();
    notifyListeners();
  }

  // ------------------------------------------------------------ расписание

  List<ScheduledDose> dueDoses({DateTime? now}) =>
      DoseScheduler.due(meds, logs, now: now);

  ScheduledDose? get nextDose => DoseScheduler.next(meds, logs);

  bool isConfirmed(ScheduledDose dose) =>
      logs.any((log) => log.key == dose.key);

  Future<void> nudge() => platform.vibrateNudge();

  List<HistoryEntry> entriesForDay(DateTime day) =>
      DoseScheduler.dayEntries(meds, logs, day);

  List<HistoryEntry> get todayEntries =>
      entriesForDay(DateTime.now());

  List<HistoryDay> history({int days = 14}) =>
      DoseScheduler.history(meds, logs, days: days);

  AdherenceStats stats({int days = 7}) =>
      DoseScheduler.adherence(meds, logs, days: days);

  String payloadForDose(ScheduledDose dose) => jsonEncode({
        'medId': dose.med.id,
        'medName': dose.med.name,
        'dosage': dose.med.dosage,
        'scheduledAt': dose.scheduledAt.toIso8601String(),
        'repeatMinutes': 1,
        'maxVolume': settings.maxVolume,
      });

  Future<void> _scheduleAlarms() async {
    if (!settings.onboardingDone) return;
    final now = DateTime.now();
    final plan = DoseScheduler.alarmPlan(meds, logs, now: now);
    const maxAlarms = 160;
    final requests = <AlarmRequest>[];

    for (var i = 0; i < plan.length && i < maxAlarms; i++) {
      final dose = plan[i];
      final trigger = dose.scheduledAt.isAfter(now)
          ? dose.scheduledAt
          : now.add(const Duration(seconds: 3));
      requests.add(AlarmRequest(
        id: 5000 + i,
        triggerAt: trigger,
        payload: payloadForDose(dose),
      ));
    }

    await platform.scheduleAndroid(requests);
    await platform.scheduleIos(plan, maxVolume: settings.maxVolume);
  }

  Future<void> reschedule() => _scheduleAlarms();

  // -------------------------------------------------------------- будильник

  void _handleAlarmPayload(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final isTest = map['test'] == true;
      // Старый payload мог остаться в Intent после подтверждения.
      // Не показываем пустой экран: будильник нужен только при
      // реальном непринятом приёме.
      if (!isTest && dueDoses().isEmpty) return;
      if (isTest) testAlarmActive = true;
      alarmRaisedAt ??= DateTime.now();
      notifyListeners();
    } catch (e) {
      debugPrint('bad alarm payload: $e');
    }
  }

  void _tick() {
    if (!settings.onboardingDone) return;
    final due = dueDoses();
    if (due.isEmpty) {
      if (alarmRaisedAt != null && !testAlarmActive) {
        alarmRaisedAt = null;
        platform.stopInAppSiren();
        notifyListeners();
      }
      return;
    }
    if (alarmRaisedAt == null) {
      _raiseAlarm();
    }
  }

  void _raiseAlarm() {
    alarmRaisedAt = DateTime.now();
    notifyListeners();
  }

  /// Вызывается экраном будильника, чтобы гарантировать звук, даже если
  /// системный alarm не успел сработать (например, нет exact-alarm).
  Future<void> ensureAlarmSound() async {
    if (testAlarmActive) {
      if (!platform.isAndroid) await platform.startInAppSiren();
      return;
    }
    final due = dueDoses();
    if (due.isEmpty) return;
    await platform.startAlarm(payloadForDose(due.first));
  }

  void raiseAlarmManually() {
    if (dueDoses().isNotEmpty) _raiseAlarm();
  }

  Future<void> confirmDoses(List<ScheduledDose> doses) async {
    final now = DateTime.now();
    final existing = logs.map((log) => log.key).toSet();
    for (final dose in doses) {
      if (existing.contains(dose.key)) continue;
      existing.add(dose.key);
      logs.add(DoseLog(
        medId: dose.med.id,
        medName: dose.med.name,
        dosage: dose.med.dosage,
        scheduledAt: dose.scheduledAt,
        confirmedAt: now,
      ));
    }
    await store.saveLogs(logs);

    testAlarmActive = false;
    final stillDue = dueDoses();
    if (stillDue.isEmpty) {
      await platform.stopAlarm();
      alarmRaisedAt = null;
    } else {
      alarmRaisedAt ??= DateTime.now();
      await platform.startAlarm(payloadForDose(stillDue.first));
    }
    await _scheduleAlarms();
    notifyListeners();
  }

  Future<void> finishTestAlarm() async {
    testAlarmActive = false;
    alarmRaisedAt = null;
    await platform.stopAlarm();
    notifyListeners();
  }

  Future<void> dismissIdleAlarm() async {
    testAlarmActive = false;
    alarmRaisedAt = null;
    await platform.stopAlarm();
    notifyListeners();
  }

  Future<void> startTestAlarm() async {
    testAlarmActive = true;
    alarmRaisedAt = DateTime.now();
    notifyListeners();
    await platform.triggerTestAlarm();
  }

  // ---------------------------------------------------------------- лекарства

  Future<void> saveMedication(Medication medication) async {
    final index = meds.indexWhere((m) => m.id == medication.id);
    if (index >= 0) {
      meds[index] = medication;
    } else {
      meds.add(medication);
    }
    await store.saveMeds(meds);
    await _scheduleAlarms();
    notifyListeners();
  }

  Future<void> deleteMedication(String id) async {
    meds.removeWhere((m) => m.id == id);
    await store.saveMeds(meds);
    await _scheduleAlarms();
    notifyListeners();
  }

  Future<void> setMedicationActive(String id, bool active) async {
    final index = meds.indexWhere((m) => m.id == id);
    if (index < 0) return;
    meds[index] = meds[index].copyWith(active: active);
    await store.saveMeds(meds);
    await _scheduleAlarms();
    notifyListeners();
  }

  // -------------------------------------------------------------------- PIN

  bool verifyPin(String pin) {
    if (!settings.hasPin) return true;
    return Security.verifyPin(pin, settings.pinSalt, settings.pinHash);
  }

  Future<void> completeOnboarding(String pin) async {
    final salt = Security.newSalt();
    settings = settings.copyWith(
      onboardingDone: true,
      pinSalt: salt,
      pinHash: Security.hashPin(pin, salt),
    );
    locked = false;
    await store.saveSettings(settings);
    await _scheduleAlarms();
    _tick();
    notifyListeners();
  }

  Future<bool> unlock(String pin) async {
    if (!verifyPin(pin)) return false;
    locked = false;
    notifyListeners();
    return true;
  }

  void lockNow() {
    if (!settings.hasPin) return;
    locked = true;
    notifyListeners();
  }

  Future<bool> changePin(String oldPin, String newPin) async {
    if (!verifyPin(oldPin)) return false;
    final salt = Security.newSalt();
    settings = settings.copyWith(
      pinSalt: salt,
      pinHash: Security.hashPin(newPin, salt),
    );
    await store.saveSettings(settings);
    notifyListeners();
    return true;
  }

  Future<void> setAutoLock(bool value) async {
    settings = settings.copyWith(autoLock: value);
    await store.saveSettings(settings);
    notifyListeners();
  }

  Future<void> setMaxVolume(bool value) async {
    settings = settings.copyWith(maxVolume: value);
    await store.saveSettings(settings);
    await _scheduleAlarms();
    notifyListeners();
  }

  // -------------------------------------------------------------- lifecycle

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _onResumed();
    }
  }

  Future<void> _onResumed() async {
    final pausedAt = _pausedAt;
    _pausedAt = null;

    if (settings.onboardingDone &&
        settings.autoLock &&
        settings.hasPin &&
        pausedAt != null &&
        DateTime.now().difference(pausedAt) > const Duration(seconds: 30)) {
      locked = true;
    }

    final payload = await platform.consumeLaunchPayload();
    if (payload != null) _handleAlarmPayload(payload);

    if (settings.onboardingDone) {
      await _scheduleAlarms();
    }
    _tick();
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchTimer?.cancel();
    platform.dispose();
    super.dispose();
  }
}
