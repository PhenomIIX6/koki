package ru.phenom.koki

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject

/**
 * Foreground-сервис, который звонит и вибрирует до подтверждения приёма.
 * Каждую минуту он заново показывает full-screen уведомление, а при
 * разрешении «поверх других приложений» — ещё и принудительно открывает
 * экран будильника.
 */
class AlarmService : Service() {
    companion object {
        const val EXTRA_PAYLOAD = "payload"
        private const val CHANNEL_ID = "koki_alarm_v1"
        private const val BASE_NOTIFICATION_ID = 7100
        private const val ACTION_STOP = "ru.phenom.koki.STOP_ALARM"

        fun start(context: Context, payload: String) {
            val intent = Intent(context, AlarmService::class.java)
                .putExtra(EXTRA_PAYLOAD, payload)
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AlarmService::class.java))
            try {
                NotificationManagerCompat.from(context).cancelAll()
            } catch (_: Exception) {
            }
        }

        fun nudge(context: Context) {
            try {
                val vibrator = if (Build.VERSION.SDK_INT >= 31) {
                    val manager = context.getSystemService(
                        Context.VIBRATOR_MANAGER_SERVICE,
                    ) as VibratorManager
                    manager.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                }
                if (Build.VERSION.SDK_INT >= 26) {
                    vibrator.vibrate(
                        VibrationEffect.createWaveform(
                            longArrayOf(0, 350, 180, 350),
                            -1,
                        ),
                    )
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(longArrayOf(0, 350, 180, 350), -1)
                }
            } catch (_: Exception) {
            }
        }
    }

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var handler: Handler? = null
    private var payload: String? = null
    private var startedAt = 0L
    private var repeatMinutes = 1
    private var maxVolume = true
    private var notificationSeq = 0
    private var lastNotificationId = BASE_NOTIFICATION_ID
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
        vibrator = if (Build.VERSION.SDK_INT >= 31) {
            val manager = getSystemService(VIBRATOR_MANAGER_SERVICE) as VibratorManager
            manager.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(VIBRATOR_SERVICE) as Vibrator
        }
        val power = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "koki:alarm",
        ).apply {
            try {
                acquire(6 * 60 * 60 * 1000L)
            } catch (_: Exception) {
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        val raw = intent.getStringExtra(EXTRA_PAYLOAD)
        if (raw.isNullOrEmpty()) {
            stopSelf()
            return START_NOT_STICKY
        }
        val json = try {
            JSONObject(raw)
        } catch (_: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (payload == null || payload != raw) {
            startedAt = System.currentTimeMillis()
            notificationSeq = 0
        }
        payload = raw
        repeatMinutes = json.optInt("repeatMinutes", 1).coerceIn(1, 60)
        maxVolume = json.optBoolean("maxVolume", true)

        showNotification(json)
        startRinging()
        scheduleReposts()

        return START_REDELIVER_INTENT
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return

        val channel = NotificationChannel(
            CHANNEL_ID,
            "Будильник лекарств",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Повторяющийся сигнал, пока приём не подтверждён"
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            setSound(null, null)
            enableVibration(false)
            setShowBadge(true)
            try {
                setBypassDnd(true)
            } catch (_: Exception) {
            }
        }
        manager.createNotificationChannel(channel)
    }

    private fun showNotification(json: JSONObject) {
        val isTest = json.optBoolean("test", false)
        val medName = json.optString("medName", "Лекарство")
        val dosage = json.optString("dosage", "")
        val elapsedMinutes =
            ((System.currentTimeMillis() - startedAt) / 60_000L).toInt()

        val title = when {
            isTest -> "Проверка будильника"
            elapsedMinutes <= 0 -> "Пора принять: $medName"
            else -> "Ты уже приняла $medName?"
        }
        val body = when {
            isTest -> "Тестовый сигнал. Убедись, что экран и звук работают."
            elapsedMinutes <= 0 -> buildString {
                append(dosage.ifBlank { "Подтверди приём" })
                append(". Нажми «Да, всё выпила». Отложить нельзя.")
            }

            else -> "Прошло $elapsedMinutes мин. Приложение ждёт ответа. " +
                "Отложить нельзя."
        }

        val launchIntent = Intent(this, MainActivity::class.java)
            .putExtra(EXTRA_PAYLOAD, payload)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        val fullScreen = PendingIntent.getActivity(
            this,
            9001,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_med)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(false)
            .setForegroundServiceBehavior(
                NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE,
            )
            .setFullScreenIntent(fullScreen, true)
            .setContentIntent(fullScreen)
            .addAction(0, "Открыть и подтвердить", fullScreen)
            .build()

        notificationSeq++
        val newId = BASE_NOTIFICATION_ID + (notificationSeq % 500)
        val oldId = lastNotificationId
        lastNotificationId = newId

        if (Build.VERSION.SDK_INT >= 34) {
            ServiceCompat.startForeground(
                this,
                newId,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(newId, notification)
        }

        if (oldId != newId) {
            try {
                NotificationManagerCompat.from(this).cancel(oldId)
            } catch (_: Exception) {
            }
        }

        // Если разрешено рисовать поверх других окон, активно возвращаем
        // экран будильника. Иначе остаётся full-screen уведомление.
        if (Settings.canDrawOverlays(this)) {
            try {
                startActivity(launchIntent)
            } catch (_: Exception) {
            }
        }
    }

    private fun startRinging() {
        if (player != null) return
        try {
            val audio = getSystemService(AUDIO_SERVICE) as AudioManager
            if (maxVolume) {
                audio.setStreamVolume(
                    AudioManager.STREAM_ALARM,
                    audio.getStreamMaxVolume(AudioManager.STREAM_ALARM),
                    0,
                )
            }
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                setDataSource(this@AlarmService, uri)
                isLooping = true
                prepare()
                start()
            }
        } catch (_: Exception) {
            player = null
        }

        try {
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator?.vibrate(
                    VibrationEffect.createWaveform(
                        longArrayOf(0, 700, 300, 700, 700),
                        0,
                    ),
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(longArrayOf(0, 700, 300, 700, 700), 0)
            }
        } catch (_: Exception) {
        }
    }

    private fun scheduleReposts() {
        handler?.removeCallbacksAndMessages(null)
        val looper = Handler(Looper.getMainLooper())
        handler = looper
        val runnable = object : Runnable {
            override fun run() {
                val current = payload
                if (current == null) {
                    stopSelf()
                    return
                }
                val json = try {
                    JSONObject(current)
                } catch (_: Exception) {
                    stopSelf()
                    return
                }
                showNotification(json)
                looper.postDelayed(this, repeatMinutes * 60_000L)
            }
        }
        looper.postDelayed(runnable, repeatMinutes * 60_000L)
    }

    override fun onDestroy() {
        handler?.removeCallbacksAndMessages(null)
        handler = null
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        try {
            wakeLock?.release()
        } catch (_: Exception) {
        }
        wakeLock = null
        try {
            ServiceCompat.stopForeground(
                this,
                ServiceCompat.STOP_FOREGROUND_REMOVE,
            )
        } catch (_: Exception) {
        }
        try {
            NotificationManagerCompat.from(this).cancel(lastNotificationId)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
