package ru.phenom.koki

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "koki/alarm"
    private var channel: MethodChannel? = null
    private var pendingAlarmPayload: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarms" -> {
                    val raw = call.argument<List<*>>("alarms") ?: emptyList<Any>()
                    val alarms = raw.mapNotNull { item ->
                        (item as? Map<*, *>)?.entries?.associate {
                            it.key.toString() to it.value
                        }
                    }
                    AlarmScheduler.scheduleAll(applicationContext, alarms)
                    result.success(true)
                }

                "cancelAll" -> {
                    AlarmScheduler.cancelAll(applicationContext)
                    result.success(true)
                }

                "stopAlarm" -> {
                    pendingAlarmPayload = null
                    intent?.removeExtra(AlarmService.EXTRA_PAYLOAD)
                    AlarmService.stop(applicationContext)
                    runOnUiThread {
                        if (Build.VERSION.SDK_INT >= 27) {
                            setShowWhenLocked(false)
                            setTurnScreenOn(false)
                        }
                        window.clearFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                        )
                    }
                    result.success(true)
                }

                "startAlarmNow" -> {
                    val payload = call.argument<String>("payload")
                    if (!payload.isNullOrEmpty()) {
                        AlarmService.start(applicationContext, payload)
                    }
                    result.success(true)
                }

                "testAlarm" -> {
                    AlarmScheduler.triggerTest(applicationContext)
                    result.success(true)
                }

                "consumeLaunchPayload" -> {
                    val payload = pendingAlarmPayload
                        ?: intent?.getStringExtra(AlarmService.EXTRA_PAYLOAD)
                    pendingAlarmPayload = null
                    intent?.removeExtra(AlarmService.EXTRA_PAYLOAD)
                    result.success(payload)
                }

                "permissionStatus" -> result.success(permissionStatus())

                "requestNotifications" -> {
                    requestNotificationPermission()
                    result.success(true)
                }

                "openSettings" -> {
                    openSystemSettings(call.argument<String>("kind") ?: "")
                    result.success(true)
                }

                "vibrate" -> {
                    AlarmService.nudge(applicationContext)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
        handleAlarmIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAlarmIntent(intent)
    }

    private fun handleAlarmIntent(intent: Intent?) {
        val payload = intent?.getStringExtra(AlarmService.EXTRA_PAYLOAD)
        if (payload.isNullOrEmpty()) return

        pendingAlarmPayload = payload
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        channel?.invokeMethod("onAlarm", payload)
    }

    private fun notificationEnabled(): Boolean {
        if (Build.VERSION.SDK_INT >= 33) {
            return ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        }
        return NotificationManagerCompat.from(this).areNotificationsEnabled()
    }

    private fun permissionStatus(): Map<String, Boolean> {
        val alarmManager = getSystemService(AlarmManager::class.java)
        val exact = if (Build.VERSION.SDK_INT >= 31) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
        val fullScreen = if (Build.VERSION.SDK_INT >= 34) {
            getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
        } else {
            true
        }
        val power = getSystemService(PowerManager::class.java)
        return mapOf(
            "notifications" to notificationEnabled(),
            "exactAlarms" to exact,
            "fullScreenIntent" to fullScreen,
            "overlay" to Settings.canDrawOverlays(this),
            "batteryUnrestricted" to power.isIgnoringBatteryOptimizations(packageName),
        )
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= 33) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                1001,
            )
        } else {
            openSystemSettings("notifications")
        }
    }

    private fun appDetailsIntent(): Intent =
        Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName"),
        )

    private fun openSystemSettings(kind: String) {
        val intent = when (kind) {
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)

            "exactAlarms" -> if (Build.VERSION.SDK_INT >= 31) {
                Intent(
                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                    Uri.parse("package:$packageName"),
                )
            } else {
                appDetailsIntent()
            }

            "fullScreenIntent" -> if (Build.VERSION.SDK_INT >= 34) {
                Intent(
                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                    Uri.parse("package:$packageName"),
                )
            } else {
                appDetailsIntent()
            }

            "overlay" -> Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName"),
            )

            "battery" -> Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName"),
            )

            else -> appDetailsIntent()
        }

        try {
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(appDetailsIntent())
            } catch (_: Exception) {
            }
        }
    }
}
