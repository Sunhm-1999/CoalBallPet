package com.haimingsun.meiqiu

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.wifi.ScanResult
import android.net.wifi.WifiManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class WifiNetworkChannel(private val activity: Activity) {
    private val wifiManager: WifiManager? =
        activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
    private val locationManager: LocationManager? =
        activity.applicationContext.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    private var pendingPermissionResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, channelName).setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "scanWifiNetworks") {
            result.notImplemented()
            return
        }
        scanWifiNetworks(result)
    }

    private fun scanWifiNetworks(result: MethodChannel.Result) {
        val manager = wifiManager
        if (manager == null) {
            result.success(status("unavailable"))
            return
        }
        @Suppress("DEPRECATION")
        if (!manager.isWifiEnabled) {
            result.success(status("wifiDisabled"))
            return
        }
        if (!isLocationEnabled()) {
            result.success(status("locationDisabled"))
            return
        }
        if (!hasFineLocationPermission()) {
            if (pendingPermissionResult != null) {
                result.success(status("permissionDenied"))
                return
            }
            pendingPermissionResult = result
            activity.requestPermissions(
                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION),
                permissionRequestCode,
            )
            return
        }

        var receiver: BroadcastReceiver? = null
        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                try {
                    activity.applicationContext.unregisterReceiver(receiver)
                } catch (_: IllegalArgumentException) {
                    // Already unregistered by the platform; return cached results below.
                }
                result.success(success(manager))
            }
        }

        val filter = IntentFilter(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.applicationContext.registerReceiver(
                receiver,
                filter,
                Context.RECEIVER_NOT_EXPORTED,
            )
        } else {
            @Suppress("DEPRECATION")
            activity.applicationContext.registerReceiver(receiver, filter)
        }

        @Suppress("DEPRECATION")
        val started = manager.startScan()
        if (!started) {
            try {
                activity.applicationContext.unregisterReceiver(receiver)
            } catch (_: IllegalArgumentException) {
                // The scan broadcast arrived before startScan returned.
            }
            result.success(success(manager))
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != permissionRequestCode) return false
        val result = pendingPermissionResult ?: return true
        pendingPermissionResult = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            scanWifiNetworks(result)
        } else {
            result.success(status("permissionDenied"))
        }
        return true
    }

    private fun success(manager: WifiManager): Map<String, Any> {
        val connectedSsid = sanitizeSsid(manager.connectionInfo?.ssid)
        @Suppress("DEPRECATION")
        val strongestBySsid = manager.scanResults
            .asSequence()
            .mapNotNull(::networkFromScan)
            .groupBy { it.ssid }
            .map { (_, networks) -> networks.maxBy { it.level } }
            .sortedWith(
                compareByDescending<WifiNetwork> { it.ssid == connectedSsid }
                    .thenByDescending { it.level }
                    .thenBy { it.ssid },
            )
            .map { it.toMap(connected = it.ssid == connectedSsid) }
            .toList()
        return mapOf("status" to "success", "networks" to strongestBySsid)
    }

    private fun networkFromScan(scan: ScanResult): WifiNetwork? {
        val ssid = sanitizeSsid(scan.SSID)
        if (ssid.isEmpty()) return null
        return WifiNetwork(
            ssid = ssid,
            level = scan.level,
            frequency = scan.frequency,
        )
    }

    private fun sanitizeSsid(value: String?): String {
        val raw = value?.trim().orEmpty()
        if (raw.isEmpty() || raw == "<unknown ssid>") return ""
        return raw.removeSurrounding("\"")
    }

    private fun hasFineLocationPermission(): Boolean =
        activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun isLocationEnabled(): Boolean {
        val manager = locationManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.isLocationEnabled
        } else {
            @Suppress("DEPRECATION")
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
    }

    private fun status(status: String): Map<String, Any> = mapOf(
        "status" to status,
        "networks" to emptyList<Map<String, Any>>(),
    )

    private data class WifiNetwork(
        val ssid: String,
        val level: Int,
        val frequency: Int,
    ) {
        /** 频段事实交给 App 展示（不再用它禁用 5GHz 网络）。 */
        private val supports2g: Boolean
            get() = frequency in 2400..2500

        fun toMap(connected: Boolean): Map<String, Any> = mapOf(
            "ssid" to ssid,
            "signalLabel" to signalLabel(connected),
            "connected" to connected,
            "supported2g" to supports2g,
        )

        /**
         * 信号描述只表达强弱与连接状态：2.4GHz / 5GHz 一视同仁
         * （2026-11-11 起 App 允许选择 5GHz 网络，频段提示由 App 侧补）。
         */
        private fun signalLabel(connected: Boolean): String {
            val strength = when {
                level >= -55 -> "信号良好"
                level >= -70 -> "信号较强"
                else -> "信号一般"
            }
            return if (connected) "已连接 · $strength" else strength
        }
    }

    private companion object {
        const val channelName = "furball_home/wifi_networks"
        const val permissionRequestCode = 9_671
    }
}
