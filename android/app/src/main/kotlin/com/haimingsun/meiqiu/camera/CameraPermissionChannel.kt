package com.haimingsun.meiqiu.camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 相机权限桥：`furball_home/camera_permission`。
 *
 * - `check` → 是否已授权（布尔，老协议，保留给回退路径）；
 * - `status` → `granted` / `notDetermined` / `denied` / `deniedForever`；
 * - `request` → 能弹系统授权框就弹（Android 底部那张「仅此次允许 / 使用应用时
 *   允许 / 不允许」），返回 `{state, dialogShown}`。
 *
 * 扫码页在进入前先问一次，未授权时直接渲染无权限版面、不挂相机，
 * 避免 `MobileScanner` 反复启动失败导致的整页闪烁（2026-11-20）。
 *
 * 2026-12-03 补上 Android 的运行时申请：此前只有 `check`，Android 首次进入扫码页
 * 永远不会弹系统授权框，用户只看到 App 自己的无权限版面（用户口径（逐字）：
 * 「这个需要相机权限才能扫描的应该是系统的底部相机权限弹窗，询问用户是否允许，
 * 是一直允许还是本次允许，这是一个系统级的弹窗」）。`request` 用
 * `ActivityCompat.requestPermissions` 拉起系统框；`denied` / `deniedForever`
 * 用 `shouldShowRequestPermissionRationale` + 本地「申请过」标记区分——系统的
 * 「禁止后不再询问」不会暴露成一个可直接查询的状态。
 */
internal class CameraPermissionChannel(
    private val activity: Activity,
    private val context: Context,
) {

    private var pendingResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> result.success(granted())
                "status" -> result.success(status())
                "request" -> requestPermission(result)
                else -> result.notImplemented()
            }
        }
    }

    /** MainActivity 的 `onRequestPermissionsResult` 转进来；返回 true 表示本通道消费了。 */
    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val result = pendingResult ?: return true
        pendingResult = null
        result.success(resultMap(dialogShown = true))
        return true
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (granted()) {
            result.success(resultMap(dialogShown = false))
            return
        }
        // 上一次系统框还没结束（用户连续点）：按「正在弹」回，别让调用方误判成
        // 「系统不再弹」而立刻跳系统设置。
        if (pendingResult != null) {
            result.success(resultMap(dialogShown = true))
            return
        }
        if (!canRequest()) {
            // 系统不会再弹（「禁止后不再询问」/ Android 11+ 连续拒绝两次）：
            // 调用方据此跳系统设置。
            result.success(resultMap(dialogShown = false))
            return
        }
        markRequested()
        pendingResult = result
        try {
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.CAMERA),
                REQUEST_CODE,
            )
        } catch (_: Exception) {
            pendingResult = null
            result.success(resultMap(dialogShown = false))
        }
    }

    private fun status(): String {
        if (granted()) return STATE_GRANTED
        if (shouldShowRationale()) return STATE_DENIED
        return if (wasRequested()) STATE_DENIED_FOREVER else STATE_NOT_DETERMINED
    }

    /** 系统是否还可能弹框：从未申请过，或拒绝过一次（rationale 为 true）。 */
    private fun canRequest(): Boolean = !wasRequested() || shouldShowRationale()

    private fun shouldShowRationale(): Boolean =
        ActivityCompat.shouldShowRequestPermissionRationale(
            activity,
            Manifest.permission.CAMERA,
        )

    private fun resultMap(dialogShown: Boolean): Map<String, Any?> = mapOf(
        "state" to status(),
        "dialogShown" to dialogShown,
    )

    private fun granted(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED

    private fun wasRequested(): Boolean = prefs().getBoolean(KEY_REQUESTED, false)

    private fun markRequested() {
        prefs().edit().putBoolean(KEY_REQUESTED, true).apply()
    }

    private fun prefs() = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private companion object {
        const val METHOD_CHANNEL = "furball_home/camera_permission"
        const val PREFS_NAME = "furball_home_camera_permission"
        const val KEY_REQUESTED = "requested"

        const val STATE_GRANTED = "granted"
        const val STATE_DENIED = "denied"
        const val STATE_DENIED_FOREVER = "deniedForever"
        const val STATE_NOT_DETERMINED = "notDetermined"

        /** 相机权限请求码（与其它通道的 requestCode 错开）。 */
        const val REQUEST_CODE = 0x43414D45
    }
}
