package com.haimingsun.meiqiu.webrtc

/**
 * 直播 / 回看播放器共享的 MQTT 信令连接池。
 *
 * 背景（真机 11-02 实测）：每次起流都要重新建 MQTT 连接（TLS 握手 + CONNECT），
 * 在 4G 上稳定占 300~400ms，占「点开直播 / 回看返回」总起流时间的 1/4。
 * 直播与回看按 `(mqttUrl, username, clientId)` 复用同一条连接：
 *
 * - 同一把 key 的会话直接接管已有连接（[NativeMqttClient.setMessageHandler] 换处理器）；
 * - 连接空闲 [idleCloseMs] 后自动关闭，避免长期挂着耗电；
 * - 连接已断开（[NativeMqttClient.isAlive] 为 false）时自动重建。
 */
internal object WebRtcMqttPool {
    private const val idleCloseMs = 30_000L

    private data class Slot(
        val key: String,
        val client: NativeMqttClient,
        var idleTask: Thread? = null,
    )

    private var slot: Slot? = null

    /** 连接复用键：同一 broker + 同一套信令凭证即可复用。 */
    fun key(mqttUrl: String, username: String, clientId: String?): String {
        return listOf(mqttUrl, username, clientId ?: "").joinToString("|")
    }

    /**
     * 取一条可用于 [key] 的连接。
     *
     * @return Pair(连接, 是否复用旧连接)。复用时调用方**不要**再 connect()。
     */
    @Synchronized
    fun obtain(key: String, build: () -> NativeMqttClient): Pair<NativeMqttClient, Boolean> {
        val current = slot
        if (current != null && current.key == key && current.client.isAlive()) {
            current.idleTask?.interrupt()
            current.idleTask = null
            return current.client to true
        }
        current?.let { old ->
            old.idleTask?.interrupt()
            runCatching { old.client.close() }
        }
        val created = build()
        slot = Slot(key, created)
        return created to false
    }

    /**
     * 连接已坏（Broken pipe / 订阅失败）：立即丢弃，不要再等空闲超时。
     *
     * 切网络后旧 TCP 会半开：`isConnected` 仍为 true，订阅/发布才报 Broken pipe。
     * 不主动丢弃的话后续会话会一直复用这条死连接，表现为「能 StartWebRTC、但
     * 设备永远等不到 join/offer」（真机 11-05 15:22 复现）。
     */
    @Synchronized
    fun discard(client: NativeMqttClient?) {
        val current = slot ?: return
        if (client == null || current.client !== client) {
            return
        }
        current.idleTask?.interrupt()
        runCatching { current.client.close() }
        slot = null
    }

    /** 会话结束：连接保活 [idleCloseMs]，期间同 key 的新会话直接复用。 */
    @Synchronized
    fun release(client: NativeMqttClient?) {
        val current = slot ?: return
        if (client == null || current.client !== client) {
            return
        }
        current.idleTask?.interrupt()
        current.idleTask = Thread {
            try {
                Thread.sleep(idleCloseMs)
            } catch (_: InterruptedException) {
                return@Thread
            }
            synchronized(this) {
                if (slot?.client === client) {
                    runCatching { client.close() }
                    slot = null
                }
            }
        }.also {
            it.name = "webrtc-mqtt-idle"
            it.isDaemon = true
            it.start()
        }
    }

    @Synchronized
    fun closeAll() {
        slot?.let { current ->
            current.idleTask?.interrupt()
            runCatching { current.client.close() }
        }
        slot = null
    }
}
