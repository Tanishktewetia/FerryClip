package com.clipsync.android.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import com.clipsync.android.clipboard.ClipboardReadStore
import com.clipsync.android.logging.FileLogger

/**
 * Doze-safe reconnect tick. Coroutine retry delays do not run while the phone is suspended, so a dropped PC
 * (for example a MacBook that slept) would otherwise only come back after the user unlocks the phone.
 */
class RecoveryAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (!ClipboardReadStore.isServiceEnabled(context)) return
        // Keep the CPU up long enough for the service to start the attempt; the attempt then holds its own lock.
        runCatching {
            context.getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FerryClip:recover-alarm").acquire(10_000)
        }
        try {
            context.startService(Intent(context, ClipboardWatchService::class.java)
                .setAction(ClipboardWatchService.ACTION_RECOVER)
                .putExtra(ClipboardWatchService.EXTRA_REASON, "Idle reconnect alarm"))
        } catch (e: Exception) {
            FileLogger.warn("Idle reconnect alarm could not reach the service: " + e.javaClass.simpleName)
        }
    }
}
