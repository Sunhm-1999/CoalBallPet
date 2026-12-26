package com.haimingsun.meiqiu.webrtc

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

/**
 * 把系统网络变化推给 Dart 层：直播/回看收到通知后主动重建播放器。
 *
 * 事件载荷：`{"reason": "available|lost|wifi|cellular|..."}`。
 */
internal class NetworkChangeChannel(private val context: Context) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    private val listener: (String) -> Unit = { reason ->
        sink?.success(mapOf("reason" to reason))
    }

    fun register(messenger: BinaryMessenger) {
        NetworkChangeMonitor.start(context)
        NetworkChangeMonitor.addListener(listener)
        EventChannel(messenger, CHANNEL_NAME).setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    companion object {
        const val CHANNEL_NAME = "com.haimingsun.meiqiu/network_change"
    }
}
