import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'screens/alarm_overlay.dart';
import 'screens/lock_screen.dart';
import 'screens/main_scaffold.dart';
import 'screens/onboarding_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

class MedApp extends StatelessWidget {
  const MedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Не забудь!',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('ru', 'RU'),
      supportedLocales: const [
        Locale('ru', 'RU'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const RootGate(),
      builder: (context, child) {
        return Consumer<AppState>(
          builder: (context, state, _) {
            return Stack(
              children: [
                if (child != null) Positioned.fill(child: child),
                if (state.alarmRaisedAt != null)
                  Positioned.fill(
                    child: AlarmOverlay(
                      key: ValueKey(
                        state.alarmRaisedAt!.millisecondsSinceEpoch,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (!state.ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!state.settings.onboardingDone) {
      return const OnboardingScreen();
    }
    if (state.locked) {
      return const LockScreen();
    }
    return const MainScaffold();
  }
}
