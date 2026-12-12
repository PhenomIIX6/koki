import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/dose.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';

class AlarmOverlay extends StatefulWidget {
  const AlarmOverlay({super.key});

  @override
  State<AlarmOverlay> createState() => _AlarmOverlayState();
}

class _AlarmOverlayState extends State<AlarmOverlay>
    with SingleTickerProviderStateMixin {
  late final AppState _state;
  late final AnimationController _pulse;

  Timer? _ticker;
  Timer? _questionTimer;
  DateTime _nextQuestionAt = DateTime.now().add(const Duration(minutes: 1));
  int _questionIndex = 0;
  final Set<String> _checked = {};
  bool _pleaded = false;
  bool _busy = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _state.ensureAlarmSound();
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _questionTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {
        _questionIndex++;
        _nextQuestionAt = DateTime.now().add(const Duration(minutes: 1));
      });
      HapticFeedback.heavyImpact();
      _state.platform.vibrateNudge();
      _state.ensureAlarmSound();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _questionTimer?.cancel();
    _pulse.dispose();
    _state.platform.stopInAppSiren();
    super.dispose();
  }

  Future<void> _confirm(List<ScheduledDose> due) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _state.confirmDoses(due);
    } catch (e) {
      if (mounted) setState(() => _notice = 'Не удалось сохранить: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final due = state.dueDoses(now: now);

    if (state.testAlarmActive) {
      return _shell(
        now: now,
        child: _TestContent(
          now: now,
          onStop: () async {
            await state.finishTestAlarm();
          },
        ),
      );
    }

    if (due.isEmpty) {
      return _shell(
        now: now,
        child: _EmptyContent(
          onClose: () async {
            await state.dismissIdleAlarm();
          },
        ),
      );
    }

    final unchecked = due.where((d) => !_checked.contains(d.key)).toList();
    final pool = unchecked.isNotEmpty ? unchecked : due;
    final current = pool[_questionIndex % pool.length];
    final allChecked = due.every((d) => _checked.contains(d.key));
    final secondsLeft =
        _nextQuestionAt.difference(now).inSeconds.clamp(0, 60).toInt();

    return _shell(
      now: now,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Column(
              children: [
                Text(
                  allChecked ? 'Всё отмечено' : 'Ты уже приняла?',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  allChecked ? 'Нажми кнопку ниже' : current.med.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (!allChecked && current.med.dosage.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    current.med.dosage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 17,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFCDD2).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    overdueLabel(now.difference(current.scheduledAt)),
                    style: const TextStyle(
                      color: Color(0xFFFFCDD2),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Следующий вопрос через $secondsLeft сек',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Отметь каждый препарат, который ты приняла:',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          for (final dose in due)
            _CheckRow(
              dose: dose,
              now: now,
              checked: _checked.contains(dose.key),
              onTap: () {
                setState(() {
                  if (_checked.contains(dose.key)) {
                    _checked.remove(dose.key);
                  } else {
                    _checked.add(dose.key);
                  }
                });
                HapticFeedback.selectionClick();
              },
            ),
          const SizedBox(height: 8),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _notice!,
                style: const TextStyle(color: Color(0xFFFFCDD2)),
              ),
            ),
          if (_pleaded)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE082).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Хорошо, что честно. Но напоминание не отключится: прими '
                'лекарство прямо сейчас и отметь его. Если стало плохо — '
                'позвони близкому или врачу.',
                style: TextStyle(
                  color: Color(0xFFFFE082),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          Text(
            allChecked
                ? 'Все препараты отмечены. Подтверди приём.'
                : 'Кнопка станет активной, когда будут отмечены все пункты.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.alarmTop,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.18),
              disabledForegroundColor: Colors.white54,
              minimumSize: const Size(0, 60),
            ),
            onPressed: allChecked && !_busy ? () => _confirm(due) : null,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle),
            label: const Text(
              'Да, всё выпила',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () {
              setState(() => _pleaded = true);
              HapticFeedback.heavyImpact();
              _state.platform.vibrateNudge();
              _state.ensureAlarmSound();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: Text(
              _pleaded
                  ? 'Я ещё не приняла — напоминай'
                  : 'Ещё не приняла',
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '«Отложить» нет. Если свернуть приложение, будильник вернётся '
            'через минуту и будет звучать снова.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _shell({required DateTime now, required Widget child}) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.alarmBottom,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        color: AppColors.alarmBottom,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.alarmTop, AppColors.alarmBottom],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Row(
                    children: [
                      ScaleTransition(
                        scale: Tween(begin: 0.88, end: 1.12).animate(
                          CurvedAnimation(
                            parent: _pulse,
                            curve: Curves.easeInOut,
                          ),
                        ),
                        child: const Icon(
                          Icons.notifications_active,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ПОРА ПРИНИМАТЬ',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.3,
                              ),
                            ),
                            Text(
                              formatClock(now),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.dose,
    required this.now,
    required this.checked,
    required this.onTap,
  });

  final ScheduledDose dose;
  final DateTime now;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lateBy = now.difference(dose.scheduledAt);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white.withValues(alpha: checked ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: checked ? Colors.white : Colors.transparent,
                    border: Border.all(
                      color: checked ? Colors.white : Colors.white54,
                      width: 2,
                    ),
                  ),
                  child: checked
                      ? const Icon(
                          Icons.check,
                          size: 18,
                          color: AppColors.alarmTop,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${dose.timeLabel} · ${dose.med.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (dose.med.dosage.isNotEmpty)
                        Text(
                          dose.med.dosage,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 13,
                          ),
                        ),
                      if (lateBy.inMinutes >= 1)
                        Text(
                          overdueLabel(lateBy),
                          style: const TextStyle(
                            color: Color(0xFFFFCDD2),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TestContent extends StatelessWidget {
  const _TestContent({required this.now, required this.onStop});

  final DateTime now;
  final Future<void> Function() onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.verified_outlined, color: Colors.white, size: 72),
        const SizedBox(height: 18),
        const Text(
          'Проверка будильника',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Если ты видишь этот экран и слышишь сигнал — приложение '
          'сможет разбудить и потребовать ответ.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 16),
        Text(
          formatClock(now),
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 14,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.alarmTop,
          ),
          onPressed: () async => onStop(),
          child: const Text('Всё работает — остановить'),
        ),
        const SizedBox(height: 14),
        const Text(
          'В настоящем напоминании кнопка остановки появится только '
          'после отметки всех препаратов.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }
}

class _EmptyContent extends StatelessWidget {
  const _EmptyContent({required this.onClose});

  final Future<void> Function() onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.check_circle_outline, color: Colors.white, size: 72),
        const SizedBox(height: 18),
        const Text(
          'Активных приёмов нет',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Возможно, приём уже подтверждён или расписание изменилось.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.45),
        ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.alarmTop,
          ),
          onPressed: () async => onClose(),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}
