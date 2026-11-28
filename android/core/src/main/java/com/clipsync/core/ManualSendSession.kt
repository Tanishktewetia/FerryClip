package com.clipsync.core

enum class ManualSendResult { QUEUED, SENSITIVE, PAUSED, DISCONNECTED, EMPTY, TOO_LARGE }

/** Explicit user reads only. Main-thread owner; I/O runs separately. No clipboard listener,
 * disk queue, or image conversion. A burst keeps at most one scheduled and one in-flight clip.
 */
class ManualSendSession(private val receiver: ReceiveSession) {
    private val clock = LamportClock()
    private var inFlight: ClipVersion? = null
    var sent = 0
        private set
    fun offer(text: String, sensitive: Boolean): ManualSendResult {
        if (text.isEmpty()) return ManualSendResult.EMPTY
        if (text.length > FrameCodec.MAX || text.toByteArray(Charsets.UTF_8).size > FrameCodec.MAX) return ManualSendResult.TOO_LARGE
        val fingerprint = hash(text.toByteArray(Charsets.UTF_8))
        if (sensitive) return ManualSendResult.SENSITIVE
        if (receiver.engine.state == EngineState.PAUSED) return ManualSendResult.PAUSED
        if (receiver.engine.state != EngineState.CONNECTED) return ManualSendResult.DISCONNECTED
        // Send to PC is always an explicit tap, so resend even when this text came from a PC or was sent before:
        // the user may be pushing a Windows clip on to a Mac, or restoring an older clip from history.
        receiver.engine.hashGuard.forget()
        receiver.clearDeferred()
        receiver.engine.hashGuard.observeLocal(text)
        receiver.engine.local(ClipVersion(clock.local(), "phone", fingerprint, ClipMessage(MessageType.TEXT, text)))
        return ManualSendResult.QUEUED
    }
    fun take(): ClipVersion? {
        if (inFlight != null || receiver.engine.state != EngineState.CONNECTED) return null
        return receiver.engine.scheduler.next().also { inFlight = it }
    }
    fun completed(clip: ClipVersion) {
        if (inFlight !== clip) return
        sent++; inFlight = null
    }
    fun clear() {
        receiver.engine.scheduler.text = null; receiver.engine.scheduler.image = null
        inFlight = null
    }
    /** A genuinely new PC update supersedes a still-queued manual send. */
    fun remoteArrived(text: String): Boolean {
        val fingerprint = hash(text.toByteArray(Charsets.UTF_8))
        if (fingerprint == inFlight?.hash) return false
        receiver.engine.scheduler.text = null
        return true
    }
}
