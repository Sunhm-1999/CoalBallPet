package com.haimingsun.meiqiu.device

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 蓝牙权限桥：`furball_home/ble_permission`。
 *
 * - `check` → 当前两项授权状态 `{bluetooth, location, locationRequired}`；
 * - `request` → 缺哪项就申请哪项（Android 12+ 的附近设备 = BLUETOOTH_SCAN/CONNECT；
 *   位置 = ACCESS_FINE_LOCATION，**仅 Android 11 及以下**——12+ 的 BLE 扫描不再
 *   依赖定位），系统弹窗结束后回同样的状态表。
 *
 * 为什么需要它（用户口径 2026-11-20）：「为啥现在进入发现附近设备页面没有获取权限呢」
 * —— flutter_blue_plus 起扫描失败时只回一句 permission denied，既不会主动申请运行时
 * 权限、也分不出缺哪一项，所以由这里统一申请 + 查询。
 */
internal class BlePermissionChannel(
    private val activity: Activity,
    private val context: Context,
) {

    private var pendingResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> result.success(statusMap())
                "request" -> requestPermissions(result)
                else -> result.notImplemented()
            }
        }
    }

    /** MainActivity 的 `onRequestPermissionsResult` 转进来；返回 true 表示本通道消费了。 */
    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        pendingResult?.success(statusMap())
        pendingResult = null
        return true
    }

    private fun statusMap(): Map<String, Boolean> = mapOf(
        "bluetooth" to bluetoothGranted(),
        "location" to locationGranted(),
        // BLE 扫描是否真的需要定位：只有 Android 11 及以下需要（12+ 的
        // BLUETOOTH_SCAN 已覆盖扫描，定位权限与扫描无关，不再连带申请）。
        "locationRequired" to locationRequired(),
    )

    private fun requestPermissions(result: MethodChannel.Result) {
        // Android 11 及以下：蓝牙是安装时权限，只需要定位权限。
        // Android 12+：只要「附近设备」两项，不再申请定位。
        val missing = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (!granted(Manifest.permission.BLUETOOTH_SCAN)) {
                    add(Manifest.permission.BLUETOOTH_SCAN)
                }
                if (!granted(Manifest.permission.BLUETOOTH_CONNECT)) {
                    add(Manifest.permission.BLUETOOTH_CONNECT)
                }
            }
            if (locationRequired() && !granted(Manifest.permission.ACCESS_FINE_LOCATION)) {
                add(Manifest.permission.ACCESS_FINE_LOCATION)
            }
        }
        if (missing.isEmpty() || pendingResult != null) {
            result.success(statusMap())
            return
        }
        pendingResult = result
        try {
            activity.requestPermissions(missing.toTypedArray(), REQUEST_CODE)
        } catch (_: Exception) {
            pendingResult = null
            result.success(statusMap())
        }
    }

    private fun bluetoothGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return granted(Manifest.permission.BLUETOOTH_SCAN) &&
            granted(Manifest.permission.BLUETOOTH_CONNECT)
    }

    private fun locationGranted(): Boolean =
        granted(Manifest.permission.ACCESS_FINE_LOCATION)

    private fun locationRequired(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S

    private fun granted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) ==
            PackageManager.PERMISSION_GRANTED

    private companion object {
        const val METHOD_CHANNEL = "furball_home/ble_permission"

        /** 附近设备页的权限请求码（与其它通道的 requestCode 错开）。 */
        const val REQUEST_CODE = 0x4E4F4254
    }
}
