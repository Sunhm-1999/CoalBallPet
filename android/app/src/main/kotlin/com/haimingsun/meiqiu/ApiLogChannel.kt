package com.haimingsun.meiqiu

import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal class ApiLogChannel {
    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            if (call.method != "log") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val requestId = call.argument<Int>("requestId")
            val message = call.argument<String>("message")
            if (requestId == null || message == null) {
                result.error("INVALID_ARGUMENT", "requestId and message are required", null)
                return@setMethodCallHandler
            }

            writeChunked("[$requestId] $message")
            result.success(null)
        }
    }

    private fun writeChunked(message: String) {
        message.lineSequence().forEach { line ->
            if (line.isEmpty()) {
                Log.d(logTag, "")
                return@forEach
            }
            line.chunked(maxLogChunkLength).forEach { chunk ->
                Log.d(logTag, chunk)
            }
        }
    }

    private companion object {
        const val channelName = "com.haimingsun.meiqiu/api_log"
        const val logTag = "FURBALL_API"
        const val maxLogChunkLength = 3_000
    }
}
