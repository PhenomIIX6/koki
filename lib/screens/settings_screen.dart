import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/alarm_platform.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pin_dialog.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final platform = state.platform;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SectionTitle('Безопасность'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.password_outlined),
                  title: const Text('Сменить PIN'),
                  subtitle: const Text('PIN защищает настройки и отключение'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final result = await showDialog<bool>(
                      context: context,
                      builder: (_) => ChangePinDialog(state: state),
                    );
                    if (result == true && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('PIN изменён')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.lock_clock_outlined),
                  title: const Text('Блокировать после паузы'),
                  subtitle: const Text('Спрашивать PIN при возврате в приложение'),
                  value: state.settings.autoLock,
                  onChanged: state.setAutoLock,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Заблокировать сейчас'),
                  onTap: () {
                    state.lockNow();
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              ],
            ),
          ),
          const SectionTitle('Будильник'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Максимальная громкость'),
                  subtitle: const Text('Выкручивать громкость будильника на максимум'),
                  value: state.settings.maxVolume,
                  onChanged: state.setMaxVolume,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Проверить будильник'),
                  subtitle: const Text('Запустить тестовый сигнал и экран подтверждения'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: state.startTestAlarm,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('Пересчитать расписание'),
                  subtitle: const Text('Обновить системные будильники на 7 дней вперёд'),
                  onTap: () async {
                    await state.reschedule();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Расписание обновлено: '
                          '${state.meds.where((m) => m.active).length} активных препаратов',
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.medication_outlined),
                  title: const Text('Активных препаратов'),
                  trailing: Text(
                    '${state.meds.where((m) => m.active).length}',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          if (platform.isAndroid)
            const _AndroidPermissionsSection()
          else if (platform.isIos)
            const _IosPermissionsSection(),
          const SectionTitle('О приложении'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Не забудь! · версия 1.0.0',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Приложение напоминает о приёме лекарств и не даёт '
                  '«отложить» вопрос. Все данные хранятся только на этом '
                  'устройстве, без сервера и рекламы.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  platform.isIos
                      ? 'Ограничение iOS: система не позволяет приложению '
                          'самовольно открывать экран поверх других программ '
                          'и обходить беззвучный режим без специального '
                          'разрешения Apple. Поэтому на iPhone уведомления '
                          'повторяются ограниченное время, а максимально '
                          'навязчивый режим работает, пока приложение открыто.'
                      : 'Приложение не является медицинским устройством. '
                          'Если приём критичен по времени, дополнительно '
                          'предупреди близкого человека.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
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

class _IosPermissionsSection extends StatefulWidget {
  const _IosPermissionsSection();

  @override
  State<_IosPermissionsSection> createState() => _IosPermissionsSectionState();
}

class _IosPermissionsSectionState extends State<_IosPermissionsSection> {
  bool _busy = false;

  Future<void> _request() async {
    setState(() => _busy = true);
    final allowed =
        await context.read<AppState>().platform.requestIosPermissions();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          allowed
              ? 'Уведомления разрешены'
              : 'Уведомления не разрешены. Включи их в настройках iOS.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Разрешения'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Уведомления'),
                subtitle: const Text(
                  'Нужны для напоминаний, когда приложение закрыто',
                ),
                trailing: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: _request,
                        child: const Text('Разрешить'),
                      ),
              ),
              Text(
                'Для максимальной навязчивости включи в настройках iOS: '
                '«Экстренные оповещения» (если доступны), звук и показ на '
                'экране блокировки. Полноэкранный будильник без разрешения '
                'Apple невозможен — это ограничение системы, а не приложения.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AndroidPermissionsSection extends StatefulWidget {
  const _AndroidPermissionsSection();

  @override
  State<_AndroidPermissionsSection> createState() =>
      _AndroidPermissionsSectionState();
}

class _AndroidPermissionsSectionState extends State<_AndroidPermissionsSection>
    with WidgetsBindingObserver {
  AndroidPermissionStatus? _status;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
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
    if (!mounted) return;
    setState(() => _refreshing = true);
    final status =
        await context.read<AppState>().platform.androidPermissionStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _refreshing = false;
    });
  }

  Future<void> _notifications() async {
    await context.read<AppState>().platform.requestAndroidNotifications();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await _refresh();
  }

  Future<void> _open(AndroidSettingsPage page) async {
    await context.read<AppState>().platform.openAndroidSettings(page);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Разрешения Android',
          trailing: IconButton(
            onPressed: _refreshing ? null : _refresh,
            tooltip: 'Обновить',
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ),
        if (status != null && !status.coreOk)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: WarningBanner(
              text: 'Не все критичные разрешения выданы — будильник может '
                  'не сработать.',
              onTap: _refresh,
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _PermissionRow(
                icon: Icons.notifications_outlined,
                title: 'Уведомления',
                subtitle: 'Без них не будет напоминаний',
                granted: status?.notifications,
                actionLabel: 'Разрешить',
                onAction: _notifications,
              ),
              const Divider(height: 1),
              _PermissionRow(
                icon: Icons.alarm_outlined,
                title: 'Точные будильники',
                subtitle: 'Срабатывание ровно в указанное время',
                granted: status?.exactAlarms,
                actionLabel: 'Открыть',
                onAction: () => _open(AndroidSettingsPage.exactAlarms),
              ),
              const Divider(height: 1),
              _PermissionRow(
                icon: Icons.fullscreen_outlined,
                title: 'Полноэкранные уведомления',
                subtitle: 'Открывать экран будильника на заблокированном экране',
                granted: status?.fullScreenIntent,
                actionLabel: 'Открыть',
                onAction: () => _open(AndroidSettingsPage.fullScreenIntent),
              ),
              const Divider(height: 1),
              _PermissionRow(
                icon: Icons.layers_outlined,
                title: 'Поверх других приложений',
                subtitle: 'Возвращать экран будильника, если его свернули',
                granted: status?.overlay,
                actionLabel: 'Разрешить',
                onAction: () => _open(AndroidSettingsPage.overlay),
                optional: true,
              ),
              const Divider(height: 1),
              _PermissionRow(
                icon: Icons.battery_saver_outlined,
                title: 'Без ограничений батареи',
                subtitle: 'Чтобы система не усыпляла будильник',
                granted: status?.batteryUnrestricted,
                actionLabel: 'Открыть',
                onAction: () => _open(AndroidSettingsPage.battery),
                optional: true,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text(
            'На некоторых прошивках (Xiaomi, Huawei, Samsung) нужно '
            'дополнительно разрешить автозапуск в настройках телефона.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
    this.optional = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool? granted;
  final String actionLabel;
  final VoidCallback onAction;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final ok = granted ?? false;
    final color = ok
        ? AppColors.success
        : optional
            ? AppColors.warning
            : AppColors.danger;

    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: ok
          ? const Icon(Icons.check_circle, color: AppColors.success)
          : TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
    );
  }
}
