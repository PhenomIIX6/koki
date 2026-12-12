import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:koki/app.dart';
import 'package:koki/data/local_store.dart';
import 'package:koki/services/alarm_platform.dart';
import 'package:koki/state/app_state.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
  });

  testWidgets('первый запуск показывает онбординг', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(
      store: LocalStore(),
      platform: AlarmPlatform(),
    );
    await state.init();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MedApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Начать настройку'), findsOneWidget);
    expect(find.text('Лекарства вовремя.\nБез «потом».'), findsOneWidget);

    state.dispose();
  });
}
