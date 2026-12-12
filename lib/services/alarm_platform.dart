import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/dose.dart';

class AlarmRequest {
  const AlarmRequest({
    required this.id,
    required this.triggerAt,
    required this.payload,
  });

  final int id;
  final DateTime triggerAt;
  final String payload;

  Map<String, dynamic> toJson() => {
        'id': id,
        'triggerAt': triggerAt.millisecondsSinceEpoch,
        'payload': payload,
      };
}

class AndroidPermissionStatus {
  const AndroidPermissionStatus({
    this.notifications = false,
    this.exactAlarms = false,
    this.fullScreenIntent = false,
    this.overlay = false,
    this.batteryUnrestricted = false,
  });

  final bool notifications;
  final bool exactAlarms;
  final bool fullScreenIntent;
  final bool overlay;
  final bool batteryUnrestricted;

  bool get coreOk =>
      notifications && exactAlarms && fullScreenIntent;

  factory AndroidPermissionStatus.fromMap(Map<String, dynamic> map) =>
      AndroidPermissionStatus(
        notifications: map['notifications'] as bool? ?? false,
        exactAlarms: map['exactAlarms'] as bool? ?? false,
        fullScreenIntent: map['fullScreenIntent'] as bool? ?? false,
        overlay: map['overlay'] as bool? ?? false,
        batteryUnrestricted: map['batteryUnrestricted'] as bool? ?? false,
      );
}

enum AndroidSettingsPage {
  notifications,
  exactAlarms,
  fullScreenIntent,
  overlay,
  battery,
  app,
}

/// Единая точка работы с системными будильниками.
///
/// Android: полностью нативный AlarmManager + foreground service
/// (см. android/app/src/main/kotlin/...), поэтому будильник живёт,
/// даже когда Flutter-движок убит.
///
/// iOS: локальные уведомления + звук внутри приложения. iOS не разрешает
/// приложению самовольно открывать полноэкранный экран и обходить
/// беззвучный режим без специального entitlement от Apple.
class AlarmPlatform {
  static const MethodChannel _channel = MethodChannel('koki/alarm');

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final AudioPlayer _siren = AudioPlayer();

  void Function(String payload)? _onAlarm;
  bool _iosReady = false;
  bool _sirenPlaying = false;
  bool _iosLaunchConsumed = false;

  bool get isAndroid => !kIsWeb && Platform.isAndroid;
  bool get isIos => !kIsWeb && Platform.isIOS;

