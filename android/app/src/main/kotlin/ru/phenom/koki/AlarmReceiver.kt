package ru.phenom.koki

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val payload = intent.getStringExtra(AlarmService.EXTRA_PAYLOAD) ?: return
        AlarmService.start(context, payload)
    }
}
