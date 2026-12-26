package com.haimingsun.meiqiu

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 外部深链通道：把 App 外部的深链交给 Flutter，由 Dart 侧统一分发到邀请、分享、
 * 邀请与直播/点播分享页面。
 *
 * Flutter 启动后调用 `getInitialLink` 读取上面任意一处带来的链接；
 * App 运行中通过 [onNewIntent] 收到的新链接以 `onLink` 事件推送给 Flutter。
 */
internal class InviteLinkChannel(activity: Activity) {
    private val activity = activity
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        val methodChannel = MethodChannel(messenger, CHANNEL_NAME)
        methodChannel.setMethodCallHandler { call, result ->
            if (call.method != "getInitialLink") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            result.success(initialLink())
        }
        channel = methodChannel
    }

    fun onNewIntent(intent: Intent) {
        activity.setIntent(intent)
        linkFromIntent(intent)?.let { link ->
            channel?.invokeMethod("onLink", link)
        }
    }

    private fun initialLink(): String? = linkFromIntent(activity.intent)

    private fun linkFromIntent(intent: Intent?): String? {
        val data = intent?.dataString?.trim()
        return if (data.isNullOrEmpty()) null else data
    }

    companion object {
        private const val CHANNEL_NAME = "furball_home/invite_link"
    }
}
