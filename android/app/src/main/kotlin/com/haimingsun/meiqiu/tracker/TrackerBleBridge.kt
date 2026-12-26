package com.haimingsun.meiqiu.tracker

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.jimi.ble.BluetoothConfig
import com.jimi.ble.BluetoothLESDK
import com.jimi.ble.command.replyReceivedAlmReport
import com.jimi.ble.command.replyReceivedInfoReport
import com.jimi.ble.command.sendUserCommand
import com.jimi.ble.entity.parse.BtParseData
import com.jimi.ble.interfaces.OnBluetoothGattCallback
import com.jimi.ble.interfaces.ProtocolParseData
import com.jimi.ble.protocol.TagProtocol
import com.jimi.ble.utils.InstructionAnalysis

/**
 * 几米宠物定位器（A64A1 / A64A2）蓝牙桥。
 *
 * 方案 A：扫描统一由 Flutter 侧 flutter_blue_plus 负责（一次扫描同时识别毛球
 * 设备与几米定位器），本桥只负责「连接 / 鉴权 / 指令 / 上报解析」，因此不会与
 * 配网扫描同时占用扫描窗口。
 *
 * 说明：几米 SDK 是进程内单例，同一时刻只能维持一台定位器的连接。
 */
internal class TrackerBleBridge(private val appContext: Context) {

    private var initialized = false
    private var listening = false
    private var eventSink: ((Map<String, Any?>) -> Unit)? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pending: PendingCommand? = null

    private data class PendingCommand(
        val command: String,
        val result: (Map<String, Any?>) -> Unit,
        val timeout: Runnable,
    )

    private val gattCallback = object : OnBluetoothGattCallback.ParsedBluetoothGattCallback() {
        override fun onConnected() {
            emit("connected", "mac" to safeMac())
        }

        override fun onAuthenticationPassed() {
            emit("authenticated", "mac" to safeMac())
        }

        override fun onConnectFailure(status: Int) {
            emit("connectFailed", "status" to status)
            completePending(mapOf("ok" to false, "error" to "connect_failed"))
            runCatching { BluetoothLESDK.close() }
        }

        override fun onDisconnect() {
            emit("disconnected")
            completePending(mapOf("ok" to false, "error" to "disconnected"))
        }

        override fun onNotifyReceived(data: ProtocolParseData) {
            val parsed = data as? BtParseData ?: return
            handleParsed(parsed)
        }

        override fun onRemoteRssiReceive(rssi: Int, status: Int) {
            emit("rssi", "rssi" to rssi, "status" to status)
        }
    }

    fun setEventSink(sink: ((Map<String, Any?>) -> Unit)?) {
        eventSink = sink
    }

    fun startListening() {
        ensureInitialized()
        if (listening) return
        runCatching { BluetoothLESDK.addOnBleGattCallbackListener(gattCallback) }
        listening = true
    }

    fun stopListening() {
        if (!listening) return
        runCatching { BluetoothLESDK.removeOnBleGattCallbackListener(gattCallback) }
        listening = false
    }

    fun ensureInitialized() {
        if (initialized) return
        // TagProtocol 对应宠物定位器（服务 UUID 0000FEE9-0000-1000-8000-00805F9B34FB）。
        val config = BluetoothConfig.Builder()
            .setNeedNegotiationMTU(512)
            .setProtocol(TagProtocol())
            .setNeedFilterDevice(false)
            .build()
        BluetoothLESDK.init(appContext, config, true)
        BluetoothLESDK.setDebug(true)
        initialized = true
        Log.i(LOG_TAG, "tracker sdk initialized")
    }

    fun isSupported(): Boolean = runCatching { BluetoothLESDK.isSupportBLE() }.getOrDefault(false)

    fun isBluetoothOpen(): Boolean =
        runCatching { BluetoothLESDK.isBLEOpen() }.getOrDefault(false)

    fun connect(address: String, imei: String?, secret: String?) {
        ensureInitialized()
        startListening()
        // 厂商 demo 固定调用 setSecret("")（空串 = 用默认 secret）。这里显式设置，
        // 避免 SDK 单例残留上一次的 secret 导致鉴权失败。
        runCatching { BluetoothLESDK.setSecret(secret ?: "") }
        // 空 IMEI 原样传空串（不要替换成 15 个 0）：实测传 "000000000000000" 时
        // 设备会在鉴权阶段回一个未识别包（ack=66049，疑似 IMEI 校验失败）并把连接
        // 断掉；空串则交给 SDK 走"未提供 IMEI"的分支。
        val resolvedImei = imei?.trim().orEmpty()
        val ok = runCatching {
            BluetoothLESDK.connect(address, resolvedImei, false)
        }.getOrDefault(false)
        emit("connectRequested", "ok" to ok, "mac" to address)
        Log.i(LOG_TAG, "connect mac=$address ok=$ok")
    }

    fun disconnect() {
        runCatching { BluetoothLESDK.disconnect() }
        runCatching { BluetoothLESDK.close() }
        completePending(mapOf("ok" to false, "error" to "disconnected"))
    }

    fun isPaired(): Boolean = runCatching { BluetoothLESDK.isPair() }.getOrDefault(false)

    fun createBond(): Boolean = runCatching { BluetoothLESDK.createBond() }.getOrDefault(false)

    fun pair(pin: String): Boolean = runCatching { BluetoothLESDK.pair(pin) }.getOrDefault(false)

    fun connectedMac(): String? = safeMac()

