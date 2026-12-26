package com.haimingsun.meiqiu

import android.content.pm.ApplicationInfo
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal object AppChannelChannel {
    private const val channelName = "furball_home/app_channel"

    private val channelByInstaller = mapOf(
        "com.huawei.appmarket" to "APP_CHANNEL_HUAWEI",
        "com.xiaomi.market" to "APP_CHANNEL_XIAOMI",
        "com.bbk.appstore" to "APP_CHANNEL_VIVO",
        "com.vivo.appstore" to "APP_CHANNEL_VIVO",
        "com.oppo.market" to "APP_CHANNEL_OPPO",
        "com.heytap.market" to "APP_CHANNEL_OPPO",
        "com.android.vending" to "APP_CHANNEL_GOOGLE_PLAY",
    )

    fun register(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            if (call.method != "detect") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            result.success(detectChannel(context))
        }
    }

    fun detectChannel(context: Context): String? {
        val isDebuggable =
            (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        return resolveChannel(
            installerPackageName = readInstallerPackageName(context, context.packageName),
            isDebuggable = isDebuggable,
        )
    }

    fun resolveChannel(
        installerPackageName: String?,
        isDebuggable: Boolean,
    ): String? {
        return channelForInstaller(installerPackageName)
            // TEMPORARY: local and internal-beta builds have no store installer.
            // Fall back to the Huawei channel for local testing.
            ?: if (isDebuggable) "APP_CHANNEL_HUAWEI" else null
    }

    fun channelForInstaller(installerPackageName: String?): String? {
        return installerPackageName?.let(channelByInstaller::get)
    }

    @Suppress("DEPRECATION")
    private fun readInstallerPackageName(
        context: Context,
        packageName: String,
    ): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                context.packageManager
                    .getInstallSourceInfo(packageName)
                    .installingPackageName
            } else {
                context.packageManager.getInstallerPackageName(packageName)
            }
        } catch (_: PackageManager.NameNotFoundException) {
            null
        } catch (_: RuntimeException) {
            null
        }
    }
}
