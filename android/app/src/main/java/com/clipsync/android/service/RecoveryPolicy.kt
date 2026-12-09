package com.clipsync.android.service

import com.clipsync.android.security.PeerPinMismatchException
import com.clipsync.android.store.PairedDevice
import com.clipsync.android.transport.ConnectionDiagnostics
import com.clipsync.android.transport.ConnectionProblem
import com.clipsync.android.transport.ConnectionStage
import java.util.concurrent.CancellationException

/** Recovery requires enabled intent and pinned trust, not a manually entered address. */
object RecoveryPolicy {
    fun delayMillis(attempt: Int) = longArrayOf(1000, 2000, 5000, 15000, 30000)[attempt.coerceIn(0, 4)]
    fun enabled(serviceEnabled: Boolean, paired: Boolean, address: String) = serviceEnabled && paired
    fun devicesToRestore(devices: List<PairedDevice>) = devices.filter { it.isActive && !it.paused }

    /**
     * Whether an active, paired PC session should reconnect by itself after [error].
     *
     * Network failures always retry, including the `SSLException`s Android reports for a reset or broken pipe
     * on an established TLS socket (a sleeping Mac or a server-side heartbeat close looks exactly like that).
     * Retrying never weakens trust: every attempt still requires the exact pinned certificate.
     * Only problems the user has to fix stop the loop: a different certificate at the PC's address,
     * the PC no longer accepting this phone, or an unsupported device.
     */
    fun retry(stage: ConnectionStage, error: Throwable): Boolean {
        // Only a top-level cancellation means "stop": discovery wraps its own timeout as the cause of an IOException.
        if (error is CancellationException) return false
        if (ConnectionDiagnostics.causes(error).any { it is PeerPinMismatchException }) return false
        if (error is ConnectionProblem) return stage == ConnectionStage.WIFI_ROUTE
        return true
    }
}
