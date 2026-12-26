package com.haimingsun.meiqiu.webrtc

import android.graphics.Color
import android.view.View
import android.widget.FrameLayout
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.ConcurrentHashMap

/// 平台视图工厂：把原生视频画面挂到 Flutter 的 AndroidView 上。
internal class WebRtcLiveViewFactory(
    private val context: android.content.Context,
    private val players: ConcurrentHashMap<Int, NativeWebRtcPlayer>,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(
        context: android.content.Context?,
        viewId: Int,
        args: Any?,
    ): PlatformView {
        val playerId = (args as? Map<*, *>)?.get("playerId") as? Int
        val player = playerId?.let { players[it] }
        return WebRtcLivePlatformView(context ?: this.context, player)
    }
}

internal class WebRtcLivePlatformView(
    context: android.content.Context,
    private val player: NativeWebRtcPlayer?,
) : PlatformView {
    private val container = FrameLayout(context).apply {
        setBackgroundColor(Color.BLACK)
    }

    init {
        player?.container = container
    }

    override fun getView(): View = container

    override fun dispose() {
        if (player?.container === container) {
            player.container = null
        }
        container.removeAllViews()
    }
}
