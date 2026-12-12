import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/alarm_platform.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _step = 0;
  String _pin = '';

  void _goTo(int step) {
    setState(() => _step = step);
    _controller.animateToPage(
      step,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                children: [
                  const Icon(Icons.medication_outlined, color: AppColors.seed),
                  const SizedBox(width: 8),
                  const Text(
                    'Не забудь!',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  const Spacer(),
                  Text(
                    '${_step + 1} / 4',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_step + 1) / 4,
                  minHeight: 6,
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _WelcomeStep(onNext: () => _goTo(1)),
                  _PermissionsStep(onNext: () => _goTo(2)),
                  _PinStep(
                    onDone: (pin) {
                      _pin = pin;
                      _goTo(3);
                    },
                  ),
                  _ReadyStep(
                    onFinish: () {
                      if (_pin.isEmpty) {
                        _goTo(2);
                        return;
                      }
                      context.read<AppState>().completeOnboarding(_pin);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.alarm_on_outlined,
              size: 48,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Лекарства вовремя.\nБез «потом».',
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Это приложение создано для случая, когда пропустить приём '
            'нельзя. Оно не «откладывает» напоминание: пока ты не '
            'подтвердишь, что выпила всё, вопрос будет возвращаться.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          const _FeatureRow(
            icon: Icons.repeat,
            title: 'Вопрос каждую минуту',
            text: 'Повторяет сигнал и вопрос, пока нет ответа.',
          ),
          const _FeatureRow(
            icon: Icons.lock_outline,
            title: 'Не закрыть случайно',
            text: 'PIN защищает настройки, отключение и выход.',
          ),
          const _FeatureRow(
            icon: Icons.history,
            title: 'История и пропуски',
            text: 'Видно, что и когда было принято.',
          ),
          const SizedBox(height: 24),
          WarningBanner(
            text: 'Кнопки «Отложить» нет. Это сделано намеренно.',
            color: AppColors.danger,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onNext,
              child: const Text('Начать настройку'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: theme.colorScheme.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionsStep extends StatefulWidget {
  const _PermissionsStep({required this.onNext});

  final VoidCallback onNext;

  @override
  State<_PermissionsStep> createState() => _PermissionsStepState();
}

class _PermissionsStepState extends State<_PermissionsStep>
    with WidgetsBindingObserver {
  AndroidPermissionStatus? _status;
  bool _loading = false;

  bool get _isAndroid =>
      context.read<AppState>().platform.isAndroid;
  bool get _isIos => context.read<AppState>().platform.isIos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_isAndroid) _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askNotifications());
  }

  Future<void> _askNotifications() async {
    if (!mounted) return;
    final platform = context.read<AppState>().platform;
    if (platform.isIos) {
      await platform.requestIosPermissions();
    } else if (platform.isAndroid) {
      await platform.requestAndroidNotifications();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (!_isAndroid || !mounted) return;
    setState(() => _loading = true);
    final status =
        await context.read<AppState>().platform.androidPermissionStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _loading = false;
    });
  }

  Future<void> _next() async {
    final status = _status;
    if (_isAndroid && status != null && !status.coreOk) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Не все разрешения выданы'),
          content: const Text(
            'Без уведомлений, точных будильников и полноэкранного режима '
            'сигнал может не сработать. Продолжить всё равно?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Вернуться'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Продолжить'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Разрешения',
          style: theme.textTheme.headlineMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Text(
          _isIos
              ? 'На iPhone навязчивость ограничена системой. Разреши '
                  'уведомления и звук — остальное приложение сделает само.'
              : 'Android требует несколько отдельных разрешений, чтобы '
                  'будильник работал даже на заблокированном экране.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 18),
        if (_isAndroid)
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _PermRow(
                  title: 'Уведомления',
                  subtitle: 'Напоминания и звук',
                  granted: _status?.notifications,
                  onTap: () async {
                    await context
                        .read<AppState>()
                        .platform
                        .requestAndroidNotifications();
                    await Future<void>.delayed(
                      const Duration(milliseconds: 700),
                    );
                    await _refresh();
                  },
                ),
                const Divider(height: 1),
                _PermRow(
                  title: 'Точные будильники',
                  subtitle: 'Срабатывание минута в минуту',
                  granted: _status?.exactAlarms,
                  onTap: () => context
                      .read<AppState>()
                      .platform
                      .openAndroidSettings(AndroidSettingsPage.exactAlarms),
                ),
                const Divider(height: 1),
                _PermRow(
                  title: 'Полноэкранный будильник',
                  subtitle: 'Экран поверх блокировки',
                  granted: _status?.fullScreenIntent,
                  onTap: () => context
                      .read<AppState>()
                      .platform
                      .openAndroidSettings(
                        AndroidSettingsPage.fullScreenIntent,
                      ),
                ),
                const Divider(height: 1),
                _PermRow(
                  title: 'Поверх других приложений',
                  subtitle: 'Возвращать экран, если его свернули',
                  granted: _status?.overlay,
                  onTap: () => context
                      .read<AppState>()
                      .platform
                      .openAndroidSettings(AndroidSettingsPage.overlay),
                ),
                const Divider(height: 1),
                _PermRow(
                  title: 'Без ограничений батареи',
                  subtitle: 'Чтобы система не усыпляла сигнал',
                  granted: _status?.batteryUnrestricted,
                  onTap: () => context
                      .read<AppState>()
                      .platform
                      .openAndroidSettings(AndroidSettingsPage.battery),
                ),
              ],
            ),
          )
        else if (_isIos)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Уведомления и звук'),
                  subtitle: const Text('Нужны для напоминаний'),
                  trailing: TextButton(
                    onPressed: () async {
                      final allowed = await context
                          .read<AppState>()
                          .platform
                          .requestIosPermissions();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            allowed
                                ? 'Уведомления разрешены'
                                : 'Разрешение не выдано',
                          ),
                        ),
                      );
                    },
                    child: const Text('Разрешить'),
                  ),
                ),
                Text(
                  'Ограничение iOS: приложение не может само открыть экран '
                  'поверх других программ. Пока приложение открыто, оно '
                  'играет сигнал и задаёт вопрос каждую минуту; в фоне '
                  'работают повторные уведомления. Для критичных приёмов '
                  'можно запросить у Apple «экстренные оповещения» — это '
                  'отдельное разрешение, которое выдаёт только Apple.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        if (_isAndroid)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'На Xiaomi/Huawei/Samsung дополнительно включи автозапуск '
              'приложения в системных настройках.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 22),
        if (_isAndroid)
          OutlinedButton.icon(
            onPressed: _loading ? null : _refresh,
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: const Text('Проверить разрешения'),
          ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _next, child: const Text('Продолжить')),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => _showLaterDialog(context),
          child: const Text('Зачем это нужно?'),
        ),
      ],
    );
  }

  void _showLaterDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Без разрешений нельзя'),
        content: const Text(
          'Приложение сможет работать, но система может не показать '
          'будильник. Лучше выдать разрешения сейчас — это займёт минуту.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow({
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool? granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ok = granted ?? false;
    return ListTile(
      leading: Icon(
        ok ? Icons.check_circle : Icons.circle_outlined,
        color: ok ? AppColors.success : AppColors.warning,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: ok
          ? const Text('Готово')
          : TextButton(onPressed: onTap, child: const Text('Разрешить')),
    );
  }
}

