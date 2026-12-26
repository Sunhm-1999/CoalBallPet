package com.haimingsun.meiqiu.webrtc

import android.util.Log
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.security.MessageDigest
import java.nio.charset.StandardCharsets
import java.security.SecureRandom
import java.util.Base64
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

/// 手写 MQTT 客户端：连接/订阅/发布/信令等待，供播放会话使用。

/// 超过该时长没收到对端任何数据，就认为连接已半开失效（切网络常见）。
private const val ALIVE_IDLE_TIMEOUT_MS = 90_000L

/// 与 `WebrtcLiveBridge` 保持同一个 logcat tag：`adb logcat -s WebRtcLiveNative`
/// 能同时抓到原生建链阶段日志和这里的 MQTT 连接细节，不用再切过滤条件。
private const val MQTT_LOG_TAG = "WebRtcLiveNative"

/// 日志脱敏：用户名只留前 8 位（够和 broker 日志、`mqtt_user` 表对账），密码永不落日志。
private fun maskCredential(value: String): String {
    if (value.isEmpty()) return "<empty>"
    return if (value.length <= 8) "${value.take(2)}***" else "${value.take(8)}***"
}

/// MQTT 3.1.1 CONNACK 返回码 → 可读原因，便于直接判断是账号问题还是服务端不可用。
private fun mqttConnAckReason(rc: Int): String = when (rc) {
    0 -> "accepted"
    1 -> "unacceptable_protocol_version"
    2 -> "identifier_rejected"
    3 -> "server_unavailable"
    4 -> "bad_username_or_password"
    5 -> "not_authorized"
    else -> "unknown"
}

