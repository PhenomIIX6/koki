import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:koki/app.dart';
import 'package:koki/data/local_store.dart';
import 'package:koki/models/medication.dart';
import 'package:koki/services/alarm_platform.dart';
import 'package:koki/state/app_state.dart';

Future<AppState> buildState() async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(store: LocalStore(), platform: AlarmPlatform());
  await state.init();
  await state.completeOnboarding('1234');
  return state;
}

Medication dueMedication() {
  final now = DateTime.now();
  final at = now.subtract(const Duration(minutes: 30));
  return Medication(
    id: 'm1',
    name: 'Метформин',
    dosage: '500 мг',
    form: MedForm.tablet,
    minutes: [at.hour * 60 + at.minute],
    weekdays: {1, 2, 3, 4, 5, 6, 7},
    startDate: now.subtract(const Duration(days: 1)),
    notes: '',
    active: true,
    createdAt: now.subtract(const Duration(days: 1)),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
  });

  testWidgets('показывает сегодняшний приём и следующий будильник', (tester) async {
    final state = await buildState();
    final med = dueMedication();
    await state.saveMedication(med);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const MedApp()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('СЛЕДУЮЩИЙ ПРИЁМ'), findsOneWidget);
    expect(find.text('Метформин'), findsWidgets);
    expect(find.textContaining('Сегодня'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('подтверждение приёма требует отметить препарат', (tester) async {
    final state = await buildState();
    final med = dueMedication();
    await state.saveMedication(med);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const MedApp()),
    );
    await tester.pump();

    state.raiseAlarmManually();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Ты уже приняла?'), findsOneWidget);
    expect(find.text('Метформин'), findsWidgets);

    final time = med.minutes.first;
    final label = '${formatMinutes(time)} · Метформин';
    expect(find.text(label), findsOneWidget);

    var button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Да, всё выпила'),
    );
    expect(button.onPressed, isNull);

    await tester.tap(find.text(label));
    await tester.pump();

    button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Да, всё выпила'),
    );
    expect(button.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Да, всё выпила'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Ты уже приняла?'), findsNothing);
    expect(state.logs.length, 1);
    expect(state.logs.single.medName, 'Метформин');
    expect(state.dueDoses(), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('тестовый будильник запускается и останавливается', (tester) async {
    final state = await buildState();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const MedApp()),
    );
    await tester.pump();

    await state.startTestAlarm();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Проверка будильника'), findsOneWidget);
    expect(find.text('Всё работает — остановить'), findsOneWidget);

    await tester.tap(find.text('Всё работает — остановить'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Проверка будильника'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