class _PinStep extends StatefulWidget {
  const _PinStep({required this.onDone});

  final void Function(String pin) onDone;

  @override
  State<_PinStep> createState() => _PinStepState();
}

class _PinStepState extends State<_PinStep> {
  int _stage = 0;
  String _first = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.shield_outlined,
            size: 56,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Придумай PIN',
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Он понадобится, чтобы менять лекарства, отключать напоминания '
            'и выходить из приложения. Не сообщай PIN тому, кто должен '
            'принимать лекарства.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          PinPad(
            key: ValueKey(_stage),
            title: _stage == 0 ? 'Новый PIN' : 'Повтори PIN',
            subtitle: _stage == 0
                ? 'Четыре цифры'
                : 'Введи те же четыре цифры',
            mismatchMessage: 'PIN не совпал',
            onSubmit: (pin) async {
              if (_stage == 0) {
                _first = pin;
                setState(() => _stage = 1);
                return true;
              }
              if (pin != _first) return false;
              widget.onDone(pin);
              return true;
            },
          ),
          if (_stage == 1)
            TextButton(
              onPressed: () => setState(() => _stage = 0),
              child: const Text('Начать заново'),
            ),
        ],
      ),
    );
  }
}

class _ReadyStep extends StatelessWidget {
  const _ReadyStep({required this.onFinish});

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 30),
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 62,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Всё готово',
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Text(
            'Осталось добавить препараты и время приёма. '
            'Расписание можно менять в любой момент — но только с PIN.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          WarningBanner(
            text: 'Проверь будильник в настройках после добавления '
                'первого препарата. На некоторых телефонах нужно '
                'разрешить автозапуск.',
            color: AppColors.warning,
            icon: Icons.tips_and_updates_outlined,
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onFinish,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Войти в приложение'),
            ),
          ),
        ],
      ),
    );
  }
}
