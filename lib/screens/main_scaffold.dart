import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../screens/history_screen.dart';
import '../screens/meds_screen.dart';
import '../screens/today_screen.dart';
import '../state/app_state.dart';
import '../widgets/navigation.dart';
import '../widgets/pin_dialog.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _index = 0;

  static const _titles = ['Сегодня', 'Препараты', 'История'];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || !context.mounted) return;
        if (state.alarmRaisedAt != null) return;
        if (_index != 0) {
          setState(() => _index = 0);
          return;
        }
        final allowed = await requirePin(
          context,
          state,
          title: 'PIN, чтобы выйти',
        );
        if (allowed) SystemNavigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_index]),
          actions: [
            IconButton(
              tooltip: 'Настройки',
              onPressed: () => openSettings(context),
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: IndexedStack(
            index: _index,
            children: const [
              TodayScreen(),
              MedsScreen(),
              HistoryScreen(),
            ],
          ),
        ),
        floatingActionButton: _index == 1
            ? FloatingActionButton.extended(
                onPressed: () => openMedEditor(context),
                icon: const Icon(Icons.add),
                label: const Text('Препарат'),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'Сегодня',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              selectedIcon: Icon(Icons.medication),
              label: 'Препараты',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history),
              label: 'История',
            ),
          ],
        ),
      ),
    );
  }
}
