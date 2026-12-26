package com.haimingsun.meiqiu.amap

import android.content.Context
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class NativeAmapViewFactory(
    private val messenger: BinaryMessenger,
    private val lifecycleOwner: LifecycleOwner,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(
        context: Context,
        viewId: Int,
        args: Any?,
    ): PlatformView {
        return NativeAmapPlatformView(
            context = context,
            viewId = viewId,
            args = args as? Map<*, *>,
            messenger = messenger,
            lifecycleOwner = lifecycleOwner,
        )
    }
}