    /**
     * 下发 ASCII 指令并等待设备应答（约定形如 `VERSION,OK` / `SHUTDOWN,FAIL`）。
     * 设备未回包时按 [timeoutMs] 超时结束。
     */
    fun sendCommand(command: String, timeoutMs: Long, result: (Map<String, Any?>) -> Unit) {
        val trimmed = command.trim()
        if (trimmed.isEmpty()) {
            result(mapOf("ok" to false, "error" to "empty_command"))
            return
        }
        ensureInitialized()
        startListening()
        completePending(mapOf("ok" to false, "error" to "superseded"))

        val timeout = Runnable {
            if (pending?.command == trimmed) {
                pending = null
                emit("commandTimeout", "command" to trimmed)
                result(mapOf("ok" to false, "command" to trimmed, "error" to "timeout"))
            }
        }
        pending = PendingCommand(trimmed, result, timeout)
        mainHandler.postDelayed(timeout, timeoutMs)

        // 发送通道必须是 sendUserCommand（BT/TagProtocol 族）。
        // 实测对照：同样发 SELFCHECK,ON#，sendUserCommand 能触发设备上报 sysInfo，
        // 而 sendCustomCommand（OBD 族）连 demo 自己的 VERSION 都发不出去、
        // 45 秒内没有任何上报——那条路对本设备无效。
        val sent = runCatching { BluetoothLESDK.sendUserCommand(trimmed) }.getOrDefault(false)
        if (!sent) {
            mainHandler.removeCallbacks(timeout)
            pending = null
            result(mapOf("ok" to false, "command" to trimmed, "error" to "send_failed"))
        }
    }

    private fun handleParsed(data: BtParseData) {
        when (data.ack) {
            InstructionAnalysis.BT.ACK_ASCII_COMMANDS -> {
                val text = runCatching { data.getAsciiCommandResult() }.getOrNull().orEmpty()
                emit("ascii", "value" to text)
                completePending(mapOf("ok" to true, "value" to text))
            }

            InstructionAnalysis.BT.ACK_INFO_REPORT -> {
                val info = runCatching { data.getInfoReport() }.getOrNull() ?: return
                runCatching { BluetoothLESDK.replyReceivedInfoReport(info.infoId) }
                emit(
                    "info",
                    "infoId" to info.infoId,
                    "battery" to info.battery,
                    "simSignal" to info.simSignal,
                    "bleSignal" to info.bleSignal,
                    "stepCount" to info.stepCount,
                    "moveState" to info.moveState,
                    "utcTimestamp" to info.utcTimestamp,
                    "tagOnly" to info.tagOnly,
                )
            }

            InstructionAnalysis.BT.ACK_SELF_CHECK_REPORT -> {
                val check = runCatching { data.getSelfCheckReport() }.getOrNull() ?: return
                runCatching { BluetoothLESDK.replyReceivedInfoReport(check.infoId) }
                emit(
                    "selfCheck",
                    "infoId" to check.infoId,
                    "tagValid" to check.tagValid,
                    "gpsLocked" to check.gpsLocked,
                    "networkStatus" to check.networkStatus,
                    "simStatus" to check.simStatus,
                    "simActivationProgress" to check.simActivationProgress,
                    "simErrorCode" to check.simErrorCode,
                )
            }

            InstructionAnalysis.BT.ACK_VERSION_REPORT -> {
                val version = runCatching { data.getVersionReport() }.getOrNull() ?: return
                runCatching { BluetoothLESDK.replyReceivedInfoReport(version.infoId) }
                emit(
                    "version",
                    "infoId" to version.infoId,
                    "bluetoothVersion" to version.bluetoothModuleVersion,
                    "communicationVersion" to version.communicationModuleVersion,
                )
            }

            InstructionAnalysis.BT.ACK_SYS_INFO_REPORT -> {
                // 厂商文档提到该上报需应答，但 BT 协议未导出对应 reply 扩展函数，
                // 暂只解析并上报，待实机确认是否需要补 reply。
                val sys = runCatching { data.getSysInfoReport() }.getOrNull() ?: return
                emit(
                    "sysInfo",
                    "sn" to sys.SN,
                    "address" to sys.address,
                    "imei" to sys.IMEI,
                    "csq" to sys.networkSignalCSQ,
                    "batteryVoltage" to sys.batteryVoltage,
                    "networkStatus" to sys.networkStatus,
                    "softCardStatus" to sys.softCardStatus,
                    "softCardProgress" to sys.softCardProgress,
                    "softCardErrorCode" to sys.softCardErrorCode,
                    "domainAndPort" to sys.domainAndPort,
                )
            }

            InstructionAnalysis.BT.ACK_ALM_REPORT -> {
                val alarms = runCatching { data.getAlarmReports() }.getOrNull().orEmpty()
                runCatching { BluetoothLESDK.replyReceivedAlmReport() }
                emit(
                    "alarms",
                    "items" to alarms.map {
                        mapOf("alarmId" to it.alarmId, "utcTimeMillis" to it.utcTimeMillis)
                    },
                )
            }

            else -> emit("unknown", "ack" to data.ack)
        }
    }

    private fun completePending(extra: Map<String, Any?>) {
        val current = pending ?: return
        pending = null
        mainHandler.removeCallbacks(current.timeout)
        current.result(extra + mapOf("command" to current.command))
    }

    private fun safeMac(): String? = runCatching { BluetoothLESDK.getConnectMac() }.getOrNull()

    private fun emit(type: String, vararg extras: Pair<String, Any?>) {
        val payload = HashMap<String, Any?>(extras.size + 1)
        payload["type"] = type
        extras.forEach { payload[it.first] = it.second }
        Log.i(LOG_TAG, "tracker event $payload")
        mainHandler.post { eventSink?.invoke(payload) }
    }

    private companion object {
        const val LOG_TAG = "FURBALL_TRACKER"
        // 仅作为"connect 完全不传 IMEI"时的兜底；正常路径由调用方传入，
        // 留空时按上面的逻辑传空串。
        const val DEFAULT_IMEI = "000000000000000"
    }
}
