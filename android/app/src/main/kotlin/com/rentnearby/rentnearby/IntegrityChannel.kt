package com.rentnearby.rentnearby

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityServiceException
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// Classic Play Integrity request; the Dart side computes the request hash from the frames. Never logs the token.
class IntegrityChannel private constructor(context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val app = context.applicationContext
    private val channel = MethodChannel(messenger, CHANNEL)

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != REQUEST) {
            result.notImplemented()
            return
        }
        val hash = call.argument<String>("hash")
        if (hash == null || hash.length !in MIN_HASH..MAX_HASH) {
            result.error(BAD_ARGS, null, null)
            return
        }
        val project = call.argument<Number>("project")?.toLong() ?: 0L
        try {
            val request = IntegrityTokenRequest.builder().setNonce(hash).apply {
                if (project > 0L) setCloudProjectNumber(project)
            }.build()
            IntegrityManagerFactory.create(app).requestIntegrityToken(request)
                .addOnSuccessListener { result.success(it.token()) }
                .addOnFailureListener { result.error(UNAVAILABLE, (it as? IntegrityServiceException)?.errorCode?.toString(), null) }
        } catch (e: Exception) {
            result.error(UNAVAILABLE, null, null)
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)

    companion object {
        private const val CHANNEL = "bakhli/integrity"
        private const val REQUEST = "requestToken"
        private const val BAD_ARGS = "bad_args"
        private const val UNAVAILABLE = "unavailable"
        private const val MIN_HASH = 16
        private const val MAX_HASH = 500

        fun register(context: Context, messenger: BinaryMessenger) = IntegrityChannel(context, messenger)
    }
}
