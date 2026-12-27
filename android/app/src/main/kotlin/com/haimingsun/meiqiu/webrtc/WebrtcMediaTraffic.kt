package com.haimingsun.meiqiu.webrtc

import org.json.JSONObject
import org.webrtc.RTCStats
import org.webrtc.RTCStatsReport
import java.net.HttpURLConnection
import java.net.URL
import java.nio.charset.StandardCharsets
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/// WebRTC 媒体流量统计与上报（直播 + 录像点播共用）。
///
/// 统计口径（与后端约定一致）：
/// - P2P 直连的媒体字节不经过服务器，App 用 RTCStats 测出实际收发字节；
/// - 优先取 transport 级 `bytesSent/bytesReceived`；拿不到时汇总
///   outbound-rtp / inbound-rtp，并在日志注明采用的口径；
/// - 每 5 秒取一次快照，用「本次 - 上次」得到新增字节，差值不为负；
///   统计对象重建导致数值回退时本次差值按 0 处理并对齐基线；
/// - 每次有新增字节的采样生成一个新的 UUID v7 ReportID 发起上报；
///   同一批收到非 0 Code 或网络错误时保留该批次并用原 ReportID 重试；
/// - 是否上报以 StartWebRTC/StartRecord 响应 Body.TrafficReport 为准：p2p 会话始终
///   上报；relay 会话在 TrafficReport=client（平台计量未上线）时上报并强制 Path=turn，
///   TrafficReport=platform 或缺失时不上报（平台媒体面自己计量）。
internal const val WEBRTC_MEDIA_TRAFFIC_PATH_DIRECT = "direct"
internal const val WEBRTC_MEDIA_TRAFFIC_PATH_TURN = "turn"
internal const val WEBRTC_MEDIA_TRAFFIC_SOURCE_TRANSPORT = "transport"
internal const val WEBRTC_MEDIA_TRAFFIC_SOURCE_RTP = "rtp"
internal const val WEBRTC_MEDIA_TRAFFIC_REPORT_CLIENT = "client"
internal const val WEBRTC_MEDIA_TRAFFIC_REPORT_PLATFORM = "platform"

private const val TRAFFIC_SAMPLE_INTERVAL_MS = 5_000L

/// 静默断流判定：连续该时长收到字节数不增长就回调重连（5s 采样，约 2 个周期）。
internal const val MEDIA_STALL_TIMEOUT_MS = 12_000L
private const val TRAFFIC_CONNECTED_BASELINE_RETRY_COUNT = 8
private const val TRAFFIC_CONNECTED_BASELINE_RETRY_DELAY_MS = 1_000L
private const val TRAFFIC_FINAL_FLUSH_DEFAULT_WAIT_MS = 1_000L
private const val TRAFFIC_REPORT_CONNECT_TIMEOUT_MS = 8_000
private const val TRAFFIC_REPORT_READ_TIMEOUT_MS = 8_000
private const val TRAFFIC_REPORT_RETRY_BASE_MS = 8_000L
private const val TRAFFIC_REPORT_MAX_RETRY_DELAY_MS = 30_000L
private const val TRAFFIC_REPORT_MAX_ATTEMPTS = 15

/// relay（平台媒体汇聚）模式判断：仅响应显式返回 relay 时不上报。
internal fun isWebrtcRelayMode(value: String?): Boolean {
    return value?.equals("relay", ignoreCase = true) == true
}

/// relay 会话是否仍需要 App 上报：后端响应 TrafficReport=client（平台媒体面计量未上线）；
/// p2p 会话始终由 App 上报。relay 且 TrafficReport=platform/缺失时不上报。
internal fun shouldReportWebrtcMediaTraffic(mode: String?, trafficReport: String?): Boolean {
    if (!isWebrtcRelayMode(mode)) return true
    return trafficReport?.equals(WEBRTC_MEDIA_TRAFFIC_REPORT_CLIENT, ignoreCase = true) == true
}

/// relay 会话由 App 上报时，媒体对端是平台（SFU/TURN），Path 固定按 turn（平台转发）
/// 上报；p2p 会话返回 null，保留按真实候选链路解析出的 direct/turn。
internal fun resolveWebrtcMediaTrafficPathOverride(mode: String?): String? {
    return if (isWebrtcRelayMode(mode)) WEBRTC_MEDIA_TRAFFIC_PATH_TURN else null
}

