package com.haimingsun.meiqiu.amap

import android.content.Context
import com.amap.api.maps.MapsInitializer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class NativeAmapPreloader(
    context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val applicationContext = context.applicationContext ?: context
    private val channel = MethodChannel(messenger, "native_amap_preloader")

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "warmUp" -> {
                warmUp()
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    fun warmUp() {
        // 高德合规要求：任何 SDK 接口调用前必须先设置隐私声明，再做初始化。
        MapsInitializer.updatePrivacyShow(applicationContext, true, true)
        MapsInitializer.updatePrivacyAgree(applicationContext, true)
        runCatching {
            MapsInitializer.initialize(applicationContext)
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