internal class NativeMqttClient(
    private val mqttUrl: String,
    private val clientId: String?,
    private val username: String,
    private val password: String,
    private val connectTimeoutMs: Int,
    onMessage: (topic: String, payload: String) -> Unit,
    private val onError: (Throwable) -> Unit,
) {
    private val latches = ConcurrentHashMap<String, CountDownLatch>()
    /** 会话可在复用连接时替换消息处理器：连接保活、按当前会话分发。 */
    @Volatile
    private var lastInboundAtMs = 0L

    @Volatile
    private var messageHandler: (String, String) -> Unit = onMessage
    @Volatile
    private var stopped = false
    /** 读线程已判定连接损坏（EOF / IO 异常）：保活池不得再复用，必须重建。 */
    @Volatile
    private var broken = false
    private var socket: Socket? = null
    private var input: DataInputStream? = null
    private var output: DataOutputStream? = null
    private var readerThread: Thread? = null
    private var nextPacketId = AtomicInteger(1)
    private val websocket = mqttUrl.startsWith("ws://", ignoreCase = true) ||
        mqttUrl.startsWith("wss://", ignoreCase = true)
    private val secureRandom = SecureRandom()

    /// 连接目标（scheme://host:port），日志回放用；不含路径与任何凭据。
    @Volatile
    private var targetLabel: String = mqttUrl

    /// 实际写进 CONNECT 报文的 clientId：broker 侧日志/EMQX 客户端列表里认的就是它。
    @Volatile
    private var activeClientId: String = clientId ?: ""

    fun connect() {
        val uri = java.net.URI(mqttUrl)
        val host = uri.host ?: throw IllegalArgumentException("MQTT URL host is required.")
        val secure = if (websocket) {
            uri.scheme.equals("wss", ignoreCase = true)
        } else {
            uri.scheme.equals("mqtts", ignoreCase = true) ||
                uri.scheme.equals("ssl", ignoreCase = true)
        }
        val port = if (uri.port > 0) {
            uri.port
        } else {
            when {
                websocket && secure -> 443
                websocket -> 80
                secure -> 8883
                else -> 1883
            }
        }
        // clientId 为空时由客户端生成：只能生成一次，否则日志里的 id 和 broker 收到的不是同一个。
        val client = clientId ?: "android_webrtc_${UUID.randomUUID()}"
        targetLabel = "${uri.scheme ?: "mqtt"}://$host:$port"
        activeClientId = client
        val startedAtMs = System.currentTimeMillis()
        // 每一步单独打点：失败时 stage 直接说明卡在 TCP / TLS / WebSocket / 认证哪一层，
        // 不用再靠异常文本猜（此前只抛一句 "MQTT connect failed."，无法区分 TLS 与认证失败）。
        var stage = "tcp_connect"
        Log.i(
            MQTT_LOG_TAG,
            "mqtt connect begin target=$targetLabel clientId=$client " +
                "user=${maskCredential(username)}",
        )
        try {
            val rawSocket = if (secure) {
                SSLSocketFactory.getDefault().createSocket(host, port) as Socket
            } else {
                Socket().also { it.connect(InetSocketAddress(host, port), connectTimeoutMs) }
            }
            socket = rawSocket
            input = DataInputStream(BufferedInputStream(rawSocket.getInputStream()))
            output = DataOutputStream(BufferedOutputStream(rawSocket.getOutputStream()))
            if (secure) {
                // SSLSocket 默认惰性握手：显式握手才能把「证书/协议」失败与「账号认证」失败
                // 分到不同 stage；已握手时 startHandshake() 是空操作。
                stage = "tls_handshake"
                (rawSocket as? SSLSocket)?.startHandshake()
            }
            if (websocket) {
                stage = "websocket_handshake"
                performWebSocketHandshake(host, port, uri.path.takeIf { it.isNotBlank() } ?: "/")
            }
            stage = "connect_write"
            writePacket(buildConnectPacket(client))
            stage = "connack_read"
            val connAck = readPacket() ?: throw IllegalStateException("MQTT CONNACK was not received.")
            stage = "connack"
            val connAckCode = connAck.body.getOrNull(1)?.toInt()?.and(0xFF) ?: -1
            if (connAck.type != 2 || connAck.body.size < 2 || connAckCode != 0) {
                // rc=4/5 是 broker 明确拒绝账号（账号不存在/密码错/未授权），与网络、TLS 无关；
                // 带上 rc 才能和 EMQX 的 authentication_failure 日志直接对上。
                throw IllegalStateException(
                    "MQTT connect failed. replyType=${connAck.type} " +
                        "rc=$connAckCode(${mqttConnAckReason(connAckCode)})",
                )
            }
            Log.i(
                MQTT_LOG_TAG,
                "mqtt connect success target=$targetLabel clientId=$client " +
                    "user=${maskCredential(username)} elapsedMs=${System.currentTimeMillis() - startedAtMs} " +
                    "tls=${tlsLabel(rawSocket)}",
            )
            startReader()
        } catch (error: Throwable) {
            Log.w(
                MQTT_LOG_TAG,
                "mqtt connect failed stage=$stage target=$targetLabel clientId=$client " +
                    "user=${maskCredential(username)} elapsedMs=${System.currentTimeMillis() - startedAtMs} " +
                    "error=${error.javaClass.simpleName}: ${error.message}",
                error,
            )
            throw error
        }
    }

    /// 成功握手后回放协商结果：证书链/协议版本问题会先在这里暴露。
    private fun tlsLabel(socket: Socket): String {
        val ssl = socket as? SSLSocket ?: return "none"
        return runCatching { "${ssl.session.protocol}/${ssl.session.cipherSuite}" }
            .getOrDefault("unknown")
    }

    /// RFC 6455 握手：HTTP Upgrade 后，MQTT 报文作为二进制 WebSocket 帧传输。
    private fun performWebSocketHandshake(host: String, port: Int, path: String) {
        val keyBytes = ByteArray(16).also { secureRandom.nextBytes(it) }
        val key = Base64.getEncoder().encodeToString(keyBytes)
        val request = buildString {
            append("GET ").append(path).append(" HTTP/1.1\r\n")
            append("Host: ").append(host).append(':').append(port).append("\r\n")
            append("Upgrade: websocket\r\n")
            append("Connection: Upgrade\r\n")
            append("Sec-WebSocket-Key: ").append(key).append("\r\n")
            append("Sec-WebSocket-Version: 13\r\n")
            append("\r\n")
        }
        val stream = output ?: throw IllegalStateException("MQTT output stream is closed.")
        stream.write(request.toByteArray(StandardCharsets.UTF_8))
        stream.flush()
        val response = ByteArrayOutputStream()
        val inputStream = input ?: throw IllegalStateException("MQTT input stream is closed.")
        while (true) {
            val byte = inputStream.read()
            if (byte < 0) throw IllegalStateException("WebSocket handshake ended early.")
            response.write(byte)
            if (response.size() > 16 * 1024) {
                throw IllegalStateException("WebSocket handshake response is too large.")
            }
            if (response.toByteArray().toString(StandardCharsets.UTF_8).contains("\r\n\r\n")) break
        }
        val headerText = response.toByteArray().toString(StandardCharsets.UTF_8)
        val statusLine = headerText.substringBefore("\r\n")
        if (!statusLine.contains(" 101 ")) {
            throw IllegalStateException("WebSocket handshake failed: $statusLine")
        }
        val expectedAccept = computeWebSocketAccept(key)
        val actualAccept = headerText
            .lines()
            .firstOrNull { it.startsWith("Sec-WebSocket-Accept:", ignoreCase = true) }
            ?.substringAfter(':')
            ?.trim()
        if (actualAccept != expectedAccept) {
            throw IllegalStateException("WebSocket Sec-WebSocket-Accept mismatch.")
        }
    }

    private fun computeWebSocketAccept(key: String): String {
        val digest = MessageDigest.getInstance("SHA-1")
            .digest("${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11".toByteArray(StandardCharsets.UTF_8))
        return Base64.getEncoder().encodeToString(digest)
    }

    fun subscribe(topic: String) {
        writePacket(buildSubscribePacket(topic))
    }

    fun publish(topic: String, payload: String) {
        writePacket(buildPublishPacket(topic, payload))
    }

    /// 等待一次信令。同一时刻只有一个会话使用共享连接（直播/回看互斥），latch 按类型即可。
    fun awaitMessage(type: String, timeoutMs: Int, scope: String = "") {
        val key = type
        val latch = latches.computeIfAbsent(key) { CountDownLatch(1) }
        if (!latch.await(timeoutMs.toLong(), TimeUnit.MILLISECONDS)) {
            throw IllegalStateException("Timed out waiting for $type.")
        }
        latches.remove(key)
    }

    fun markSignalType(type: String, scope: String = "") {
        val key = type
        latches.computeIfAbsent(key) { CountDownLatch(1) }.countDown()
    }

    fun setMessageHandler(handler: (String, String) -> Unit) {
        messageHandler = handler
    }

    /// 复用连接时清空上一次会话遗留的信令等待位，避免计数串到新会话。
    fun resetSignalLatches() {
        latches.clear()
    }

    /// 连接是否仍可用：保活复用时据此决定直接复用还是重连。
    fun isAlive(): Boolean {
        if (stopped || broken) return false
        val socket = socket ?: return false
        if (!socket.isConnected) return false
        // 半开连接：切网络后 TCP 已死但 isConnected 仍为 true，publish 不报错却永远
        // 到不了对端（真机 11-05 10:23：设备会话一直卡在 JOINED 等不到 offer）。
        // 用"最近一次收到对端数据"的时间兜底：超过 90s 没有入站就当作已断开。
        val last = lastInboundAtMs
        if (last == 0L) return true
        return System.currentTimeMillis() - last < ALIVE_IDLE_TIMEOUT_MS
    }

    fun close() {
        stopped = true
        runCatching { socket?.close() }
        socket = null
        input = null
        output = null
    }

    private fun startReader() {
        readerThread = Thread {
            while (!stopped) {
                try {
                    val packet = readPacket()
                    if (packet == null) {
                        // 对端正常/异常关闭：这条连接不能再复用。
                        broken = true
                        if (!stopped) {
                            Log.w(
                                MQTT_LOG_TAG,
                                "mqtt connection closed by peer target=$targetLabel " +
                                    "clientId=$activeClientId",
                            )
                        }
                        break
                    }
                    lastInboundAtMs = System.currentTimeMillis()
                    if (packet.type == 3) {
                        val publish = parsePublishPacket(packet.body)
                        messageHandler(publish.first, publish.second)
                    }
                } catch (error: Throwable) {
                    broken = true
                    if (!stopped) {
                        // 已有连接中途断开（切网络后的半开 TCP、订阅被 ACL 拒等）也留痕，
                        // 否则线上只能看到「信令收不到」而看不出连接是何时坏的。
                        Log.w(
                            MQTT_LOG_TAG,
                            "mqtt reader failed target=$targetLabel clientId=$activeClientId " +
                                "error=${error.javaClass.simpleName}: ${error.message}",
                            error,
                        )
                        onError(error)
                    }
                    break
                }
            }
        }.also {
            it.name = "webrtc-mqtt-reader"
            it.isDaemon = true
            it.start()
        }
    }

    @Synchronized
    private fun writePacket(packet: ByteArray) {
        val stream = output ?: throw IllegalStateException("MQTT output stream is closed.")
        if (websocket) {
            stream.write(buildWebSocketFrame(opcode = 0x2, payload = packet, mask = true))
        } else {
            stream.write(packet)
        }
        stream.flush()
    }

    private fun readPacket(): MqttPacket? {
        val stream = input ?: return null
        if (websocket) {
            val message = readWebSocketMessage() ?: return null
            if (message.isEmpty()) return null
            val headerType = message[0]
            val parsed = parseMqttRemainingLength(message, 1)
            if (message.size < 1 + parsed.second + parsed.first) {
                throw IllegalStateException("MQTT packet over WebSocket is truncated.")
            }
            val body = message.copyOfRange(
                1 + parsed.second,
                1 + parsed.second + parsed.first,
            )
            return MqttPacket(
                type = headerType.toInt() shr 4,
                flags = headerType.toInt() and 0x0f,
                body = body,
            )
        }
        val first = stream.read()
        if (first < 0) return null
        val remainingLength = readMqttRemainingLength(stream)
        val body = ByteArray(remainingLength)
        stream.readFully(body)
        return MqttPacket(type = first shr 4, flags = first and 0x0f, body = body)
    }

    /// 读取一个完整的 WebSocket 消息（自动合并分片、应答 ping、忽略 pong）。
    private fun readWebSocketMessage(): ByteArray? {
        val accumulated = ByteArrayOutputStream()
        while (true) {
            val frame = readWebSocketFrame() ?: return null
            when (frame.opcode) {
                0x1, 0x2, 0x0 -> {
                    accumulated.write(frame.payload)
                    if (frame.fin) return accumulated.toByteArray()
                }
                0x9 -> {
                    // 平台 ping：回 pong（客户端帧按 RFC 6455 掩码）。
                    writePacketRaw(buildWebSocketFrame(opcode = 0xA, payload = frame.payload, mask = true))
                }
                0xA -> Unit // pong 忽略
                0x8 -> return null // close：会话结束
                else -> Unit
            }
        }
    }

    private fun readWebSocketFrame(): WebSocketFrame? {
        val stream = input ?: return null
        val first = stream.read()
        if (first < 0) return null
        val second = stream.read()
        if (second < 0) return null
        val fin = (first and 0x80) != 0
        val opcode = first and 0x0F
        var length = (second and 0x7F).toLong()
        if (length == 126L) {
            val high = stream.read()
            val low = stream.read()
            if (high < 0 || low < 0) return null
            length = ((high shl 8) or low).toLong()
        } else if (length == 127L) {
            length = 0
            for (i in 0 until 8) {
                val byte = stream.read()
                if (byte < 0) return null
                length = (length shl 8) or (byte.toLong() and 0xFF)
            }
        }
        if (length > Int.MAX_VALUE.toLong()) {
            throw IllegalStateException("WebSocket frame is too large.")
        }
        val masked = (second and 0x80) != 0
        val mask = if (masked) ByteArray(4).also { stream.readFully(it) } else null
        val payload = ByteArray(length.toInt())
        stream.readFully(payload)
        if (mask != null) {
            for (i in payload.indices) {
                payload[i] = (payload[i].toInt() xor mask[i % 4].toInt()).toByte()
            }
        }
        return WebSocketFrame(fin = fin, opcode = opcode, payload = payload)
    }

    /// 组装客户端 → 服务端 WebSocket 帧（RFC 6455：客户端帧必须掩码）。
    private fun buildWebSocketFrame(opcode: Int, payload: ByteArray, mask: Boolean): ByteArray {
        val length = payload.size
        val maskKey = if (mask) ByteArray(4).also { secureRandom.nextBytes(it) } else null
        val header = ByteArrayOutputStream()
        header.write(0x80 or opcode)
        when {
            length < 126 -> header.write((if (mask) 0x80 else 0) or length)
            length <= 0xFFFF -> {
                header.write((if (mask) 0x80 else 0) or 126)
                header.write((length shr 8) and 0xFF)
                header.write(length and 0xFF)
            }
            else -> {
                header.write((if (mask) 0x80 else 0) or 127)
                for (i in 7 downTo 0) {
                    header.write(((length.toLong() shr (8 * i)) and 0xFF).toInt())
                }
            }
        }
        if (maskKey != null) header.write(maskKey)
        val frame = header.toByteArray()
        if (maskKey == null) {
            return frame + payload
        }
        val maskedPayload = ByteArray(length)
        for (i in payload.indices) {
            maskedPayload[i] = (payload[i].toInt() xor maskKey[i % 4].toInt()).toByte()
        }
        return frame + maskedPayload
    }

    @Synchronized
    private fun writePacketRaw(packet: ByteArray) {
        val stream = output ?: throw IllegalStateException("MQTT output stream is closed.")
        stream.write(packet)
        stream.flush()
    }

    private data class WebSocketFrame(
        val fin: Boolean,
        val opcode: Int,
        val payload: ByteArray,
    )

    private fun buildConnectPacket(client: String): ByteArray {
        val payload = ByteArrayOutputStream().apply {
            writeMqttString(client)
            writeMqttString(username)
            writeMqttString(password)
        }.toByteArray()
        val variableHeader = ByteArrayOutputStream().apply {
            writeMqttString("MQTT")
            write(4)
            write(0xC2)
            write(0)
            write(30)
        }.toByteArray()
        return buildMqttPacket(0x10, variableHeader + payload)
    }

    private fun buildSubscribePacket(topic: String): ByteArray {
        val packetId = nextPacketId.getAndIncrement().coerceAtMost(65535)
        val body = ByteArrayOutputStream().apply {
            write((packetId shr 8) and 0xff)
            write(packetId and 0xff)
            writeMqttString(topic)
            write(0)
        }.toByteArray()
        return buildMqttPacket(0x82, body)
    }

    private fun buildPublishPacket(topic: String, payload: String): ByteArray {
        val body = ByteArrayOutputStream().apply {
            writeMqttString(topic)
            write(payload.toByteArray(StandardCharsets.UTF_8))
        }.toByteArray()
        return buildMqttPacket(0x30, body)
    }

    private data class MqttPacket(
        val type: Int,
        val flags: Int,
        val body: ByteArray,
    )
}