/// 一次 WebRTC 统计快照的收发字节与口径。
internal data class WebrtcMediaTrafficSnapshot(
    val receivedBytes: Long,
    val sentBytes: Long,
    val path: String,
    val source: String,
)

/// 一批待上报的新增流量；[reportId] 为该批幂等键，重试必须复用。
internal data class MediaTrafficBatch(
    val reportId: String,
    val sessionId: String?,
    val path: String,
    val receivedBytes: Long,
    val sentBytes: Long,
    val date: String,
    val createdAtUtcMillis: Long,
) {
    var attempts: Int = 0
}

private val mediaTrafficUuidRandom = SecureRandom()

private val mediaTrafficUtcDateFormatter = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
    timeZone = TimeZone.getTimeZone("UTC")
}

/// 生成规范小写 UUID v7（版本位 7、变体位 RFC 4122）。
internal fun newMediaTrafficReportId(
    nowUtcMillis: Long = System.currentTimeMillis(),
): String {
    if (nowUtcMillis < 0 || nowUtcMillis > 0xffffffffffffL) {
        throw IllegalStateException("UUID v7 timestamp is outside the 48-bit range.")
    }
    val bytes = ByteArray(16)
    synchronized(mediaTrafficUuidRandom) {
        mediaTrafficUuidRandom.nextBytes(bytes)
    }
    bytes[0] = (nowUtcMillis ushr 40).toByte()
    bytes[1] = (nowUtcMillis ushr 32).toByte()
    bytes[2] = (nowUtcMillis ushr 24).toByte()
    bytes[3] = (nowUtcMillis ushr 16).toByte()
    bytes[4] = (nowUtcMillis ushr 8).toByte()
    bytes[5] = nowUtcMillis.toByte()
    bytes[6] = ((bytes[6].toInt() and 0x0f) or 0x70).toByte()
    bytes[8] = ((bytes[8].toInt() and 0x3f) or 0x80).toByte()
    val hex = bytes.joinToString("") { "%02x".format(it.toInt() and 0xff) }
    return buildString {
        append(hex.substring(0, 8))
        append('-')
        append(hex.substring(8, 12))
        append('-')
        append(hex.substring(12, 16))
        append('-')
        append(hex.substring(16, 20))
        append('-')
        append(hex.substring(20))
    }
}

/// UTC 自然日（YYYY-MM-DD），本批流量归属日期。
internal fun formatMediaTrafficUtcDate(utcMillis: Long): String {
    synchronized(mediaTrafficUtcDateFormatter) {
        return mediaTrafficUtcDateFormatter.format(Date(utcMillis))
    }
}

/// 从 RTCStatsReport 提取本次媒体流量快照。
///
/// 优先 transport 级 `bytesSent/bytesReceived`；缺失时汇总 outbound-rtp /
/// inbound-rtp。两者都拿不到（连接未建立 / 尚无媒体）返回 null。
internal fun extractWebrtcMediaTrafficSnapshot(
    report: RTCStatsReport,
): WebrtcMediaTrafficSnapshot? {
    val statsMap = report.statsMap
    val statsValues = statsMap.values.toList()
    val transport = statsValues.firstOrNull {
        it.type.isMediaTrafficType("transport")
    }
    if (transport != null) {
        val receivedBytes = transport.longTrafficMember("bytesReceived")
        val sentBytes = transport.longTrafficMember("bytesSent")
        if (receivedBytes != null && sentBytes != null) {
            return WebrtcMediaTrafficSnapshot(
                receivedBytes = receivedBytes,
                sentBytes = sentBytes,
                path = resolveMediaTrafficPath(
                    statsMap,
                    transport.stringTrafficMember("selectedCandidatePairId"),
                ),
                source = WEBRTC_MEDIA_TRAFFIC_SOURCE_TRANSPORT,
            )
        }
    }
    var receivedBytes = 0L
    var sentBytes = 0L
    for (stats in statsValues) {
        when {
            stats.type.isMediaTrafficType("inbound-rtp") -> {
                receivedBytes += stats.longTrafficMember("bytesReceived") ?: 0L
            }
            stats.type.isMediaTrafficType("outbound-rtp") -> {
                sentBytes += stats.longTrafficMember("bytesSent") ?: 0L
            }
        }
    }
    if (receivedBytes <= 0L && sentBytes <= 0L) return null
    return WebrtcMediaTrafficSnapshot(
        receivedBytes = receivedBytes,
        sentBytes = sentBytes,
        path = resolveMediaTrafficPath(statsMap, null),
        source = WEBRTC_MEDIA_TRAFFIC_SOURCE_RTP,
    )
}

