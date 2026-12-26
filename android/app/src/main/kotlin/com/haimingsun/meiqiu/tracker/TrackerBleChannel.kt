package com.haimingsun.meiqiu.tracker

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * 几米宠物定位器蓝牙通道。
 *
 * - MethodChannel：连接/断开/下发指令/配对等一次性动作；
 * - EventChannel：连接状态、设备上报（信息/自检/版本/系统信息/告警/ASCII 应答）。
 */
internal class TrackerBleChannel(context: Context) {

    private val bridge = TrackerBleBridge(context.applicationContext)
    private var eventSink: EventChannel.EventSink? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, methodChannelName).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "isSupported" -> result.success(bridge.isSupported())
                    "isBluetoothOpen" -> result.success(bridge.isBluetoothOpen())
                    "init" -> {
                        bridge.ensureInitialized()
                        result.success(null)
                    }
                    "connect" -> {
                        val mac = call.argument<String>("mac")
                        if (mac.isNullOrBlank()) {
                            result.error("INVALID_ARGUMENT", "mac is required", null)
                        } else {
                            bridge.connect(
                                address = mac,
                                imei = call.argument<String>("imei"),
                                secret = call.argument<String>("secret"),
                            )
                            result.success(null)
                        }
                    }
                    "disconnect" -> {
                        bridge.disconnect()
                        result.success(null)
                    }
                    "sendCommand" -> {
                        val command = call.argument<String>("command")
                        if (command.isNullOrBlank()) {
                            result.error("INVALID_ARGUMENT", "command is required", null)
                        } else {
                            val timeoutMs = call.argument<Number>("timeoutMs")?.toLong()
                                ?: defaultCommandTimeoutMs
                            bridge.sendCommand(command, timeoutMs) { payload ->
                                result.success(payload)
                            }
                        }
                    }
                    "isPaired" -> result.success(bridge.isPaired())
                    "createBond" -> result.success(bridge.createBond())
                    "pair" -> {
                        val pin = call.argument<String>("pin").orEmpty()
                        result.success(bridge.pair(pin))
                    }
                    "connectedMac" -> result.success(bridge.connectedMac())
                    else -> result.notImplemented()
                }
            } catch (error: Throwable) {
                result.error("TRACKER_ERROR", error.message ?: "tracker bridge failed", null)
            }
        }

        EventChannel(messenger, eventChannelName).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    bridge.setEventSink { payload -> events?.success(payload) }
                    bridge.startListening()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    bridge.setEventSink(null)
                    bridge.stopListening()
                }
            },
        )
    }

    fun dispose() {
        eventSink = null
        bridge.setEventSink(null)
        bridge.stopListening()
        bridge.disconnect()
    }

    private companion object {
        const val methodChannelName = "com.haimingsun.meiqiu/tracker_ble"
        const val eventChannelName = "com.haimingsun.meiqiu/tracker_ble_events"
        const val defaultCommandTimeoutMs = 5_000L
    }
}
