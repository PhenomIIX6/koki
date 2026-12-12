import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/medication.dart';
import '../screens/med_edit_screen.dart';
import '../screens/settings_screen.dart';
import '../state/app_state.dart';
import 'pin_dialog.dart';

Future<void> openMedEditor(
  BuildContext context, {
  Medication? medication,
}) async {
  final state = context.read<AppState>();
  final allowed = await requirePin(
    context,
    state,
    title: medication == null ? 'PIN, чтобы добавить' : 'PIN, чтобы изменить',
  );
  if (!allowed || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => MedEditScreen(medication: medication)),
  );
}

Future<void> openSettings(BuildContext context) async {
  final state = context.read<AppState>();
  final allowed = await requirePin(context, state, title: 'PIN для настроек');
  if (!allowed || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const SettingsScreen()),
  );
}