/// 用当前选定 candidate-pair（或其本/远端 candidate）判断连接走 direct 还是 TURN。
/// 拿不到 candidate 信息时按接口默认值 direct 处理。
private fun resolveMediaTrafficPath(
    statsMap: Map<String, RTCStats>,
    selectedPairId: String?,
): String {
    val pairId = selectedPairId?.takeIf { it.isNotBlank() } ?: run {
        statsMap.values.firstOrNull { pair ->
            pair.type.isMediaTrafficType("candidate-pair") &&
                (pair.booleanTrafficMember("selected") == true ||
                    pair.booleanTrafficMember("nominated") == true ||
                    pair.stringTrafficMember("state")
                        ?.equals("succeeded", ignoreCase = true) == true)
        }?.id
    }
    val pair = pairId?.let { statsMap[it] }
    if (pair == null) return WEBRTC_MEDIA_TRAFFIC_PATH_DIRECT
    val localCandidateId = pair.stringTrafficMember("localCandidateId")
        ?: pair.stringTrafficMember("googLocalCandidateId")
    val remoteCandidateId = pair.stringTrafficMember("remoteCandidateId")
        ?: pair.stringTrafficMember("googRemoteCandidateId")
    val candidates = listOfNotNull(
        localCandidateId?.let { statsMap[it] },
        remoteCandidateId?.let { statsMap[it] },
    )
    val usesTurn = candidates.any { candidate ->
        candidate.stringTrafficMember("candidateType")
            ?.equals("relay", ignoreCase = true) == true ||
            candidate.stringTrafficMember("type")
                ?.equals("relay", ignoreCase = true) == true
    }
    return if (usesTurn) {
        WEBRTC_MEDIA_TRAFFIC_PATH_TURN
    } else {
        WEBRTC_MEDIA_TRAFFIC_PATH_DIRECT
    }
}

/// 批次生成器：只做「本次 - 上次」差值与回退对齐，线程外由调用方串行化。
internal class WebrtcMediaTrafficBatcher(
    private val nowUtcMillis: () -> Long = { System.currentTimeMillis() },
    private val newReportId: () -> String = ::newMediaTrafficReportId,
    private val sessionId: String? = null,
) {
    private var lastReceivedBytes: Long? = null
    private var lastSentBytes: Long? = null

    /// 首次快照只建基线；之后每次新增字节生成一批（新的 UUID v7）。
    fun onSnapshot(snapshot: WebrtcMediaTrafficSnapshot): List<MediaTrafficBatch> {
        val received = snapshot.receivedBytes.coerceAtLeast(0L)
        val sent = snapshot.sentBytes.coerceAtLeast(0L)
        val previousReceived = lastReceivedBytes
        val previousSent = lastSentBytes
        if (previousReceived == null || previousSent == null) {
            lastReceivedBytes = received
            lastSentBytes = sent
            return emptyList()
        }
        var deltaReceived = 0L
        if (received >= previousReceived) {
            deltaReceived = received - previousReceived
            lastReceivedBytes = received
        } else {
            // 统计对象重建/重置：本次差值按 0，基线对齐到新计数，避免永久丢数。
            lastReceivedBytes = received
        }
        var deltaSent = 0L
        if (sent >= previousSent) {
            deltaSent = sent - previousSent
            lastSentBytes = sent
        } else {
            lastSentBytes = sent
        }
        if (deltaReceived <= 0L && deltaSent <= 0L) return emptyList()
        val now = nowUtcMillis()
        return listOf(
            MediaTrafficBatch(
                reportId = newReportId(),
                sessionId = sessionId,
                path = snapshot.path,
                receivedBytes = deltaReceived,
                sentBytes = deltaSent,
                date = formatMediaTrafficUtcDate(now),
                createdAtUtcMillis = now,
            ),
        )
    }
}

