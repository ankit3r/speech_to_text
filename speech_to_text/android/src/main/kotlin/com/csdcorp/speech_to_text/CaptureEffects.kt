package com.csdcorp.speech_to_text

/** Owned by one pump. Attach before publication and close with the recorder. */
internal class CaptureEffects<T : Any>(
    private val enable: (T) -> Boolean,
    private val release: (T) -> Unit,
) {
    private val active = mutableListOf<T>()

    fun attach(available: () -> Boolean, create: () -> T?): Boolean {
        val effect = try {
            if (!available()) return false
            create() ?: return false
        } catch (_: RuntimeException) {
            return false
        }
        try {
            if (enable(effect)) {
                active.add(effect)
                return true
            }
        } catch (_: RuntimeException) {
            // A vendor may advertise an effect but deny control of this session.
        }
        dispose(effect)
        return false
    }

    private fun dispose(effect: T) {
        try { release(effect) } catch (_: RuntimeException) {}
    }

    fun close() {
        active.forEach(::dispose)
        active.clear()
    }
}