private fun buildMqttPacket(header: Int, body: ByteArray): ByteArray {
    return ByteArrayOutputStream().apply {
        write(header)
        write(encodeMqttRemainingLength(body.size))
        write(body)
    }.toByteArray()
}

private fun encodeMqttRemainingLength(value: Int): ByteArray {
    var remaining = value
    val bytes = ByteArrayOutputStream()
    do {
        var encodedByte = remaining % 128
        remaining /= 128
        if (remaining > 0) {
            encodedByte = encodedByte or 128
        }
        bytes.write(encodedByte)
    } while (remaining > 0)
    return bytes.toByteArray()
}

private fun readMqttRemainingLength(input: DataInputStream): Int {
    var multiplier = 1
    var value = 0
    var encodedByte: Int
    do {
        encodedByte = input.read()
        if (encodedByte < 0) throw IllegalStateException("MQTT packet ended early.")
        value += (encodedByte and 127) * multiplier
        multiplier *= 128
        if (multiplier > 128 * 128 * 128) {
            throw IllegalStateException("Malformed MQTT remaining length.")
        }
    } while ((encodedByte and 128) != 0)
    return value
}

/// 从字节数组解析 MQTT remaining length；返回 (length, 已消费字节数)。
private fun parseMqttRemainingLength(bytes: ByteArray, start: Int): Pair<Int, Int> {
    var multiplier = 1
    var value = 0
    var offset = start
    var encodedByte: Int
    do {
        if (offset >= bytes.size) {
            throw IllegalStateException("MQTT remaining length ended early.")
        }
        encodedByte = bytes[offset].toInt() and 0xFF
        offset += 1
        value += (encodedByte and 127) * multiplier
        multiplier *= 128
        if (multiplier > 128 * 128 * 128) {
            throw IllegalStateException("Malformed MQTT remaining length.")
        }
    } while ((encodedByte and 128) != 0)
    return value to offset - start
}

private fun ByteArrayOutputStream.writeMqttString(value: String) {
    val bytes = value.toByteArray(StandardCharsets.UTF_8)
    write((bytes.size shr 8) and 0xff)
    write(bytes.size and 0xff)
    write(bytes)
}

private fun parsePublishPacket(body: ByteArray): Pair<String, String> {
    if (body.size < 2) throw IllegalArgumentException("MQTT publish body is too short.")
    val topicLength = ((body[0].toInt() and 0xff) shl 8) or (body[1].toInt() and 0xff)
    val topicStart = 2
    val topicEnd = topicStart + topicLength
    if (body.size < topicEnd) throw IllegalArgumentException("MQTT publish topic is truncated.")
    val topic = String(body, topicStart, topicLength, StandardCharsets.UTF_8)
    val payload = String(body, topicEnd, body.size - topicEnd, StandardCharsets.UTF_8)
    return topic to payload
}
