package ru.phenom.koki

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Хранит план будильников и восстанавливает его после перезагрузки.
 * Время в плане абсолютное: Dart пересчитывает его при каждом открытии
 * приложения, а нативный слой просто дожимает то, что уже назначено.
 */
object AlarmScheduler {
    private const val PREFS = "koki_alarm_schedule"
    private const val KEY_ITEMS = "items"
    private const val ALARM_ACTION = "ru.phenom.koki.ALARM"

    fun scheduleAll(context: Context, alarms: List<Map<String, Any?>>) {
        val manager = context.getSystemService(AlarmManager::class.java)
        cancelPending(context, manager)

        val stored = JSONArray()
        val now = System.currentTimeMillis()

        for (alarm in alarms) {
            val id = (alarm["id"] as? Number)?.toInt() ?: continue
            val triggerAt = (alarm["triggerAt"] as? Number)?.toLong() ?: continue
            val payload = alarm["payload"] as? String ?: continue
            if (triggerAt < now - 60_000L) continue

            setAlarm(manager, context, id, triggerAt, payload)
            stored.put(
                JSONObject()
                    .put("id", id)
                    .put("at", triggerAt)
                    .put("payload", payload),
            )
        }

        prefs(context).edit().putString(KEY_ITEMS, stored.toString()).apply()
    }

    fun cancelAll(context: Context) {
        cancelPending(context, context.getSystemService(AlarmManager::class.java))
    }

    /** Вызывается после перезагрузки/обновления приложения. */
    fun rescheduleStored(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java)
        val raw = prefs(context).getString(KEY_ITEMS, null) ?: return
        val stored = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return
        }

        val now = System.currentTimeMillis()
        val updated = JSONArray()
        for (i in 0 until stored.length()) {
            val item = stored.optJSONObject(i) ?: continue
            val id = item.optInt("id")
            val payload = item.optString("payload")
            var at = item.optLong("at")
            if (payload.isEmpty()) continue

            if (at < now) {
                // Если телефон был выключен в момент приёма, но прошло
                // меньше 30 минут — будим сразу.
                at = if (at > now - 30 * 60_000L) now + 5_000L else continue
            }
            setAlarm(manager, context, id, at, payload)
            updated.put(
                JSONObject().put("id", id).put("at", at).put("payload", payload),
            )
        }
        prefs(context).edit().putString(KEY_ITEMS, updated.toString()).apply()
    }

    fun triggerTest(context: Context) {
        val payload = JSONObject()
            .put("test", true)
            .put("medId", "test")
            .put("medName", "Тестовый препарат")
            .put("dosage", "1 таблетка")
            .put("scheduledAt", "2026-01-01T00:00:00.000")
            .put("repeatMinutes", 1)
            .put("maxVolume", true)
            .toString()
        AlarmService.start(context, payload)
    }

    private fun cancelPending(context: Context, manager: AlarmManager) {
        val raw = prefs(context).getString(KEY_ITEMS, null) ?: return
        val stored = try {
            JSONArray(raw)
        } catch (_: Exception) {
            null
        }
        if (stored != null) {
            for (i in 0 until stored.length()) {
                val item = stored.optJSONObject(i) ?: continue
                val id = item.optInt("id")
                val pending = pendingIntent(
                    context,
                    id,
                    item.optString("payload"),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                manager.cancel(pending)
                pending.cancel()
            }
        }
        prefs(context).edit().remove(KEY_ITEMS).apply()
    }

    private fun setAlarm(
        manager: AlarmManager,
        context: Context,
        id: Int,
        triggerAt: Long,
        payload: String,
    ) {
        val pending = pendingIntent(
            context,
            id,
            payload,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        try {
            if (Build.VERSION.SDK_INT >= 31 && !manager.canScheduleExactAlarms()) {
                manager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pending,
                )
            } else {
                manager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pending,
                )
            }
        } catch (_: SecurityException) {
            manager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAt,
                pending,
            )
        }
    }

    private fun pendingIntent(
        context: Context,
        id: Int,
        payload: String,
        flags: Int,
    ): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java)
            .setAction("$ALARM_ACTION.$id")
            .putExtra(AlarmService.EXTRA_PAYLOAD, payload)
        return PendingIntent.getBroadcast(context, id, intent, flags)
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
