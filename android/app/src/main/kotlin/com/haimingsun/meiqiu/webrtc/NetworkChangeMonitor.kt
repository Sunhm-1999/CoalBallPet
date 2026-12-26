package com.haimingsun.meiqiu.webrtc

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import android.util.Log
import java.util.concurrent.CopyOnWriteArrayList

/**
 * 监听系统网络变化（Wi‑Fi ↔ 蜂窝、断网/恢复），并清理"半开"信令连接。
 *
 * 背景（真机 11-05 10:23 设备日志）：切换网络后旧的 TCP 连接进入半开状态，
 * 自研 MQTT 的 `isConnected` 仍为 true，于是信令 publish 不报错但永远到不了对端；
 * 设备端会话就卡在 JOINED 等不到 offer，最后以 `reason=-9`（被新会话回收）或
 * `reason=-5`（15s 超时）结束，App 一直"实时画面连接失败"。
 *
 * 因此网络一变化就：
 * 1. 关闭共享 MQTT 连接池（下次起流重新建链）；
 * 2. 广播给 Dart 层，让直播/回看主动重建播放器（旧 PeerConnection 的 socket
 *    也绑在旧网络上，只靠 ICE restart 救不回来）。
 */
internal object NetworkChangeMonitor {
    private const val TAG = "WebRtcNetwork"
    private const val DEBOUNCE_MS = 800L

    private val handler = Handler(Looper.getMainLooper())
    private val listeners = CopyOnWriteArrayList<(reason: String) -> Unit>()

    @Volatile
    private var registered = false

    @Volatile
    private var lastReason: String? = null

    /**
     * 上一次真正生效的默认网络与传输类型。
     *
     * `onCapabilitiesChanged` 在同一个网络下会因为带宽估计、信号强度、计费状态等
     * 变化反复回调（MIUI 实测每 ~3 s 一次）。只有网络句柄或传输类型变了才算切网，
     * 否则会把「重建」打成每 6 秒一轮的风暴，界面一直停在加载中。
     */
    private var lastNetwork: Network? = null
    private var lastTransport: String? = null

    private var pending: Runnable? = null

    private fun transportOf(capabilities: NetworkCapabilities): String = when {
        capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
        capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
        capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
        else -> "other"
    }

    fun start(context: Context) {
        if (registered) return
        val manager = context.applicationContext
            .getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                if (lastNetwork == network) return
                lastNetwork = network
                lastTransport = null
                notifyChanged("available")
            }

            override fun onLost(network: Network) {
                if (lastNetwork == network) {
                    lastNetwork = null
                    lastTransport = null
                }
                notifyChanged("lost")
            }

            override fun onCapabilitiesChanged(
                network: Network,
                capabilities: NetworkCapabilities,
            ) {
                val transport = transportOf(capabilities)
                if (lastNetwork == network && lastTransport == transport) {
                    return
                }
                lastNetwork = network
                lastTransport = transport
                notifyChanged(transport)
            }
        }
        val ok = runCatching {
            manager.registerDefaultNetworkCallback(callback)
        }.isSuccess
        if (ok) {
            registered = true
            Log.i(TAG, "network callback registered")
        } else {
            Log.w(TAG, "registerDefaultNetworkCallback failed, fallback to no monitor")
        }
    }

    fun addListener(listener: (reason: String) -> Unit) {
        listeners.addIfAbsent(listener)
    }

    fun removeListener(listener: (reason: String) -> Unit) {
        listeners.remove(listener)
    }

    /** 立刻清理共享连接（供启动/手动重连时复用）。 */
    fun dropSharedConnections(reason: String) {
        runCatching { WebRtcMqttPool.closeAll() }
        Log.i(TAG, "shared mqtt pool closed, reason=$reason")
    }

    private fun notifyChanged(reason: String) {
        lastReason = reason
        handler.removeCallbacksAndMessages(null)
        val runnable = Runnable {
            pending = null
            dropSharedConnections(reason)
            for (listener in listeners) {
                runCatching { listener(reason) }
            }
            Log.i(TAG, "network changed, reason=$reason, listeners=${listeners.size}")
        }
        pending = runnable
        handler.postDelayed(runnable, DEBOUNCE_MS)
    }
}