  Future<void> init({required void Function(String payload) onAlarm}) async {
    _onAlarm = onAlarm;
    if (isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onAlarm') {
          final payload = call.arguments;
          if (payload is String && payload.isNotEmpty) {
            _onAlarm?.call(payload);
          }
        }
        return null;
      });
    }
    if (isIos) await _initIos();
  }

  Future<void> _initIos() async {
    try {
      tzdata.initializeTimeZones();
      final dynamic info = await FlutterTimezone.getLocalTimezone();
      final name = info is String ? info : info.identifier as String?;
      if (name != null && name.isNotEmpty) {
        tz.setLocalLocation(tz.getLocation(name));
      }
    } catch (e) {
      debugPrint('Timezone init failed: $e');
    }

    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    try {
      await _notifications.initialize(
        const InitializationSettings(iOS: darwin),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) _onAlarm?.call(payload);
        },
      );
      _iosReady = true;
    } catch (e) {
      debugPrint('Local notifications init failed: $e');
    }
  }

  Future<String?> consumeLaunchPayload() async {
    if (isAndroid) {
      try {
        return await _channel.invokeMethod<String>('consumeLaunchPayload');
      } catch (e) {
        debugPrint('consumeLaunchPayload failed: $e');
        return null;
      }
    }
    if (isIos && _iosReady && !_iosLaunchConsumed) {
      _iosLaunchConsumed = true;
      try {
        final details =
            await _notifications.getNotificationAppLaunchDetails();
        if (details?.didNotificationLaunchApp ?? false) {
          return details?.notificationResponse?.payload;
        }
      } catch (e) {
        debugPrint('getNotificationAppLaunchDetails failed: $e');
      }
    }
    return null;
  }

  // ---------------------------------------------------------------- Android

  Future<AndroidPermissionStatus> androidPermissionStatus() async {
    if (!isAndroid) return const AndroidPermissionStatus();
    try {
      final map = await _channel
          .invokeMapMethod<String, dynamic>('permissionStatus');
      return AndroidPermissionStatus.fromMap(map ?? const {});
    } catch (e) {
      debugPrint('permissionStatus failed: $e');
      return const AndroidPermissionStatus();
    }
  }

  Future<void> requestAndroidNotifications() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestNotifications');
    } catch (e) {
      debugPrint('requestNotifications failed: $e');
    }
  }

  Future<void> openAndroidSettings(AndroidSettingsPage page) async {
    if (!isAndroid) return;
    final kind = switch (page) {
      AndroidSettingsPage.notifications => 'notifications',
      AndroidSettingsPage.exactAlarms => 'exactAlarms',
      AndroidSettingsPage.fullScreenIntent => 'fullScreenIntent',
      AndroidSettingsPage.overlay => 'overlay',
      AndroidSettingsPage.battery => 'battery',
      AndroidSettingsPage.app => 'app',
    };
    try {
      await _channel.invokeMethod('openSettings', {'kind': kind});
    } catch (e) {
      debugPrint('openSettings failed: $e');
    }
  }

  Future<void> scheduleAndroid(List<AlarmRequest> requests) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('scheduleAlarms', {
        'alarms': requests.map((r) => r.toJson()).toList(),
      });
    } catch (e) {
      debugPrint('scheduleAlarms failed: $e');
    }
  }

  Future<void> startAlarm(String payload) async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('startAlarmNow', {'payload': payload});
      } catch (e) {
        debugPrint('startAlarmNow failed: $e');
      }
    } else if (isIos) {
      await startInAppSiren();
    }
  }

  Future<void> stopAlarm() async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('stopAlarm');
      } catch (e) {
        debugPrint('stopAlarm failed: $e');
      }
    }
    await stopInAppSiren();
  }

  Future<void> triggerTestAlarm() async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('testAlarm');
        return;
      } catch (e) {
        debugPrint('testAlarm failed: $e');
      }
    }
    if (isIos) await startInAppSiren();
  }

  Future<void> vibrateNudge() async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('vibrate');
        return;
      } catch (_) {}
    }
    HapticFeedback.heavyImpact();
  }

  // -------------------------------------------------------------------- iOS

  Future<bool> requestIosPermissions() async {
    if (!isIos) return false;
    try {
      final plugin = _notifications.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await plugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    } catch (e) {
      debugPrint('requestPermissions failed: $e');
      return false;
    }
  }

  Future<void> scheduleIos(
    List<ScheduledDose> doses, {
    required bool maxVolume,
  }) async {
    if (!isIos || !_iosReady) return;
    try {
      await _notifications.cancelAll();
    } catch (e) {
      debugPrint('cancelAll failed: $e');
    }

    final now = DateTime.now();
    final upcoming = doses.take(4).toList();

    var id = 2000;
    for (final dose in upcoming) {
      // iOS держит максимум 64 запланированных уведомления.
      // 4 приёма × 12 напоминаний = 48, с запасом.
      for (var i = 0; i < 12; i++) {
        var at = dose.scheduledAt.add(Duration(minutes: i));
        if (at.isBefore(now)) {
          at = now.add(Duration(seconds: 2 + i * 60));
        }
        final payload = jsonEncode({
          'medId': dose.med.id,
          'medName': dose.med.name,
          'dosage': dose.med.dosage,
          'scheduledAt': dose.scheduledAt.toIso8601String(),
          'repeatMinutes': 1,
          'maxVolume': maxVolume,
        });
        final title = i == 0
            ? 'Пора принять: ${dose.med.name}'
            : 'Ты уже приняла ${dose.med.name}?';
        final body = i == 0
            ? '${dose.med.dosage}. Нажми и подтверди приём.'
            : 'Прошло $i мин. Приложение ждёт ответа. Отложить нельзя.';
        try {
          await _notifications.zonedSchedule(
            id++,
            title,
            body,
            tz.TZDateTime.from(at, tz.local),
            const NotificationDetails(
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
                sound: 'default',
                interruptionLevel: InterruptionLevel.timeSensitive,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: payload,
          );
        } catch (e) {
          debugPrint('zonedSchedule failed: $e');
        }
      }
    }
  }

  Future<void> startInAppSiren() async {
    if (!isIos || _sirenPlaying) return;
    _sirenPlaying = true;
    try {
      await _siren.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
      await _siren.setReleaseMode(ReleaseMode.loop);
      await _siren.play(AssetSource('sounds/alarm.wav'), volume: 1.0);
    } catch (e) {
      debugPrint('siren failed: $e');
      _sirenPlaying = false;
    }
  }

  Future<void> stopInAppSiren() async {
    if (!_sirenPlaying) return;
    _sirenPlaying = false;
    try {
      await _siren.stop();
    } catch (e) {
      debugPrint('stop siren failed: $e');
    }
  }

  Future<void> dispose() async {
    await stopInAppSiren();
    if (isAndroid) _channel.setMethodCallHandler(null);
  }
}
