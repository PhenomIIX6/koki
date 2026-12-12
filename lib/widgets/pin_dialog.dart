import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'pin_pad.dart';

/// Запрашивает PIN и возвращает true, если он верный.
Future<bool> requirePin(
  BuildContext context,
  AppState state, {
  String title = 'Введите PIN',
}) async {
  if (!state.settings.hasPin) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => PinDialog(state: state, title: title),
  );
  return result == true;
}

class PinDialog extends StatelessWidget {
  const PinDialog({super.key, required this.state, required this.title});

  final AppState state;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: PinPad(
            title: title,
            subtitle: 'PIN защищает расписание и настройки напоминаний.',
            compact: true,
            onCancel: () => Navigator.of(context).pop(false),
            onSubmit: (pin) async {
              if (!state.verifyPin(pin)) return false;
              if (context.mounted) Navigator.of(context).pop(true);
              return true;
            },
          ),
        ),
      ),
    );
  }
}

class ChangePinDialog extends StatefulWidget {
  const ChangePinDialog({super.key, required this.state});

  final AppState state;

  @override
  State<ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<ChangePinDialog> {
  int _stage = 0;
  String _oldPin = '';
  String _newPin = '';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final titles = [
      'Текущий PIN',
      'Новый PIN',
      'Повтори новый PIN',
    ];
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: PinPad(
            key: ValueKey(_stage),
            title: titles[_stage],
            compact: true,
            mismatchMessage:
                _stage == 0 ? 'Неверный PIN' : 'PIN не совпал',
            onCancel: () => Navigator.of(context).pop(false),
            onSubmit: (pin) async {
              if (_stage == 0) {
                if (!state.verifyPin(pin)) return false;
                _oldPin = pin;
                setState(() => _stage = 1);
                return true;
              }
              if (_stage == 1) {
                _newPin = pin;
                setState(() => _stage = 2);
                return true;
              }
              if (pin != _newPin) return false;
              final ok = await state.changePin(_oldPin, pin);
              if (!context.mounted) return ok;
              if (ok) Navigator.of(context).pop(true);
              return ok;
            },
          ),
        ),
      ),
    );
  }
}
