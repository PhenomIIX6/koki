import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/local_store.dart';
import 'services/alarm_platform.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'ru_RU';
  await initializeDateFormatting('ru_RU');

  final state = AppState(
    store: LocalStore(),
    platform: AlarmPlatform(),
  );
  await state.init();

  runApp(
    ChangeNotifierProvider.value(
      value: state,
      child: const MedApp(),
    ),
  );
}
