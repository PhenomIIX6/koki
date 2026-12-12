import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dose_log.dart';
import '../models/medication.dart';
import '../models/settings.dart';

class LocalStore {
  static const _medsKey = 'koki.meds.v1';
  static const _logsKey = 'koki.logs.v1';
  static const _settingsKey = 'koki.settings.v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<Medication>> loadMeds() async {
    final raw = (await _p).getString(_medsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(Medication.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMeds(List<Medication> meds) async {
    await (await _p).setString(
      _medsKey,
      jsonEncode(meds.map((m) => m.toJson()).toList()),
    );
  }

  Future<List<DoseLog>> loadLogs() async {
    final raw = (await _p).getString(_logsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(DoseLog.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLogs(List<DoseLog> logs) async {
    await (await _p).setString(
      _logsKey,
      jsonEncode(logs.map((l) => l.toJson()).toList()),
    );
  }

  Future<AppSettings> loadSettings() async {
    final raw = (await _p).getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await (await _p).setString(_settingsKey, jsonEncode(settings.toJson()));
  }
}