/// WebRTC 媒体流量统计组件（直播 / 点播共用）。
///
/// 采样与 HTTP 上报都在独立后台线程执行，不阻塞播放；会话退出前由
/// [flushFinalAndStop] 补发最后一次快照。relay 会话由调用方在 TrafficReport=client
/// 时创建本组件，并传 [pathOverride] = turn，保证上报进入平台转发口径。
internal class WebrtcMediaTrafficTracker(
    private val baseUrl: String,
    private val request: PlaybackRequest,
    private val tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
    private val logTag: String,
    private val collectSnapshot: (onResult: (WebrtcMediaTrafficSnapshot?) -> Unit) -> Unit,
    private val sessionId: String? = null,
    private val pathOverride: String? = null,
    private val nowUtcMillis: () -> Long = { System.currentTimeMillis() },
    private val newReportId: () -> String = ::newMediaTrafficReportId,
) {
    private val batcher = WebrtcMediaTrafficBatcher(nowUtcMillis, newReportId, sessionId)
    private val sampleExecutor: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "webrtc-media-traffic-sample").apply { isDaemon = true }
        }
    private val reportExecutor: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "webrtc-media-traffic-report").apply { isDaemon = true }
        }
    private val reportLock = Any()
    private val pendingReports = ArrayDeque<MediaTrafficBatch>()
    private var reportDrainScheduled = false
    private val stopped = AtomicBoolean(false)
    @Volatile
    private var finalFlushDone = false
    private var baselineRetryCount = 0
    private var sampleSequence = 0L
    private val logPrefix: String = "license=${maskSecretForTrafficLog(request.license)}"

    /// 媒体停滞回调：收到字节数连续 [MEDIA_STALL_TIMEOUT_MS] 没变化时触发一次。
    /// p2p（direct）路径在移动网络下会"静默断流"：ICE 仍显示 connected，但不再收包，
    /// App 侧只能靠这个看门狗发现并重连（真机 11-02 18:10 实测）。
    @Volatile
    var onMediaStall: ((idleMs: Long) -> Unit)? = null
    private var lastReceivedBytes = -1L
    private var lastProgressAt = 0L
    private var stallReported = false

    /// 开始 5 秒周期采样；连接建立后的首次快照另由 [onWebRtcConnected] 触发。
    fun start() {
        if (stopped.get()) return
        sampleExecutor.scheduleWithFixedDelay(
            { runPeriodicSample() },
            TRAFFIC_SAMPLE_INTERVAL_MS,
            TRAFFIC_SAMPLE_INTERVAL_MS,
            TimeUnit.MILLISECONDS,
        )
    }

    /// ICE 建连成功：立刻取一次快照建立基线，让短会话也能完整计量。
    fun onWebRtcConnected() {
        if (stopped.get()) return
        sampleExecutor.execute {
            if (stopped.get()) return@execute
            takeSnapshot(isBaselineAttempt = true)
        }
    }

    /// 会话停止前补发最后一次快照；最多等待 [waitMs] 让 getStats 回调返回，
    /// 之后交由上报线程异步发送。调用方通常是原生桥所在线程（PC 仍存活），
    /// 这里同步取完快照再返回，避免停止流程随后销毁 PeerConnection 丢数。
    fun flushFinalAndStop(waitMs: Long = TRAFFIC_FINAL_FLUSH_DEFAULT_WAIT_MS) {
        if (!stopped.compareAndSet(false, true)) return
        val snapshot = takeSnapshotSync(waitMs)
        if (snapshot != null) {
            synchronized(this) {
                enqueueBatches(batcher.onSnapshot(snapshotWithReportPath(snapshot)))
            }
        }
        sampleExecutor.shutdown()
        finalFlushDone = true
        // 队列清空且没有定时重试后再结束上报线程；避免与最后一次入队竞态。
        reportExecutor.execute {
            synchronized(reportLock) {
                if (!reportDrainScheduled && pendingReports.isEmpty()) {
                    reportExecutor.shutdown()
                }
            }
        }
        logTraffic(
            "tracker stopped finalSnapshot=${snapshot != null} " +
                "pendingReports=${pendingReports.size}",
        )
    }

    private fun runPeriodicSample() {
        if (stopped.get()) return
        takeSnapshot(isBaselineAttempt = false)
    }

    /// 收到字节数长时间不涨 -> 判定静默断流，回调一次让上层重连。
    private fun checkMediaStall(receivedBytes: Long) {
        if (receivedBytes <= 0L) return
        val now = android.os.SystemClock.elapsedRealtime()
        if (receivedBytes != lastReceivedBytes) {
            lastReceivedBytes = receivedBytes
            lastProgressAt = now
            stallReported = false
            return
        }
        if (!stallReported && lastProgressAt != 0L &&
            now - lastProgressAt >= MEDIA_STALL_TIMEOUT_MS
        ) {
            stallReported = true
            onMediaStall?.invoke(now - lastProgressAt)
        }
    }

    private fun takeSnapshot(isBaselineAttempt: Boolean) {
        val sequence = ++sampleSequence
        collectSnapshot { snapshot ->
            if (stopped.get()) return@collectSnapshot
            if (snapshot == null) {
                if (isBaselineAttempt) scheduleBaselineRetry(sequence)
                return@collectSnapshot
            }
            logTraffic(
                "snapshot source=${snapshot.source} path=${snapshot.path} " +
                    "receivedBytes=${snapshot.receivedBytes} sentBytes=${snapshot.sentBytes}",
            )
            checkMediaStall(snapshot.receivedBytes)
            synchronized(this) {
                if (!stopped.get()) {
                    enqueueBatches(batcher.onSnapshot(snapshotWithReportPath(snapshot)))
                }
            }
        }
    }

    /// relay 会话上报时把候选路径覆盖为平台转发（turn）；p2p 保持真实候选路径。
    private fun snapshotWithReportPath(snapshot: WebrtcMediaTrafficSnapshot): WebrtcMediaTrafficSnapshot {
        val overridePath = pathOverride
        if (overridePath.isNullOrBlank() || overridePath == snapshot.path) return snapshot
        return snapshot.copy(path = overridePath)
    }

    /// 建连后的基线采样如果暂时取不到统计（统计尚未生成），短间隔重试几次。
    private fun scheduleBaselineRetry(sequence: Long) {
        if (stopped.get()) return
        synchronized(this) {
            if (stopped.get()) return
            if (baselineRetryCount >= TRAFFIC_CONNECTED_BASELINE_RETRY_COUNT) return
            baselineRetryCount += 1
            sampleExecutor.schedule(
                {
                    if (!stopped.get() && sequence == sampleSequence) {
                        takeSnapshot(isBaselineAttempt = true)
                    }
                },
                TRAFFIC_CONNECTED_BASELINE_RETRY_DELAY_MS,
                TimeUnit.MILLISECONDS,
            )
        }
    }

    private fun takeSnapshotSync(waitMs: Long): WebrtcMediaTrafficSnapshot? {
        val latch = CountDownLatch(1)
        var result: WebrtcMediaTrafficSnapshot? = null
        collectSnapshot { snapshot ->
            result = snapshot
            latch.countDown()
        }
        if (!latch.await(waitMs, TimeUnit.MILLISECONDS)) {
            logTraffic("final snapshot timed out after ${waitMs}ms")
            return null
        }
        return result
    }

    private fun enqueueBatches(batches: List<MediaTrafficBatch>) {
        if (batches.isEmpty()) return
        synchronized(reportLock) {
            batches.forEach { batch ->
                pendingReports.addLast(batch)
                logTraffic(
                    "batch queued reportId=${maskSecretForTrafficLog(batch.reportId)} " +
                        "path=${batch.path} receivedBytes=${batch.receivedBytes} " +
                        "sentBytes=${batch.sentBytes} date=${batch.date}",
                )
            }
        }
        scheduleReportDrain(0L)
    }

    private fun scheduleReportDrain(delayMs: Long) {
        synchronized(reportLock) {
            if (reportDrainScheduled) return
            reportDrainScheduled = true
        }
        reportExecutor.schedule(
            {
                synchronized(reportLock) {
                    reportDrainScheduled = false
                }
                drainPendingReports()
            },
            delayMs,
            TimeUnit.MILLISECONDS,
        )
    }

    private fun drainPendingReports() {
        while (true) {
            val batch = synchronized(reportLock) { pendingReports.pollFirst() }
                ?: break
            if (sendReport(batch)) {
                logTraffic(
                    "report accepted reportId=${maskSecretForTrafficLog(batch.reportId)} " +
                        "path=${batch.path} receivedBytes=${batch.receivedBytes} " +
                        "sentBytes=${batch.sentBytes} attempts=${batch.attempts + 1}",
                )
                continue
            }
            batch.attempts += 1
            if (batch.attempts >= TRAFFIC_REPORT_MAX_ATTEMPTS) {
                logTraffic(
                    "report dropped after ${batch.attempts} attempts " +
                        "reportId=${maskSecretForTrafficLog(batch.reportId)} " +
                        "receivedBytes=${batch.receivedBytes} sentBytes=${batch.sentBytes}",
                )
                continue
            }
            val backoffShift = (batch.attempts - 1).coerceIn(0, 2)
            val delayMs = (TRAFFIC_REPORT_RETRY_BASE_MS shl backoffShift)
                .coerceAtMost(TRAFFIC_REPORT_MAX_RETRY_DELAY_MS)
            synchronized(reportLock) {
                pendingReports.addFirst(batch)
            }
            logTraffic(
                "report retry in ${delayMs}ms attempts=${batch.attempts} " +
                    "reportId=${maskSecretForTrafficLog(batch.reportId)}",
            )
            scheduleReportDrain(delayMs)
            return
        }
        // final flush 已入队且队列清空、不再有定时任务：结束上报线程。
        if (finalFlushDone) {
            reportExecutor.shutdown()
        }
    }

    /// POST /coalballpet/device/media/webrtc/traffic/report。
    /// 设备 access token 与 /coalballpet/device/media/webrtc/start 同一来源。
    private fun sendReport(batch: MediaTrafficBatch): Boolean {
        var connection: HttpURLConnection? = null
        return try {
            val accessToken = tokenProvider(baseUrl, request)
            val url = URL(
                coalballpetGatewayUrl(baseUrl, "/device/media/webrtc/traffic/report"),
            )
            connection = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = TRAFFIC_REPORT_CONNECT_TIMEOUT_MS
                readTimeout = TRAFFIC_REPORT_READ_TIMEOUT_MS
                requestMethod = "POST"
                doInput = true
                doOutput = true
                setRequestProperty("Authorization", "Bearer $accessToken")
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Content-Type", "application/json")
            }
            val body = JSONObject(
                mapOf(
                    "License" to request.license,
                    "ReportID" to batch.reportId,
                    "SessionID" to (batch.sessionId ?: ""),
                    "Path" to batch.path,
                    "ReceivedBytes" to batch.receivedBytes,
                    "SentBytes" to batch.sentBytes,
                    "Date" to batch.date,
                ),
            )
            val requestBytes = body.toString().toByteArray(StandardCharsets.UTF_8)
            connection.setFixedLengthStreamingMode(requestBytes.size)
            logTraffic(
                "HTTP traffic report begin reportId=${maskSecretForTrafficLog(batch.reportId)}",
            )
            connection.outputStream.use { output -> output.write(requestBytes) }
            val responseCode = connection.responseCode
            val responseStream = if (responseCode in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream ?: connection.inputStream
            }
            val responseText = responseStream.bufferedReader().use { it.readText() }
            val code = if (responseCode == 200) {
                runCatching { JSONObject(responseText).optInt("Code", -1) }.getOrDefault(-1)
            } else {
                -1
            }
            logTraffic(
                "HTTP traffic report response statusCode=$responseCode code=$code " +
                    "bodyLength=${responseText.length}",
            )
            responseCode == 200 && code == 0
        } catch (error: Throwable) {
            logTraffic(
                "HTTP traffic report failed " +
                    "error=${error.message ?: error::class.java.simpleName}",
            )
            false
        } finally {
            connection?.disconnect()
        }
    }

    private fun logTraffic(message: String) {
        android.util.Log.i(logTag, "$logPrefix $message")
    }
}

private fun maskSecretForTrafficLog(value: String?): String {
    val secret = value.orEmpty()
    if (secret.isBlank()) return "<empty>"
    if (secret.length <= 8) return "***${secret.takeLast(1)}"
    return "${secret.take(4)}***${secret.takeLast(4)}"
}

private fun String?.isMediaTrafficType(expected: String): Boolean {
    val type = this?.lowercase(Locale.US).orEmpty()
    return type == expected || type == "goog$expected"
}

private fun RTCStats.stringTrafficMember(key: String): String? {
    return getMembers()[key]?.toString()?.takeIf { it.isNotBlank() }
}

private fun RTCStats.longTrafficMember(key: String): Long? {
    return when (val value = getMembers()[key]) {
        is Number -> value.toLong()
        is String -> value.toLongOrNull()
        else -> null
    }
}

private fun RTCStats.booleanTrafficMember(key: String): Boolean? {
    return when (val value = getMembers()[key]) {
        is Boolean -> value
        is Number -> value.toInt() != 0
        is String -> when (value.lowercase(Locale.US)) {
            "true", "1", "yes" -> true
            "false", "0", "no" -> false
            else -> null
        }
        else -> null
    }
}
