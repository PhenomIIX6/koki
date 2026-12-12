import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onSubmit,
    this.subtitle,
    this.onCancel,
    this.length = 4,
    this.compact = false,
    this.mismatchMessage = 'Неверный PIN',
  });

  final String title;
  final String? subtitle;
  final Future<bool> Function(String pin) onSubmit;
  final VoidCallback? onCancel;
  final int length;
  final bool compact;
  final String mismatchMessage;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  Future<void> _tap(String digit) async {
    if (_busy || _pin.length >= widget.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == widget.length) {
      final pin = _pin;
      setState(() => _busy = true);
      final ok = await widget.onSubmit(pin);
      if (!mounted) return;
      if (!ok) {
        HapticFeedback.heavyImpact();
        setState(() {
          _pin = '';
          _busy = false;
          _error = widget.mismatchMessage;
        });
      } else {
        setState(() => _busy = false);
      }
    }
  }

  void _backspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keySize = widget.compact ? 58.0 : 66.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.subtitle!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.length, (index) {
            final filled = index < _pin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: filled ? 18 : 16,
              height: filled ? 18 : 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surfaceContainerHighest,
                border: Border.all(
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
            );
          }),
        ),
        SizedBox(
          height: 34,
          child: Center(
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _error ?? '',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['cancel', '0', 'back'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final key in row)
                  SizedBox(
                    width: keySize + 18,
                    height: keySize,
                    child: _buildKey(key, keySize),
                  ),
              ],
            ),
          ),
        if (widget.onCancel != null)
          TextButton(
            onPressed: widget.onCancel,
            child: const Text('Отмена'),
          ),
      ],
    );
  }

  Widget _buildKey(String key, double size) {
    if (key == 'cancel') {
      return widget.onCancel == null
          ? const SizedBox.shrink()
          : IconButton(
              onPressed: widget.onCancel,
              icon: const Icon(Icons.close),
            );
    }
    if (key == 'back') {
      return IconButton(
        onPressed: _backspace,
        icon: const Icon(Icons.backspace_outlined),
      );
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _busy ? null : () => _tap(key),
          child: Center(
            child: Text(
              key,
              style: TextStyle(
                fontSize: size * 0.38,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
