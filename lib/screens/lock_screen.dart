import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/pin_pad.dart';

class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF083344),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_outline,
                      size: 42,
                      color: Color(0xFF083344),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Приложение заблокировано',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'PIN защищает расписание и настройки напоминаний.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 26),
                  Theme(
                    data: theme.copyWith(
                      colorScheme: theme.colorScheme.copyWith(
                        onSurface: Colors.white,
                        onSurfaceVariant: Colors.white70,
                        surfaceContainerHighest: Colors.white24,
                        outlineVariant: Colors.white24,
                        primary: Colors.white,
                      ),
                      textTheme: theme.textTheme.apply(
                        bodyColor: Colors.white,
                        displayColor: Colors.white,
                      ),
                      iconTheme:
                          const IconThemeData(color: Colors.white),
                    ),
                    child: PinPad(
                      title: 'Введи PIN',
                      onSubmit: state.unlock,
                      mismatchMessage: 'Неверный PIN',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
