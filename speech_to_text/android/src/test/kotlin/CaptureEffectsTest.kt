package com.csdcorp.speech_to_text

// Standalone JVM regression test. No recorder, SDK or microphone required.
fun main() {
    val released = mutableListOf<String>()
    val effects = CaptureEffects<String>(
        enable = {
            when (it) {
                "denied" -> throw SecurityException()
                "failed" -> false
                else -> true
            }
        },
        release = {
            released.add(it)
            if (it == "noise") throw IllegalStateException()
        }
    )
    check(!effects.attach({ false }) { "unsupported" })
    check(!effects.attach({ throw UnsupportedOperationException() }) { "unused" })
    check(!effects.attach({ true }) { null })
    check(!effects.attach({ true }) { throw SecurityException() })
    check(effects.attach({ true }) { "noise" })
    check(!effects.attach({ true }) { "denied" })
    check(!effects.attach({ true }) { "failed" })
    check(released == listOf("denied", "failed"))
    check(effects.attach({ true }) { "echo" })
    effects.close()
    effects.close()
    check(released == listOf("denied", "failed", "noise", "echo"))
    println("CaptureEffects lifecycle passed")
}
