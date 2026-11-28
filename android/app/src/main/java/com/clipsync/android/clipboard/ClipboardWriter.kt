package com.clipsync.android.clipboard

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.PersistableBundle
import android.os.Build

class ClipboardWriter(context: Context) {
    private val clipboard = context.getSystemService(ClipboardManager::class.java)
    fun write(text: String) {
        val clip = ClipData.newPlainText("FerryClip", text)
        clip.description.extras = ownExtras()
        clipboard.setPrimaryClip(clip)
        // History is recorded from the protocol event, not only when clipboard content changes.
        // No toast, snackbar, notification, or clipboard listener here.
    }

    companion object {
        /** Marks clips FerryClip itself put on the clipboard (from a PC, history or logs). */
        const val EXTRA_FROM_FERRYCLIP = "com.clipsync.android.extra.FROM_FERRYCLIP"
        private val sensitiveKey = if (Build.VERSION.SDK_INT >= 33) ClipDescription.EXTRA_IS_SENSITIVE else "android.content.extra.IS_SENSITIVE"

        /** The sensitive flag redacts the OS preview (it cannot promise to hide Android's system overlay).
         * The FerryClip marker lets Send to PC still send these clips, unlike password-manager copies. */
        fun ownExtras() = PersistableBundle().apply { putBoolean(sensitiveKey, true); putBoolean(EXTRA_FROM_FERRYCLIP, true) }
        fun isOwnClip(description: ClipDescription?) = description?.extras?.getBoolean(EXTRA_FROM_FERRYCLIP, false) == true
    }
}
