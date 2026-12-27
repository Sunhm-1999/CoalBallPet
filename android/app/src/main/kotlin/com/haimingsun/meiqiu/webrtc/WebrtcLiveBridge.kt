package com.haimingsun.meiqiu.webrtc

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.SurfaceTexture
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.view.TextureView
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.platform.PlatformViewRegistry
import org.webrtc.AudioSource
import org.webrtc.AudioTrack
import org.webrtc.DataChannel
import org.webrtc.DefaultVideoDecoderFactory
import org.webrtc.DefaultVideoEncoderFactory
import org.webrtc.EglBase
import org.webrtc.GlRectDrawer
import org.webrtc.IceCandidate
import org.webrtc.MediaConstraints
import org.webrtc.MediaStream
import org.webrtc.MediaStreamTrack
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RTCStatsReport
import org.webrtc.RendererCommon
import org.webrtc.RtpReceiver
import org.webrtc.RtpTransceiver
import org.webrtc.SdpObserver
import org.webrtc.SessionDescription
import org.webrtc.SurfaceEglRenderer
import org.webrtc.VideoFrame
import org.webrtc.VideoSink
import org.webrtc.VideoTrack
import org.webrtc.audio.JavaAudioDeviceModule
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URL
import java.nio.ByteBuffer
import java.nio.charset.StandardCharsets
import java.util.Locale
import java.util.UUID
import java.util.ArrayDeque
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLSocketFactory

private const val NATIVE_LOG_TAG = "WebRtcLiveNative"

internal const val COALBALLPET_API_PATH_PREFIX = "/coalballpet"

/// 给设备网关 HTTP 接口补上 `/coalballpet` 前缀。
///
/// `baseUrl` 只含网关域名（与 Dart `gatewayBaseUrl` 同源），不要在这里写死 host；
/// 已带前缀时保持幂等，避免拼出 `/coalballpet/coalballpet/...`。
internal fun coalballpetGatewayUrl(baseUrl: String, path: String): String {
    val normalizedBase = baseUrl.trimEnd('/')
    val normalizedPath = if (path.startsWith("/")) path else "/$path"
    val prefixedPath = when {
        normalizedPath == COALBALLPET_API_PATH_PREFIX -> normalizedPath
        normalizedPath.startsWith("$COALBALLPET_API_PATH_PREFIX/") -> normalizedPath
        else -> "$COALBALLPET_API_PATH_PREFIX$normalizedPath"
    }
    return normalizedBase + prefixedPath
}
private const val DEFAULT_VIDEO_CODEC = "H264"
private val SUPPORTED_VIDEO_CODECS = listOf("H264", "H265")
// 对讲需要 App 上行音频，因此在 PCMA/PCMU 之外额外协商 OPUS（设备对讲 AudioDecoder 常用）。
// AAC 由固件声明时不在 offer 中提供，见 applyTalkEnabled 的说明。
private val SUPPORTED_AUDIO_CODECS = listOf("PCMA", "PCMU", "OPUS")
private const val TALK_CODEC_PCMA = "G711A"
private const val TALK_CODEC_PCMU = "G711U"
private const val TALK_CODEC_OPUS = "OPUS"
private const val TALK_CODEC_AAC = "AAC"
private const val TALK_HEARTBEAT_INTERVAL_MS = 30_000L
private const val TALK_PING_MESSAGE_ID_PREFIX = "sig-ping"
private const val DEFAULT_VIDEO_WIDTH = 1280
private const val DEFAULT_VIDEO_HEIGHT = 720
private const val DEFAULT_VIDEO_FPS = 30
private const val DEFAULT_VIDEO_BITRATE_KBPS = 2000
private const val DEFAULT_VIDEO_CLOCK_RATE = 90000
private const val DEFAULT_VIDEO_FMTP =
    "profile-level-id=42e01f;packetization-mode=1;level-asymmetry-allowed=1"
private const val DEFAULT_H265_FMTP =
    "profile-space=0;profile-id=1;tier-flag=0;level-id=120;tx-mode=SRST"
private const val DEFAULT_AUDIO_ENABLED = true
private const val DEFAULT_AUDIO_CODEC = "G711A"
private const val DEFAULT_AUDIO_PAYLOAD_TYPE = 8
private const val DEFAULT_AUDIO_CLOCK_RATE = 8000
private const val DEFAULT_AUDIO_CHANNELS = 1
private const val DEFAULT_AUDIO_BITS_PER_SAMPLE = 16
private const val WEBRTC_ROLE = "app/device-viewer"
private const val START_WEBRTC_READ_TIMEOUT_BUFFER_MS = 5000
private const val ICE_CHECKING_TIMEOUT_MS = 10_000L
private const val TALK_READY_WAIT_TIMEOUT_MS = 10_000L
private const val TALK_AUDIO_RESTART_DELAY_MS = 150L
private const val DEVICE_ACCESS_TOKEN_SCOPE = "device/all"
private const val DEVICE_ACCESS_TOKEN_TIMEOUT_MS = 10_000

class WebrtcLiveBridge(
    private val applicationContext: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private val mainHandler: Handler by lazy { Handler(Looper.getMainLooper()) }
    private val nextPlayerId = AtomicInteger(1)
    private val players = ConcurrentHashMap<Int, NativeWebRtcPlayer>()
    private val deviceAccessTokenProvider = DeviceAccessTokenProvider()
    private var eventSink: EventChannel.EventSink? = null
    private var activity: Activity? = null
    private var pendingTalkPermission: PendingTalkPermission? = null
    private var pendingStartPermission: PendingStartPermission? = null

    fun register(
        binaryMessenger: BinaryMessenger,
        platformViewRegistry: PlatformViewRegistry,
    ) {
        val method = MethodChannel(binaryMessenger, METHOD_CHANNEL)
        method.setMethodCallHandler(this)
        methodChannel = method

        val event = EventChannel(binaryMessenger, EVENT_CHANNEL)
        event.setStreamHandler(this)
        eventChannel = event

        platformViewRegistry.registerViewFactory(
            VIEW_TYPE,
            WebRtcLiveViewFactory(applicationContext, players),
        )
    }

    fun onAttachedToActivity(activity: Activity) {
        this.activity = activity
    }

    fun onDetachedFromActivity() {
        activity = null
        pendingTalkPermission?.result?.error(
            "MIC_PERMISSION_CANCELLED",
            "Activity detached before microphone permission was granted.",
            null,
        )
        pendingTalkPermission = null
        // 直播起流不依赖权限结果：Activity 分离时直接继续起流，避免 Dart 侧等待悬挂。
        pendingStartPermission?.let { pending ->
            pendingStartPermission = null
            startPlaybackInternal(pending.player, pending.config, pending.request, pending.result)
        }
    }

    fun onTalkPermissionResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != MICROPHONE_PERMISSION_REQUEST) {
            return false
        }
        val pendingStart = pendingStartPermission
        if (pendingStart != null) {
            pendingStartPermission = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                Log.w(
                    NATIVE_LOG_TAG,
                    "RECORD_AUDIO denied before startPlayback; continuing without mic.",
                )
            }
            startPlaybackInternal(
                pendingStart.player,
                pendingStart.config,
                pendingStart.request,
                pendingStart.result,
            )
            return true
        }
        val pending = pendingTalkPermission ?: return true
        pendingTalkPermission = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            pending.player.requestTalk(pending.enabled) { talkResult ->
                completeTalkResult(pending.result, talkResult)
            }
        } else {
            pending.result.error(
                "MIC_PERMISSION_DENIED",
                "Microphone permission is required for talkback.",
                null,
            )
        }
        return true
    }

    fun dispose() {
        pendingStartPermission = null
        pendingTalkPermission = null
        players.values.forEach { it.dispose() }
        players.clear()
        deviceAccessTokenProvider.shutdown()
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> result.success(null)
            "createPlayer" -> createPlayer(result)
            "prefetchDeviceAccessToken" -> {
                // 首帧慢的 7s 里有相当一部分发生在 native StartWebRTC 之前：
                // 设备访问 token 是同步 HTTP。设备页一拿到设备就先预取，点进
                // 直播时直接命中 DeviceAccessTokenProvider 的缓存。
                val baseUrl = call.argument<String>("baseUrl")
                val request = parsePlaybackRequest(
                    call.argument<Map<String, Any?>>("request"),
                )
                if (baseUrl.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "baseUrl is required.", null)
                    return
                }
                Thread {
                    runCatching {
                        deviceAccessTokenProvider.call(baseUrl, request)
                    }.onFailure { error ->
                        Log.w(
                            NATIVE_LOG_TAG,
                            "DeviceAccessToken prefetch failed: ${error.message}",
                        )
                    }
                }.apply { isDaemon = true }.start()
                result.success(null)
            }
            "startPlayback" -> playerCall(call, result) { player ->
                val config = parsePlaybackConfig(call.argument<Map<String, Any?>>("config"))
                val request = parsePlaybackRequest(call.argument<Map<String, Any?>>("request"))
                ensureMicrophoneBeforeStart(player, config, request, result)
            }
            "stop" -> playerCall(call, result) { player ->
                player.stop()
                result.success(null)
            }
            "dispose" -> {
                val playerId = call.playerId()
                if (playerId != null) {
                    players.remove(playerId)?.let { player ->
                        pendingStartPermission?.let { pending ->
                            if (pending.player === player) {
                                pendingStartPermission = null
                                // 播放器已释放：直接完成起流结果，避免 Dart 侧等待悬挂。
                                pending.result.success(null)
                            }
                        }
                        player.dispose()
                    }
                }
                result.success(null)
            }
            "captureSnapshot" -> {
                val playerId = call.playerId()
                val player = playerId?.let { players[it] }
                if (player == null) {
                    result.error("PLAYER_NOT_FOUND", "Player $playerId was not created.", null)
                    return
                }
                player.captureSnapshot { bytes ->
                    postToMainThread {
                        if (bytes != null) {
                            result.success(bytes)
                        } else {
                            result.error("NO_FRAME", "No renderable camera frame available.", null)
                        }
                    }
                }
            }
            "setMuted" -> playerCall(call, result) { player ->
                player.muted = call.argument<Boolean>("muted") ?: false
                result.success(null)
            }
            "setSpeakerEnabled" -> playerCall(call, result) { player ->
                player.speakerEnabled = call.argument<Boolean>("enabled") ?: true
                result.success(null)
            }
            "setTalkEnabled" -> playerCall(call, result) { player ->
                val enabled = call.argument<Boolean>("enabled") ?: false
                setTalkEnabled(player, enabled, result)
            }
            "switchStream" -> playerCall(call, result) { player ->
                player.streamId = call.argument<Int>("streamId") ?: player.streamId
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun createPlayer(result: MethodChannel.Result) {
        val playerId = nextPlayerId.getAndIncrement()
        players[playerId] = NativeWebRtcPlayer(applicationContext, playerId) { event ->
            postToMainThread {
                eventSink?.success(event)
            }
        }
        result.success(playerId)
    }

    /// 建链前先确保麦克风权限：WebRTC 在连接建立时会自动启动录音（即使对讲未开启），
    /// 无权限会导致 AudioRecord 创建失败并卡死录音状态机。权限被拒绝不阻塞直播起流。
    private fun ensureMicrophoneBeforeStart(
        player: NativeWebRtcPlayer,
        config: PlaybackConfig,
        request: PlaybackRequest,
        result: MethodChannel.Result,
    ) {
        if (hasMicrophonePermission()) {
            startPlaybackInternal(player, config, request, result)
            return
        }
        val currentActivity = activity
        if (currentActivity == null || pendingStartPermission != null) {
            // 无 Activity 或已有权限请求在途：不等待，直接起流。
            startPlaybackInternal(player, config, request, result)
            return
        }
        pendingStartPermission = PendingStartPermission(player, config, request, result)
        Log.i(NATIVE_LOG_TAG, "requesting RECORD_AUDIO before startPlayback")
        currentActivity.requestPermissions(
            arrayOf(Manifest.permission.RECORD_AUDIO),
            MICROPHONE_PERMISSION_REQUEST,
        )
    }

    private fun startPlaybackInternal(
        player: NativeWebRtcPlayer,
        config: PlaybackConfig,
        request: PlaybackRequest,
        result: MethodChannel.Result,
    ) {
        player.startPlayback(config, request) { baseUrl, playbackRequest ->
            deviceAccessTokenProvider.call(baseUrl, playbackRequest)
        }
        result.success(null)
    }

    private fun playerCall(
        call: MethodCall,
        result: MethodChannel.Result,
        block: (NativeWebRtcPlayer) -> Unit,
    ) {
        val playerId = call.playerId()
        if (playerId == null) {
            result.error("INVALID_ARGUMENT", "playerId is required.", null)
            return
        }
        val player = players[playerId]
        if (player == null) {
            result.error("PLAYER_NOT_FOUND", "Player $playerId was not created.", null)
            return
        }
        try {
            block(player)
        } catch (t: Throwable) {
            result.error(
                "NATIVE_WEBRTC_ERROR",
                t.message ?: "Unexpected native WebRTC failure.",
                Log.getStackTraceString(t),
            )
        }
    }

    private fun postToMainThread(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    private fun setTalkEnabled(
        player: NativeWebRtcPlayer,
        enabled: Boolean,
        result: MethodChannel.Result,
    ) {
        if (!enabled || hasMicrophonePermission()) {
            player.requestTalk(enabled) { talkResult ->
                completeTalkResult(result, talkResult)
            }
            return
        }
        val currentActivity = activity
        if (currentActivity == null) {
            result.error(
                "MIC_PERMISSION_REQUIRED",
                "Microphone permission is required for talkback.",
                null,
            )
            return
        }
        if (pendingTalkPermission != null || pendingStartPermission != null) {
            result.error(
                "MIC_PERMISSION_PENDING",
                "A microphone permission request is already pending.",
                null,
            )
            return
        }
        pendingTalkPermission = PendingTalkPermission(player, enabled, result)
        currentActivity.requestPermissions(
            arrayOf(Manifest.permission.RECORD_AUDIO),
            MICROPHONE_PERMISSION_REQUEST,
        )
    }

    private fun completeTalkResult(
        result: MethodChannel.Result,
        talkResult: TalkSignalResult,
    ) {
        when (talkResult) {
            is TalkSignalResult.Success -> result.success(null)
            is TalkSignalResult.Failure -> {
                Log.w(
                    NATIVE_LOG_TAG,
                    "talk result failure code=${talkResult.code}",
                )
                result.error(talkResult.code, talkResult.message, null)
            }
        }
    }

    private fun hasMicrophonePermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            applicationContext.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun MethodCall.playerId(): Int? = argument<Int>("playerId")

    private companion object {
        const val METHOD_CHANNEL = "webrtc_live_player/method"
        const val EVENT_CHANNEL = "webrtc_live_player/events"
        const val VIEW_TYPE = "webrtc_live_player/view"
        const val MICROPHONE_PERMISSION_REQUEST = 7142
    }
}

/// 直播/点播共用的通道配置解析（基础工具，不属于任何一条业务链路）。
internal fun parseIceServers(raw: List<*>?): List<IceServerConfig> {
    if (raw.isNullOrEmpty()) return emptyList()
    return raw.mapNotNull { entry ->
        val map = entry as? Map<*, *> ?: return@mapNotNull null
        val urls = when (val value = map["urls"]) {
            is List<*> -> value.mapNotNull { it?.toString() }.filter { it.isNotBlank() }
            is String -> listOf(value).filter { it.isNotBlank() }
            else -> emptyList()
        }
        if (urls.isEmpty()) return@mapNotNull null
        IceServerConfig(
            urls = urls,
            credential = map["credential"]?.toString()?.takeIf { it.isNotBlank() },
        )
    }
}

internal fun parsePlaybackConfig(raw: Map<String, Any?>?): PlaybackConfig {
    val map = raw ?: emptyMap()
    val baseUrl = map["baseUrl"]?.toString()?.takeIf { it.isNotBlank() }
        ?: throw IllegalArgumentException("config.baseUrl is required.")
    val iceServersRaw = map["iceServers"] as? List<*>
    return PlaybackConfig(
        baseUrl = baseUrl,
        mqttClientId = map["mqttClientId"]?.toString()?.takeIf { it.isNotBlank() },
        mqttUsername = map["mqttUsername"]?.toString()?.takeIf { it.isNotBlank() },
        mqttPassword = map["mqttPassword"]?.toString()?.takeIf { it.isNotBlank() },
        iceServers = parseIceServers(iceServersRaw),
        connectTimeoutMs = (map["connectTimeoutMs"] as? Number)?.toInt() ?: 10000,
        signalingTimeoutMs = (map["signalingTimeoutMs"] as? Number)?.toInt() ?: 10000,
        enableLog = map["enableLog"] as? Boolean ?: false,
    )
}

/// App 未下发用户级信令 MQTT 账号：单独成类型，失败事件据此上报专用错误码。
///
/// 与「网络/信令超时」区分开，便于 Dart 侧给出本地化文案、也便于日志检索。
internal class SignalingMqttCredentialsMissingException(
    message: String,
) : IllegalStateException(message)

/// 失败事件的 code：账号缺失用专用码，其余沿用调用方的业务失败码。
internal fun signalingFailureCode(error: Throwable, fallbackCode: String): String {
    return if (error is SignalingMqttCredentialsMissingException) {
        "MQTT_CREDENTIALS_MISSING"
    } else {
        fallbackCode
    }
}

/// 校验 App 下发的用户级信令 MQTT 凭据，缺一即失败。
///
/// 2026-11-20 起**不再有兜底账号**（历史写死的测试账号已从代码删除）：拿不到
/// `mqttUsername/mqttPassword` 就直接在运行日志里打 error 并中止本次建流，避免
/// 用一个不可用账号静默重试、最后只在信令超时里表现成「不起流」而无法定位。
internal fun requireSignalingMqttCredentials(
    config: PlaybackConfig,
    logTag: String,
    playerId: Int,
): Pair<String, String> {
    val username = config.mqttUsername
    val password = config.mqttPassword
    if (!username.isNullOrBlank() && !password.isNullOrBlank()) {
        return username to password
    }
    val missing = buildList {
        if (username.isNullOrBlank()) add("mqttUsername")
        if (password.isNullOrBlank()) add("mqttPassword")
    }.joinToString(",")
    Log.e(
        logTag,
        "playerId=$playerId signaling MQTT credentials missing fields=$missing: " +
            "app did not provide realtime mqtt_config credentials, session aborted",
    )
    throw SignalingMqttCredentialsMissingException(
        "Signaling MQTT credentials are missing ($missing): " +
            "app did not provide realtime mqtt_config credentials.",
    )
}

internal fun parsePlaybackRequest(raw: Map<String, Any?>?): PlaybackRequest {
    val map = raw ?: emptyMap()
    fun readString(key: String): String {
        return map[key]?.toString()?.takeIf { it.isNotBlank() }
            ?: throw IllegalArgumentException("request.$key is required.")
    }
    fun readInt(key: String, defaultValue: Int = 0): Int {
        val value = map[key]
        return when (value) {
            is Number -> value.toInt()
            is String -> value.toIntOrNull() ?: defaultValue
            else -> defaultValue
        }
    }
    return PlaybackRequest(
        companyId = readString("companyId"),
        productId = readString("productId"),
        license = readString("license"),
        userId = readString("userId"),
        camId = readInt("camId"),
        streamId = readInt("streamId"),
        audio = map["audio"] as? Boolean ?: true,
        timeoutMs = readInt("timeoutMs", 10000),
        // 可选：仅分享/多观众场景传 "relay"；老版本不传该字段走 p2p 直连。
        mode = map["mode"]?.toString()?.takeIf { it.isNotBlank() },
    )
}

private data class PendingTalkPermission(
    val player: NativeWebRtcPlayer,
    val enabled: Boolean,
    val result: MethodChannel.Result,
)

/// 起流前等待麦克风权限授权的暂存项；授权后继续 startPlayback。
private data class PendingStartPermission(
    val player: NativeWebRtcPlayer,
    val config: PlaybackConfig,
    val request: PlaybackRequest,
    val result: MethodChannel.Result,
)

internal data class IceServerConfig(
    val urls: List<String>,
    val credential: String?,
) {
    fun toJson(): Map<String, Any?> = buildMap {
        put("urls", urls)
        put("credential", credential)
    }
}

internal data class StartWebRtcMedia(
    private val raw: JSONObject,
) {
    fun videoCodec(): String? = nestedString("Video", "Codec")
    fun videoFmtp(): String? = nestedString("Video", "Fmtp")
    fun videoClockRate(): Int? = nestedInt("Video", "ClockRate")
    fun videoWidth(): Int? = nestedInt("Video", "Width")
    fun videoHeight(): Int? = nestedInt("Video", "Height")
    fun videoFps(): Int? = nestedInt("Video", "FPS")
    fun videoBitrateKbps(): Int? = nestedInt("Video", "BitrateKbps")
    fun audioEnabled(): Boolean? = nestedBoolean("Audio", "Enabled")
    fun audioCodec(): String? = nestedString("Audio", "Codec")
    fun audioPayloadType(): Int? = nestedInt("Audio", "PayloadType")
    fun audioClockRate(): Int? = nestedInt("Audio", "ClockRate")
    fun audioChannels(): Int? = nestedInt("Audio", "Channels")
    fun audioBitsPerSample(): Int? = nestedInt("Audio", "BitsPerSample")

    fun toJson(): Map<String, Any?> = buildMap {
        put(
            "Video",
            buildMap<String, Any?> {
                put("Codec", videoCodec())
                put("Width", videoWidth())
                put("Height", videoHeight())
                put("FPS", videoFps())
                put("BitrateKbps", videoBitrateKbps())
                put("ClockRate", videoClockRate())
                put("Fmtp", videoFmtp())
            },
        )
        put(
            "Audio",
            buildMap<String, Any?> {
                put("Enabled", audioEnabled())
                put("Codec", audioCodec())
                put("PayloadType", audioPayloadType())
                put("ClockRate", audioClockRate())
                put("Channels", audioChannels())
                put("BitsPerSample", audioBitsPerSample())
            },
        )
    }

    private fun nestedString(parentKey: String, childKey: String): String? {
        return nestedValue(parentKey, childKey)?.toString()?.takeIf { it.isNotBlank() }
    }

    private fun nestedInt(parentKey: String, childKey: String): Int? {
        return when (val value = nestedValue(parentKey, childKey)) {
            is Number -> value.toInt()
            is String -> value.toIntOrNull()
            else -> null
        }
    }

    private fun nestedBoolean(parentKey: String, childKey: String): Boolean? {
        return when (val value = nestedValue(parentKey, childKey)) {
            is Boolean -> value
            is Number -> value.toInt() != 0
            is String -> value.equals("true", ignoreCase = true)
            else -> null
        }
    }

    private fun nestedValue(parentKey: String, childKey: String): Any? {
        val parent = raw.optJSONObject(parentKey)
            ?: raw.optJSONObject(parentKey.lowercase(Locale.US))
            ?: raw.optJSONObject(parentKey.uppercase(Locale.US))
            ?: return null
        if (!parent.has(childKey) || parent.isNull(childKey)) {
            return null
        }
        return parent.opt(childKey)
    }
}

internal data class PlaybackConfig(
    val baseUrl: String,
    val mqttClientId: String?,
    /// 信令 MQTT 账号：App 启动时下发的用户级凭据（与项圈实时会话同一套）；
    /// 为空表示 App 未下发，原生直接失败并打 error 日志（没有兜底账号）。
    val mqttUsername: String?,
    val mqttPassword: String?,
    val iceServers: List<IceServerConfig>,
    val connectTimeoutMs: Int,
    val signalingTimeoutMs: Int,
    val enableLog: Boolean,
)

internal data class PlaybackRequest(
    val companyId: String,
    val productId: String,
    val license: String,
    val userId: String,
    val camId: Int,
    val streamId: Int,
    val audio: Boolean,
    val timeoutMs: Int,
    val mode: String? = null,
)

/// 设备访问 token 提供者：原生侧换取 Bearer token。
///
/// 缓存按设备身份（baseUrl + 厂商凭据 + 用户）键控，避免切换设备时复用
/// 上一个设备的 token；并在过期前主动后台刷新，保证长时间会话/重连可用。
internal class DeviceAccessTokenProvider {
    private companion object {
        const val REFRESH_MARGIN_MS = 60_000L
    }

    private val lock = Any()
    private val scheduler: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "device-access-token-refresh").apply { isDaemon = true }
        }
    private var cachedKey: String? = null
    private var cachedBaseUrl: String? = null
    private var cachedRequest: PlaybackRequest? = null
    private var cachedToken: String? = null
    private var cachedExpiresAtMs: Long = 0
    private var refreshTask: ScheduledFuture<*>? = null

    fun call(baseUrl: String, request: PlaybackRequest): String {
        synchronized(lock) {
            val key = tokenCacheKey(baseUrl, request)
            val cached = cachedToken
            val now = System.currentTimeMillis()
            if (cached != null &&
                cachedKey == key &&
                now + REFRESH_MARGIN_MS < cachedExpiresAtMs
            ) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "DeviceAccessToken cache hit token=${maskSecretForLog(cached)}",
                )
                return cached
            }
            val token = fetchDeviceAccessTokenHttp(baseUrl, request)
            cacheToken(key, baseUrl, request, token)
            Log.i(
                NATIVE_LOG_TAG,
                "DeviceAccessToken success expiresIn=${token.expiresInSeconds} " +
                    "token=${maskSecretForLog(token.token)}",
            )
            return token.token
        }
    }

    fun shutdown() {
        synchronized(lock) {
            refreshTask?.cancel(false)
            refreshTask = null
            scheduler.shutdownNow()
        }
    }

    private fun cacheToken(
        key: String,
        baseUrl: String,
        request: PlaybackRequest,
        token: DeviceAccessToken,
    ) {
        cachedKey = key
        cachedBaseUrl = baseUrl
        cachedRequest = request
        cachedToken = token.token
        cachedExpiresAtMs = System.currentTimeMillis() + token.expiresInSeconds * 1000L
        refreshTask?.cancel(false)
        val delayMs = (token.expiresInSeconds * 1000L - REFRESH_MARGIN_MS)
            .coerceAtLeast(0L)
        refreshTask = scheduler.schedule(
            { refreshIfCurrent() },
            delayMs,
            TimeUnit.MILLISECONDS,
        )
    }

    private fun refreshIfCurrent() {
        val snapshot = synchronized(lock) {
            val key = cachedKey
            val baseUrl = cachedBaseUrl
            val request = cachedRequest
            if (key == null || baseUrl == null || request == null) return
            Triple(key, baseUrl, request)
        }
        synchronized(lock) {
            if (cachedKey != snapshot.first) return
            val now = System.currentTimeMillis()
            if (now + REFRESH_MARGIN_MS < cachedExpiresAtMs) return
            try {
                val token = fetchDeviceAccessTokenHttp(snapshot.second, snapshot.third)
                cacheToken(snapshot.first, snapshot.second, snapshot.third, token)
                Log.i(
                    NATIVE_LOG_TAG,
                    "DeviceAccessToken refreshed expiresIn=${token.expiresInSeconds} " +
                        "token=${maskSecretForLog(token.token)}",
                )
            } catch (error: Throwable) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "DeviceAccessToken refresh failed " +
                        "error=${error.message ?: error::class.java.simpleName}",
                )
            }
        }
    }

    private fun tokenCacheKey(baseUrl: String, request: PlaybackRequest): String {
        return buildString {
            append(baseUrl)
            append('|').append(request.companyId)
            append('|').append(request.productId)
            append('|').append(request.license)
            append('|').append(request.userId)
            append('|').append(request.camId)
        }
    }
}

/// 直播退出时通知服务端立即回收 WebRTC 会话（止血链路）。
///
/// `POST /coalballpet/device/media/webrtc/stop`，请求体带 `SessionID`（附
/// `Reason=app_exit` 便于服务端按关闭原因统计）；鉴权与建链一致：Bearer 设备
/// AccessToken（来自 `/coalballpet/auth/device-access-token`，不是 StartWebRTC 响应里的信令
/// token）。best-effort：只在 daemon 线程调用，失败只打日志不回抛；会话尚未建立
/// （拿不到 SessionID）时调用方不应调用本函数。
internal fun postWebRtcLiveStop(
    baseUrl: String,
    request: PlaybackRequest,
    tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
    sessionId: String,
    connectTimeoutMs: Int,
    logTag: String = NATIVE_LOG_TAG,
): Boolean {
    val accessToken = runCatching { tokenProvider(baseUrl, request) }.getOrNull()
    if (accessToken.isNullOrBlank()) {
        Log.w(
            logTag,
            "HTTP webrtc/stop skip accessTokenUnavailable " +
                "sessionId=${maskSecretForLog(sessionId)}",
        )
        return false
    }
    val url = URL(coalballpetGatewayUrl(baseUrl, "/device/media/webrtc/stop"))
    val connection = (url.openConnection() as java.net.HttpURLConnection).apply {
        connectTimeout = connectTimeoutMs
        readTimeout = 8000
        requestMethod = "POST"
        doInput = true
        doOutput = true
        setRequestProperty("Authorization", "Bearer $accessToken")
        setRequestProperty("Accept", "application/json")
        setRequestProperty("Content-Type", "application/json")
    }
    val body = JSONObject(
        mapOf(
            "SessionID" to sessionId,
            "Reason" to "app_exit",
        ),
    ).toString()
    val requestBytes = body.toByteArray(StandardCharsets.UTF_8)
    connection.setFixedLengthStreamingMode(requestBytes.size)
    Log.i(
        logTag,
        "HTTP webrtc/stop begin url=$url sessionId=${maskSecretForLog(sessionId)}",
    )
    try {
        connection.outputStream.use { output -> output.write(requestBytes) }
        val responseCode = connection.responseCode
        val responseStream = if (responseCode in 200..299) {
            connection.inputStream
        } else {
            connection.errorStream ?: connection.inputStream
        }
        val responseBody = responseStream.bufferedReader().use { it.readText() }
        Log.i(
            logTag,
            "HTTP webrtc/stop response statusCode=$responseCode " +
                "bodyLength=${responseBody.length}",
        )
        return responseCode in 200..299
    } catch (error: Throwable) {
        Log.w(
            logTag,
            "HTTP webrtc/stop failed sessionId=${maskSecretForLog(sessionId)} " +
                "error=${error.message ?: error::class.java.simpleName}",
        )
        return false
    } finally {
        connection.disconnect()
    }
}

private data class DeviceAccessToken(
    val token: String,
    val expiresInSeconds: Int,
)

private fun fetchDeviceAccessTokenHttp(
    baseUrl: String,
    request: PlaybackRequest,
): DeviceAccessToken {
    val url = URL(coalballpetGatewayUrl(baseUrl, "/auth/device-access-token"))
    val startMs = System.currentTimeMillis()
    val connection = (url.openConnection() as java.net.HttpURLConnection).apply {
        connectTimeout = DEVICE_ACCESS_TOKEN_TIMEOUT_MS
        readTimeout = DEVICE_ACCESS_TOKEN_TIMEOUT_MS
        requestMethod = "POST"
        doInput = true
        doOutput = true
        setRequestProperty("Accept", "application/json")
        setRequestProperty("Content-Type", "application/json")
    }
    val body = JSONObject(
        mapOf(
            "UserID" to request.userId,
            "CompanyID" to request.companyId,
            "ProductID" to request.productId,
            "License" to request.license,
            "Scope" to DEVICE_ACCESS_TOKEN_SCOPE,
        ),
    )
    val requestBody = body.toString()
    val requestBytes = requestBody.toByteArray(StandardCharsets.UTF_8)
    connection.setFixedLengthStreamingMode(requestBytes.size)
    Log.i(
        NATIVE_LOG_TAG,
        "DeviceAccessToken request begin url=$url body=" +
            redactStartWebRtcRequestBody(requestBody),
    )
    try {
        connection.outputStream.use { output -> output.write(requestBytes) }
        val responseCode = connection.responseCode
        val responseStream = if (responseCode in 200..299) {
            connection.inputStream
        } else {
            connection.errorStream ?: connection.inputStream
        }
        val responseText = responseStream.bufferedReader().use { it.readText() }
        Log.i(
            NATIVE_LOG_TAG,
            "DeviceAccessToken response statusCode=$responseCode " +
                "elapsedMs=${System.currentTimeMillis() - startMs} " +
                "bodyLength=${responseText.length}",
        )
        if (responseCode !in 200..299) {
            throw IllegalStateException(
                "Device access token HTTP $responseCode: ${responseText.take(300)}",
            )
        }
        val json = JSONObject(responseText)
        val token = json.optString("AccessToken")
        val tokenType = json.optString("TokenType")
        val expiresIn = json.optInt("ExpiresIn", -1)
        if (token.isEmpty()) {
            throw IllegalStateException("Device access token AccessToken is empty.")
        }
        if (tokenType != "Bearer") {
            throw IllegalStateException("Device access token TokenType is $tokenType.")
        }
        if (expiresIn <= 0) {
            throw IllegalStateException("Device access token ExpiresIn is $expiresIn.")
        }
        return DeviceAccessToken(token = token, expiresInSeconds = expiresIn)
    } finally {
        connection.disconnect()
    }
}

/// 基于 TextureView 的 WebRTC 视频渲染器。
///
/// SurfaceView 在部分机型（Impeller + Hybrid Composition）上会穿透 Flutter 层级，
/// 覆盖 AppBar/控制栏并可能溢出容器；TextureView 作为普通 View 由 Flutter 统一
/// 合成，严格遵循 Flutter 的布局与层级约束。
internal class WebRtcTextureViewRenderer(
    context: Context,
    sharedContext: EglBase.Context,
    rendererEvents: RendererCommon.RendererEvents,
) : TextureView(context), VideoSink {
    private val eglRenderer = SurfaceEglRenderer("WebRtcTextureViewRenderer")

    /// 播放器是否已随 [NativeWebRtcPlayer.dispose] 释放。
    /// 置位后不再触碰 eglRenderer，避免平台视图销毁回调与 dispose 并发时重复释放。
    @Volatile
    private var released = false

    /// TextureView 从卡片小窗切到全屏时，SurfaceTexture 的默认缓冲尺寸必须
    /// 跟着 View 一起放大；只重建 EGLSurface 而沿用卡片尺寸，会把小缓冲画面
    /// 拉伸到全屏，表现就是「卡片清楚、全屏很糊」。
    private fun recreateEglSurface(
        surfaceTexture: SurfaceTexture,
        width: Int,
        height: Int,
    ) {
        if (width > 0 && height > 0) {
            surfaceTexture.setDefaultBufferSize(width, height)
        }
        eglRenderer.createEglSurface(surfaceTexture)
    }

    init {
        setOpaque(false)
        surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(
                surfaceTexture: SurfaceTexture,
                width: Int,
                height: Int,
            ) {
                if (!released) recreateEglSurface(surfaceTexture, width, height)
            }

            override fun onSurfaceTextureSizeChanged(
                surfaceTexture: SurfaceTexture,
                width: Int,
                height: Int,
            ) {
                if (released) return
                if (width > 0 && height > 0) {
                    surfaceTexture.setDefaultBufferSize(width, height)
                }
                // 尺寸变化时先释放旧 EGLSurface，再建新的；直接 create 会留下
                // 旧 surface 继续出帧，新 surface 取不到 buffer，表现为每帧
                // FrameEvents: updateAcquireFence: Did not find frame。
                eglRenderer.releaseEglSurface {
                    if (!released) eglRenderer.createEglSurface(surfaceTexture)
                }
            }

            override fun onSurfaceTextureDestroyed(surfaceTexture: SurfaceTexture): Boolean {
                // webrtc-sdk 的 EglRenderer.releaseEglSurface(Runnable) 对回调不做空判，
                // 传 null 会在 EglThread 上抛 NPE（EglRenderer.java:588），因此必须传非空回调。
                if (!released) eglRenderer.releaseEglSurface {}
                return true
            }

            override fun onSurfaceTextureUpdated(surfaceTexture: SurfaceTexture) = Unit
        }
        eglRenderer.init(
            sharedContext,
            rendererEvents,
            EglBase.CONFIG_PIXEL_BUFFER,
            GlRectDrawer(),
        )
        eglRenderer.setMirror(false)
    }

    override fun onFrame(frame: VideoFrame) {
        eglRenderer.onFrame(frame)
    }

    fun clearImage() {
        eglRenderer.clearImage()
    }

    fun releaseRenderer() {
        if (released) return
        released = true
        eglRenderer.release()
    }
}

internal class NativeWebRtcPlayer(
    private val context: Context,
    private val playerId: Int,
    private val emit: (Map<String, Any?>) -> Unit,
) {
    var muted: Boolean = false
        set(value) {
            field = value
            applyPlaybackMute()
        }
    var speakerEnabled: Boolean = true
        set(value) {
            field = value
            applySpeakerRoute()
        }
    var talkEnabled: Boolean = false
        set(value) {
            field = value
            applyTalkEnabled()
        }
    var streamId: Int = 0
    var container: FrameLayout? = null
        set(value) {
            field = value
            postToMainThread {
                val currentContainer = field
                if (currentContainer != null) {
                    attachRenderer(currentContainer)
                } else {
                    (renderer?.parent as? ViewGroup)?.removeView(renderer)
                }
            }
        }

    private var iceServers: List<IceServerConfig> = emptyList()
    private var media: StartWebRtcMedia? = null
    private var options: Map<String, Any?> = emptyMap()
    private var audioDeviceModule: JavaAudioDeviceModule? = null
    private var peerConnectionFactory: PeerConnectionFactory? = null
    @Volatile
    private var peerConnection: PeerConnection? = null
    private var renderer: WebRtcTextureViewRenderer? = null
    private var eglBase: EglBase? = null
    private var videoTrack: VideoTrack? = null
    private var audioTransceiver: RtpTransceiver? = null
    private var localAudioSource: AudioSource? = null
    private var localAudioTrack: AudioTrack? = null
    private var remoteAudioTrack: AudioTrack? = null
    private var peerConnectionInitialized = false
    private var playbackSession: NativePlaybackSession? = null
    private var activeSessionId: String? = null
    private var currentTurnUrl: String? = null
    private var currentTurnToken: String? = null
    private var currentTurnRealm: String? = null
    private var localDescriptionSet = false
    private var remoteDescriptionSet = false
    private var remoteCandidateReceived = false
    private var relayCandidateCollected = false
    private var remoteCandidateAdded = false
    private var remoteCandidateAddFailed = false
    private var selectedCandidatePairLogged = false
    private var candidatePairStatsSnapshotLogged = false
    private var failureCandidatePairStatsLogged = false
    private var postRemoteDescriptionStatsScheduled = false
    private var postFirstRemoteCandidateStatsScheduled = false
    private var postRemoteRelayCandidateStatsScheduled = false
    @Volatile
    private var latestIceConnectionState: String? = null
    /// 对讲请求在 ICE 未建连时的暂存项；建连后自动补发，限时见 TALK_READY_WAIT_TIMEOUT_MS。
    private var pendingTalkWhenReady: PendingTalkWhenReady? = null
    private var talkReadyTimeoutTask: Runnable? = null
    private var mediaDemuxMismatchLogged = false
    private var firstInboundMediaPacketLogged = false
    private var iceCheckingTimeoutScheduled = false
    private val iceCheckingTimeoutRunnable = Runnable {
        iceCheckingTimeoutScheduled = false
        if (activeSessionId == null) return@Runnable
        logIceEvent(
            buildString {
                append("iceCheckingStuck elapsedMs=")
                append(ICE_CHECKING_TIMEOUT_MS)
                append(" latestIceState=")
                append(latestIceConnectionState ?: "<unknown>")
                append(" localDescriptionSet=")
                append(localDescriptionSet)
                append(" remoteDescriptionSet=")
                append(remoteDescriptionSet)
                append(" remoteCandidateReceived=")
                append(remoteCandidateReceived)
                append(" remoteCandidateAdded=")
                append(remoteCandidateAdded)
                append(" remoteCandidateAddFailed=")
                append(remoteCandidateAddFailed)
                append(" relayCandidateCollected=")
                append(relayCandidateCollected)
                append(" recentSignals=")
                append(recentSignalLogSummary())
            },
        )
        logCandidatePairStats("iceState=STUCK_CHECKING")
    }
    private val pendingRemoteCandidates = ArrayDeque<NativeSignalMessage>()
    private val recentSignalLogs = ArrayDeque<String>()
    private val diagnosticsLock = Any()
    private val mainHandler: Handler by lazy { Handler(Looper.getMainLooper()) }

    private fun postToMainThread(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    fun start(
        iceServers: List<IceServerConfig>,
        media: StartWebRtcMedia?,
        sessionId: String?,
        turnUrl: String?,
        turnToken: String?,
        turnRealm: String?,
        options: Map<String, Any?>,
    ) {
        this.iceServers = iceServers
        this.media = media
        this.activeSessionId = sessionId
        this.currentTurnUrl = turnUrl
        this.currentTurnToken = turnToken
        this.currentTurnRealm = turnRealm
        this.options = options
        localDescriptionSet = false
        remoteDescriptionSet = false
        remoteCandidateReceived = false
        relayCandidateCollected = false
        remoteCandidateAdded = false
        remoteCandidateAddFailed = false
        selectedCandidatePairLogged = false
        candidatePairStatsSnapshotLogged = false
        failureCandidatePairStatsLogged = false
        postRemoteDescriptionStatsScheduled = false
        postFirstRemoteCandidateStatsScheduled = false
        postRemoteRelayCandidateStatsScheduled = false
        latestIceConnectionState = null
        mediaDemuxMismatchLogged = false
        firstInboundMediaPacketLogged = false
        // 新会话开始，作废上一个未就绪的对讲暂存请求。
        cancelTalkReadyTimeout()
        pendingTalkWhenReady?.let { pending ->
            pendingTalkWhenReady = null
            pending.onResult(
                TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话已结束，对讲未生效。"),
            )
        }
        if (iceCheckingTimeoutScheduled) {
            iceCheckingTimeoutScheduled = false
            mainHandler.removeCallbacks(iceCheckingTimeoutRunnable)
        }
        pendingRemoteCandidates.clear()
        synchronized(diagnosticsLock) {
            recentSignalLogs.clear()
        }
        ensureRenderer()
        applySpeakerRoute()
        applyPlaybackMute()
        applyTalkEnabled()
    }

    fun startPlayback(
        config: PlaybackConfig,
        request: PlaybackRequest,
        tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
    ) {
        playbackSession?.stop()
        val session = NativePlaybackSession(config, request, tokenProvider)
        playbackSession = session
        session.start()
    }

    /// 发起对讲开关请求：发送 talk 信令并在设备回复确认后应用音频状态。
    ///
    /// 若 ICE 尚未建连（刚进入直播页/后台恢复重启中），先暂存请求等待建连，
    /// 限时 TALK_READY_WAIT_TIMEOUT_MS 内建连后自动补发；超时按未就绪失败返回。
    fun requestTalk(enabled: Boolean, onResult: (TalkSignalResult) -> Unit) {
        val session = playbackSession
        if (session == null) {
            Log.w(
                NATIVE_LOG_TAG,
                "playerId=$playerId requestTalk enabled=$enabled rejected=NO_SESSION " +
                    "latestIceState=${latestIceConnectionState ?: "<unknown>"}",
            )
            onResult(TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话尚未建立。"))
            return
        }
        // 对讲信令早于 ICE 建连发出会被设备拒绝，App 必须先等连接建立；
        // ICE 收敛完成后的稳态是 completed，同样视为已建立（见 isIceReadyForTalk）。
        if (!isIceReadyForTalk(latestIceConnectionState)) {
            if (pendingTalkWhenReady != null) {
                Log.w(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId requestTalk enabled=$enabled rejected=TALK_PENDING " +
                        "latestIceState=${latestIceConnectionState ?: "<unknown>"}",
                )
                onResult(
                    TalkSignalResult.Failure(
                        "TALK_PENDING",
                        "上一次对讲切换尚未完成，请稍候再试。",
                    ),
                )
                return
            }
            pendingTalkWhenReady = PendingTalkWhenReady(enabled, onResult)
            scheduleTalkReadyTimeout()
            Log.i(
                NATIVE_LOG_TAG,
                "playerId=$playerId requestTalk enabled=$enabled queued waiting for ICE " +
                    "latestIceState=${latestIceConnectionState ?: "<unknown>"}",
            )
            return
        }
        session.setTalk(enabled) { result ->
            when (result) {
                is TalkSignalResult.Success -> {
                    if (result.enabled) {
                        val aligned = runOnMainThreadSync {
                            alignTalkSendCodec(result.audioDecoder)
                        }
                        if (!aligned) {
                            // 设备声明的对讲编码不在本次协商的音频编码中：按失败处理，
                            // 并向设备补发 talk(Enabled=false) 保持开关状态一致。
                            session.closeTalkSilently()
                            onResult(
                                TalkSignalResult.Failure(
                                    "TALK_CODEC_UNSUPPORTED",
                                    "设备对讲编码与本次直播协商不一致，无法开启对讲。",
                                ),
                            )
                            return@setTalk
                        }
                    }
                    postToMainThread {
                        talkEnabled = result.enabled
                    }
                    emit(
                        mapOf(
                            "event" to "talkStateChanged",
                            "playerId" to playerId,
                            "value" to if (result.enabled) "enabled" else "disabled",
                        ),
                    )
                }
                is TalkSignalResult.Failure -> Unit
            }
            onResult(result)
        }
    }

    /// ICE 未建连时的对讲暂存超时：按未就绪失败返回，避免用户无响应等待。
    private fun scheduleTalkReadyTimeout() {
        cancelTalkReadyTimeout()
        val task = Runnable {
            if (talkReadyTimeoutTask == this) {
                talkReadyTimeoutTask = null
                val pending = pendingTalkWhenReady
                pendingTalkWhenReady = null
                if (pending != null) {
                    Log.w(
                        NATIVE_LOG_TAG,
                        "playerId=$playerId requestTalk queued timeout " +
                            "elapsedMs=$TALK_READY_WAIT_TIMEOUT_MS " +
                            "latestIceState=${latestIceConnectionState ?: "<unknown>"}",
                    )
                    pending.onResult(
                        TalkSignalResult.Failure(
                            "TALK_ICE_NOT_READY",
                            "WebRTC 连接尚未建立，暂时无法对讲。",
                        ),
                    )
                }
            }
        }
        talkReadyTimeoutTask = task
        mainHandler.postDelayed(task, TALK_READY_WAIT_TIMEOUT_MS)
    }

    private fun cancelTalkReadyTimeout() {
        talkReadyTimeoutTask?.let { mainHandler.removeCallbacks(it) }
        talkReadyTimeoutTask = null
    }

    /// ICE 建连后补发暂存的对讲请求；会话已结束或仍未建连时按失败返回。
    private fun flushPendingTalkWhenReady() {
        val pending = pendingTalkWhenReady ?: return
        pendingTalkWhenReady = null
        cancelTalkReadyTimeout()
        val session = playbackSession
        if (session == null || !isIceReadyForTalk(latestIceConnectionState)) {
            Log.w(
                NATIVE_LOG_TAG,
                "playerId=$playerId requestTalk queued dropped " +
                    "latestIceState=${latestIceConnectionState ?: "<unknown>"}",
            )
            pending.onResult(
                TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话尚未建立。"),
            )
            return
        }
        Log.i(
            NATIVE_LOG_TAG,
            "playerId=$playerId requestTalk queued flush enabled=${pending.enabled} " +
                "latestIceState=$latestIceConnectionState",
        )
        requestTalk(pending.enabled, pending.onResult)
    }

    /// 把对讲发送编码对齐到设备 AudioDecoder 声明的编码（PCMA/PCMU/opus）。
    ///
    /// 通过重排 RtpSender 协商编码列表实现；找不到声明编码（如设备 answer 未包含）
    /// 返回 false，由调用方按失败处理。
    private fun alignTalkSendCodec(decoder: TalkAudioDecoder?): Boolean {
        val transceiver = audioTransceiver ?: return false
        val sender = transceiver.sender
        val desired = when (decoder?.codec?.uppercase(Locale.US)) {
            TALK_CODEC_PCMA -> "PCMA"
            TALK_CODEC_PCMU -> "PCMU"
            TALK_CODEC_OPUS -> "opus"
            else -> return false
        }
        val parameters = sender.getParameters()
        val codecs = parameters.codecs
        val match = codecs.firstOrNull {
            it.name.equals(desired, ignoreCase = true)
        } ?: return false
        if (codecs.firstOrNull()?.payloadType == match.payloadType) {
            return true
        }
        val reordered = listOf(match) + codecs.filterNot { it.payloadType == match.payloadType }
        parameters.codecs.clear()
        parameters.codecs.addAll(reordered)
        return sender.setParameters(parameters)
    }

    fun createOffer(): String {
        markState("creatingOffer")
        val peerConnection = runOnMainThreadSync { ensurePeerConnection() }
        val offer = awaitSdp { observer ->
            runOnMainThreadSync {
                peerConnection.createOffer(observer, MediaConstraints())
            }
        }
        val adjustedSdp = applyMediaToOfferSdp(offer.description, media)
        val adjustedOffer = if (adjustedSdp != offer.description) {
            SessionDescription(offer.type, adjustedSdp)
        } else {
            offer
        }
        logSdpOperation(
            operation = "offer",
            phase = "setLocalDescription.begin",
            sdp = adjustedOffer.description,
        )
        try {
            awaitVoid { observer ->
                runOnMainThreadSync {
                    peerConnection.setLocalDescription(observer, adjustedOffer)
                }
            }
            localDescriptionSet = true
            logSdpOperation(
                operation = "offer",
                phase = "setLocalDescription.success",
                sdp = adjustedOffer.description,
            )
        } catch (error: Throwable) {
            logIceEvent(
                "sdpOperation=offer phase=setLocalDescription.failed error=${error.message ?: error::class.java.simpleName} ${sdpSummary(adjustedOffer.description)}",
            )
            throw error
        }
        return adjustedOffer.description
            ?: throw IllegalStateException("Offer SDP was null.")
    }

    fun setRemoteAnswer(sdp: String?) {
        if (sdp.isNullOrBlank()) return
        val peerConnection = runOnMainThreadSync { ensurePeerConnection() }
        val answer = SessionDescription(SessionDescription.Type.ANSWER, sdp)
        logSdpOperation(
            operation = "answer",
            phase = "setRemoteDescription.begin",
            sdp = sdp,
        )
        try {
            awaitVoid { observer ->
                runOnMainThreadSync {
                    peerConnection.setRemoteDescription(observer, answer)
                }
            }
            remoteDescriptionSet = true
            logSdpOperation(
                operation = "answer",
                phase = "setRemoteDescription.success",
                sdp = sdp,
            )
            logAnswerProcessedSummary(sdp)
            scheduleCandidatePairStatsOnce(
                reason = "afterSetRemoteDescription",
                marker = StatsScheduleMarker.REMOTE_DESCRIPTION,
            )
            flushPendingRemoteCandidates()
        } catch (error: Throwable) {
            logIceEvent(
                "sdpOperation=answer phase=setRemoteDescription.failed error=${error.message ?: error::class.java.simpleName} ${sdpSummary(sdp)}",
            )
            throw error
        }
    }

    fun addIceCandidate(message: NativeSignalMessage) {
        val candidate = message.candidate ?: return
        remoteCandidateReceived = true
        logRemoteCandidateMessage(message, candidate)
        val iceCandidate = buildIceCandidate(candidate)
        val peerConnection = runOnMainThreadSync { peerConnection }
        if (peerConnection == null) {
            bufferRemoteCandidate(message, "peerConnectionNull")
            return
        }
        if (!remoteDescriptionSet) {
            bufferRemoteCandidate(message, "remoteDescriptionNotSet")
            return
        }
        runOnMainThreadSync {
            peerConnection.addIceCandidate(
                iceCandidate,
                object : org.webrtc.AddIceObserver {
                    override fun onAddSuccess() {
                        remoteCandidateAdded = true
                        val isRelay = parseCandidateDetails(
                            candidate["candidate"]?.toString().orEmpty(),
                        ).candidateType?.equals("relay", ignoreCase = true) == true
                        logIceEvent(
                            "addIceCandidate.success messageId=${message.messageId} seqId=${message.seqId} ${candidateDetails(candidate)}",
                        )
                        scheduleCandidatePairStatsOnce(
                            reason = "afterFirstRemoteCandidate",
                            marker = StatsScheduleMarker.FIRST_REMOTE_CANDIDATE,
                        )
                        if (isRelay) {
                            scheduleCandidatePairStatsOnce(
                                reason = "afterRemoteRelayCandidate",
                                marker = StatsScheduleMarker.REMOTE_RELAY_CANDIDATE,
                            )
                        }
                    }

                    override fun onAddFailure(error: String) {
                        remoteCandidateAddFailed = true
                        logIceEvent(
                            "addIceCandidate.failed messageId=${message.messageId} seqId=${message.seqId} error=$error ${candidateDetails(candidate)}",
                        )
                    }
                },
            )
        }
    }

    private fun bufferRemoteCandidate(message: NativeSignalMessage, reason: String) {
        synchronized(pendingRemoteCandidates) {
            if (pendingRemoteCandidates.size >= 32) {
                pendingRemoteCandidates.removeFirst()
            }
            pendingRemoteCandidates.addLast(message)
        }
        logIceEvent(
            "addIceCandidate.deferred reason=$reason messageId=${message.messageId} seqId=${message.seqId}",
        )
    }

    private fun flushPendingRemoteCandidates() {
        val pending = synchronized(pendingRemoteCandidates) {
            val items = pendingRemoteCandidates.toList()
            pendingRemoteCandidates.clear()
            items
        }
        if (pending.isEmpty()) return
        logIceEvent("addIceCandidate.flushPending count=${pending.size}")
        pending.forEach { addIceCandidate(it) }
    }

    private fun scheduleCandidatePairStatsOnce(
        reason: String,
        marker: StatsScheduleMarker,
    ) {
        val shouldSchedule = when (marker) {
            StatsScheduleMarker.REMOTE_DESCRIPTION -> {
                if (postRemoteDescriptionStatsScheduled) {
                    false
                } else {
                    postRemoteDescriptionStatsScheduled = true
                    true
                }
            }
            StatsScheduleMarker.FIRST_REMOTE_CANDIDATE -> {
                if (postFirstRemoteCandidateStatsScheduled) {
                    false
                } else {
                    postFirstRemoteCandidateStatsScheduled = true
                    true
                }
            }
            StatsScheduleMarker.REMOTE_RELAY_CANDIDATE -> {
                if (postRemoteRelayCandidateStatsScheduled) {
                    false
                } else {
                    postRemoteRelayCandidateStatsScheduled = true
                    true
                }
            }
        }
        if (!shouldSchedule) return
        listOf(0L, 500L, 1500L, 3000L, 8000L).forEach { delayMs ->
            mainHandler.postDelayed(
                {
                    // 会话已停止（stop/dispose）后不再输出采样日志，避免残留任务
                    // 在关闭的 peer connection 上空转刷屏。
                    if (activeSessionId != null && peerConnection != null) {
                        logCandidatePairStats("$reason delayMs=$delayMs")
                    }
                },
                delayMs,
            )
        }
    }

    private enum class StatsScheduleMarker {
        REMOTE_DESCRIPTION,
        FIRST_REMOTE_CANDIDATE,
        REMOTE_RELAY_CANDIDATE,
    }

    fun markState(state: String) {
        emit(
            mapOf(
                "event" to "stateChanged",
                "playerId" to playerId,
                "state" to state,
            ),
        )
    }

    /// 读取当前 WebRTC 会话的媒体流量快照（transport 级优先，缺失时回退 RTP
    /// 汇总），供 [WebrtcMediaTrafficTracker] 统计上报；无会话/无连接时回调 null。
    fun collectMediaTrafficSnapshot(
        onResult: (WebrtcMediaTrafficSnapshot?) -> Unit,
    ) {
        postToMainThread {
            val peer = peerConnection
            if (peer == null || activeSessionId == null) {
                onResult(null)
                return@postToMainThread
            }
            peer.getStats { report ->
                onResult(extractWebrtcMediaTrafficSnapshot(report))
            }
        }
    }

    fun stop() {
        playbackSession?.stop()
        playbackSession = null
        cancelTalkReadyTimeout()
        pendingTalkWhenReady?.let { pending ->
            pendingTalkWhenReady = null
            pending.onResult(
                TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话已结束，对讲未生效。"),
            )
        }
        // 先摘掉视频 sink，再销毁 peer connection，避免 VideoTrack 仍向
        // 正在释放的 renderer 推帧（dispose 阶段会在 EglThread 上产生竞态）。
        runOnMainThreadSync {
            renderer?.let { currentRenderer -> videoTrack?.removeSink(currentRenderer) }
        }
        peerConnection?.close()
        peerConnection?.dispose()
        peerConnection = null
        videoTrack = null
        remoteAudioTrack = null
        localAudioSource?.dispose()
        localAudioSource = null
        localAudioTrack?.dispose()
        localAudioTrack = null
        audioTransceiver = null
        peerConnectionInitialized = false
        localDescriptionSet = false
        remoteDescriptionSet = false
        remoteCandidateReceived = false
        relayCandidateCollected = false
        remoteCandidateAdded = false
        remoteCandidateAddFailed = false
        selectedCandidatePairLogged = false
        candidatePairStatsSnapshotLogged = false
        failureCandidatePairStatsLogged = false
        postRemoteDescriptionStatsScheduled = false
        postFirstRemoteCandidateStatsScheduled = false
        postRemoteRelayCandidateStatsScheduled = false
        pendingRemoteCandidates.clear()
        if (iceCheckingTimeoutScheduled) {
            iceCheckingTimeoutScheduled = false
            mainHandler.removeCallbacks(iceCheckingTimeoutRunnable)
        }
        activeSessionId = null
        currentTurnUrl = null
        currentTurnToken = null
        currentTurnRealm = null
        synchronized(diagnosticsLock) {
            recentSignalLogs.clear()
        }
        runOnMainThreadSync {
            renderer?.clearImage()
        }
        markState("stopped")
        emit(
            mapOf(
                "event" to "stopped",
                "playerId" to playerId,
            ),
        )
    }

    fun dispose() {
        stop()
        runOnMainThreadSync {
            container = null
            renderer?.releaseRenderer()
            renderer = null
            eglBase?.release()
            eglBase = null
        }
        peerConnectionFactory?.dispose()
        peerConnectionFactory = null
        audioDeviceModule?.release()
        audioDeviceModule = null
    }

    /// 抓取当前渲染到 TextureView 的最后一帧，压缩成 JPEG 字节后回调。
    ///
    /// 在主线程取 TextureView 当前内容（即最近一帧），因此需要在宿主页面
    /// 移除平台视图前调用；返回 null 表示暂无可渲染画面（NO_FRAME）。
    fun captureSnapshot(onResult: (ByteArray?) -> Unit) {
        postToMainThread {
            val surface = renderer
            if (surface == null) {
                onResult(null)
                return@postToMainThread
            }
            val bitmap = try {
                surface.bitmap
            } catch (_: Throwable) {
                null
            }
            if (bitmap == null) {
                onResult(null)
                return@postToMainThread
            }
            onResult(encodeJpeg(bitmap))
        }
    }

    private fun encodeJpeg(bitmap: Bitmap): ByteArray? {
        val maxWidth = 700
        val scaled = if (bitmap.width <= maxWidth) {
            bitmap
        } else {
            val scale = maxWidth.toFloat() / bitmap.width
            Bitmap.createScaledBitmap(
                bitmap,
                maxWidth,
                (bitmap.height * scale).toInt().coerceAtLeast(1),
                true,
            )
        }
        val output = ByteArrayOutputStream()
        val ok = scaled.compress(Bitmap.CompressFormat.JPEG, 80, output)
        if (scaled !== bitmap) scaled.recycle()
        return if (ok) output.toByteArray() else null
    }

    private fun <T> runOnMainThreadSync(block: () -> T): T {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            return block()
        }
        val latch = CountDownLatch(1)
        var result: Any? = null
        var error: Throwable? = null
        mainHandler.post {
            try {
                result = block()
            } catch (t: Throwable) {
                error = t
            } finally {
                latch.countDown()
            }
        }
        if (!latch.await(10, TimeUnit.SECONDS)) {
            throw IllegalStateException("Timed out waiting for main thread task.")
        }
        error?.let { throw it }
        @Suppress("UNCHECKED_CAST")
        return result as T
    }

    private fun ensureRenderer() {
        if (renderer != null) return
        val egl = eglBase ?: EglBase.create().also { eglBase = it }
        val surface = WebRtcTextureViewRenderer(
            context,
            egl.eglBaseContext,
            object : RendererCommon.RendererEvents {
                override fun onFirstFrameRendered() {
                    emit(
                        mapOf(
                            "event" to "firstFrameRendered",
                            "playerId" to playerId,
                        ),
                    )
                }

                override fun onFrameResolutionChanged(
                    videoWidth: Int,
                    videoHeight: Int,
                    rotation: Int,
                ) {
                    emit(
                        mapOf(
                            "event" to "remoteVideoSizeChanged",
                            "playerId" to playerId,
                            "width" to videoWidth,
                            "height" to videoHeight,
                            "value" to rotation,
                        ),
                    )
                }
            },
        )
        renderer = surface
        container?.let { attachRenderer(it) }
        // 保险：若视频轨道先于渲染器到达，补挂 sink，避免有流无画面。
        videoTrack?.let { track -> track.addSink(surface) }
    }

    private fun attachRenderer(container: FrameLayout) {
        val surface = renderer ?: return
        (surface.parent as? ViewGroup)?.removeView(surface)
        container.removeAllViews()
        container.addView(
            surface,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
    }

    private fun ensurePeerConnectionFactory(): PeerConnectionFactory {
        peerConnectionFactory?.let { return it }
        val applicationContext = context.applicationContext
        synchronized(NativeWebRtcPlayer::class.java) {
            if (peerConnectionFactory != null) {
                return peerConnectionFactory!!
            }
            // 引擎初始化进程内只允许一次（与点播共用），此处仅创建本链路的 factory。
            WebRtcEngineInitializer.ensureInitialized(
                applicationContext,
                options["enableLog"] as? Boolean ?: false,
            )
            val nativeLogSeverity = if (options["enableLog"] as? Boolean ?: false) {
                org.webrtc.Logging.Severity.LS_INFO
            } else {
                org.webrtc.Logging.Severity.LS_WARNING
            }
            Log.i(
                NATIVE_LOG_TAG,
                "nativeWebrtcLogging enabled severity=$nativeLogSeverity " +
                    "enableLog=${options["enableLog"] ?: false}",
            )
            val egl = eglBase ?: EglBase.create().also { eglBase = it }
            val audioModule = JavaAudioDeviceModule.builder(applicationContext)
                .createAudioDeviceModule()
            audioDeviceModule = audioModule
            val factory = PeerConnectionFactory.builder()
                .setAudioDeviceModule(audioModule)
                .setVideoEncoderFactory(
                    DefaultVideoEncoderFactory(egl.eglBaseContext, true, true),
                )
                .setVideoDecoderFactory(
                    DefaultVideoDecoderFactory(egl.eglBaseContext),
                )
                .createPeerConnectionFactory()
            peerConnectionFactory = factory
            return factory
        }
    }

    private fun ensurePeerConnection(): PeerConnection {
        peerConnection?.let { return it }
        val factory = ensurePeerConnectionFactory()
        val configuration = PeerConnection.RTCConfiguration(buildIceServers())
        configuration.sdpSemantics = PeerConnection.SdpSemantics.UNIFIED_PLAN
        val observer = object : PeerConnection.Observer {
            override fun onSignalingChange(newState: PeerConnection.SignalingState) {
                logPeerStateChange("onSignalingState", newState.name)
                emit(
                    mapOf(
                        "event" to "signalingStateChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
            }

            override fun onIceConnectionChange(newState: PeerConnection.IceConnectionState) {
                latestIceConnectionState = newState.name
                logPeerStateChange("onIceConnectionState", newState.name)
                emit(
                    mapOf(
                        "event" to "iceConnectionChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
                when (newState) {
                    PeerConnection.IceConnectionState.CHECKING -> {
                        scheduleIceCheckingTimeoutIfNeeded()
                        if (!candidatePairStatsSnapshotLogged) {
                            candidatePairStatsSnapshotLogged = true
                            logCandidatePairStats("iceState=${newState.name}")
                        }
                    }
                    PeerConnection.IceConnectionState.CONNECTED,
                    PeerConnection.IceConnectionState.COMPLETED -> {
                        cancelIceCheckingTimeout()
                        logSelectedCandidatePairIfNeeded("iceState=${newState.name}")
                        postToMainThread {
                            flushPendingTalkWhenReady()
                            playbackSession?.notifyWebRtcConnected()
                        }
                    }
                    PeerConnection.IceConnectionState.FAILED,
                    PeerConnection.IceConnectionState.DISCONNECTED,
                    PeerConnection.IceConnectionState.CLOSED -> {
                        cancelIceCheckingTimeout()
                        logFailureDiagnostics(newState.name)
                    }
                    else -> Unit
                }
            }

            override fun onIceConnectionReceivingChange(receiving: Boolean) = Unit

            override fun onIceGatheringChange(newState: PeerConnection.IceGatheringState) {
                logPeerStateChange("onIceGatheringState", newState.name)
            }

            override fun onIceCandidate(candidate: IceCandidate) {
                val candidateInfo = candidateDetails(
                    mapOf(
                        "candidate" to candidate.sdp,
                        "sdpMid" to candidate.sdpMid,
                        "sdpMLineIndex" to candidate.sdpMLineIndex,
                    ),
                )
                val parsedCandidate = parseCandidateDetails(candidate.sdp)
                if (parsedCandidate.candidateType?.equals("relay", ignoreCase = true) == true) {
                    relayCandidateCollected = true
                    logIceEvent(
                        buildString {
                            append("这是 TURN relay candidate ")
                            append(candidateInfo)
                            append(" turnUrl=")
                            append(currentTurnUrl ?: "<empty>")
                            append(" turnRealm=")
                            append(currentTurnRealm ?: "<empty>")
                            append(" turnToken=")
                            append(maskSecret(currentTurnToken))
                        },
                    )
                } else {
                    logIceEvent("onIceCandidate $candidateInfo")
                }
                playbackSession?.publishLocalIceCandidate(candidate)
                emit(
                    mapOf(
                        "event" to "iceCandidate",
                        "playerId" to playerId,
                        "candidate" to mapOf(
                            "candidate" to candidate.sdp,
                            "sdpMid" to candidate.sdpMid,
                            "sdpMLineIndex" to candidate.sdpMLineIndex,
                        ),
                    ),
                )
            }

            override fun onIceCandidatesRemoved(candidates: Array<out IceCandidate>) = Unit

            override fun onAddStream(stream: MediaStream) = Unit

            override fun onRemoveStream(stream: MediaStream) = Unit

            override fun onDataChannel(dataChannel: DataChannel) = Unit

            override fun onRenegotiationNeeded() = Unit

            override fun onAddTrack(
                receiver: RtpReceiver,
                mediaStreams: Array<out MediaStream>,
            ) {
                val track = receiver.track()
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId onAddTrack " +
                        "kind=${track?.kind() ?: "<empty>"} " +
                        "trackId=${track?.id() ?: "<empty>"} " +
                        "receiverId=${receiver.id()} " +
                        "streams=${mediaStreams.map { it.id }}",
                )
                if (track is VideoTrack) {
                    renderer?.let { videoTrack?.removeSink(it) }
                    videoTrack = track
                    renderer?.let { track.addSink(it) }
                    Log.i(
                        NATIVE_LOG_TAG,
                        "playerId=$playerId onAddTrack videoTrack=$videoTrack " +
                            "rendererAttached=${renderer != null}",
                    )
                } else if (track is AudioTrack) {
                    remoteAudioTrack = track
                    applyPlaybackMute()
                    Log.i(
                        NATIVE_LOG_TAG,
                        "playerId=$playerId onAddTrack audioTrackEnabled=${track.enabled()}",
                    )
                }
            }

            override fun onConnectionChange(newState: PeerConnection.PeerConnectionState) {
                logPeerStateChange("onConnectionState", newState.name)
                emit(
                    mapOf(
                        "event" to "peerConnectionStateChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
                when (newState) {
                    PeerConnection.PeerConnectionState.CONNECTED,
                    PeerConnection.PeerConnectionState.FAILED,
                    PeerConnection.PeerConnectionState.DISCONNECTED,
                    PeerConnection.PeerConnectionState.CLOSED -> {
                        if (newState == PeerConnection.PeerConnectionState.CONNECTED) {
                            logSelectedCandidatePairIfNeeded("peerState=${newState.name}")
                        } else {
                            logFailureDiagnostics(newState.name)
                        }
                    }
                    else -> Unit
                }
            }
        }
        val pc = factory.createPeerConnection(configuration, observer)
            ?: throw IllegalStateException("Unable to create PeerConnection.")
        addTransceivers(pc)
        peerConnection = pc
        peerConnectionInitialized = true
        logIceEvent(
            "peerConnection created iceServers=${iceServers.size} localDescriptionSet=$localDescriptionSet remoteDescriptionSet=$remoteDescriptionSet",
        )
        applyPlaybackMute()
        applyTalkEnabled()
        return pc
    }

    private fun addTransceivers(peerConnection: PeerConnection) {
        if (peerConnectionInitialized) return
        val selectedMedia = media
        val videoInit = RtpTransceiver.RtpTransceiverInit(
            RtpTransceiver.RtpTransceiverDirection.RECV_ONLY,
        )
        val videoTransceiver = peerConnection.addTransceiver(
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO,
            videoInit,
        )
        logSdpNegotiationFallback(selectedMedia)
        val preferredVideoCodec = resolveVideoCodec(selectedMedia)
        setCodecPreference(
            videoTransceiver,
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO,
            preferredCodec = preferredVideoCodec,
            supportedCodecs = SUPPORTED_VIDEO_CODECS,
        )
        val audioEnabled = resolveAudioEnabled(selectedMedia)
        if (audioEnabled) {
            // 对讲复用同一条音频 m-line：方向 sendrecv，直播音频（设备→App）下行与
            // 对讲音频（App→设备）上行共存。麦克风录音默认关闭，开启对讲后才开始发送。
            val audioFactory = ensurePeerConnectionFactory()
            val audioSource = audioFactory.createAudioSource(MediaConstraints())
            val localAudio = audioFactory.createAudioTrack("webrtc_talk_audio", audioSource)
            localAudioSource = audioSource
            localAudioTrack = localAudio
            val audioInit = RtpTransceiver.RtpTransceiverInit(
                RtpTransceiver.RtpTransceiverDirection.SEND_RECV,
            )
            audioTransceiver = peerConnection.addTransceiver(
                localAudio,
                audioInit,
            )
            val preferredAudioCodec = resolveAudioCodec(selectedMedia)
            setCodecPreference(
                audioTransceiver,
                MediaStreamTrack.MediaType.MEDIA_TYPE_AUDIO,
                preferredCodec = preferredAudioCodec,
                supportedCodecs = SUPPORTED_AUDIO_CODECS,
            )
        }
    }

    private fun setCodecPreference(
        transceiver: RtpTransceiver?,
        mediaType: MediaStreamTrack.MediaType,
        preferredCodec: String,
        supportedCodecs: List<String>,
    ) {
        transceiver ?: return
        val factory = ensurePeerConnectionFactory()
        val codecs = factory.getRtpReceiverCapabilities(mediaType).codecs
        val mediaKind = when (mediaType) {
            MediaStreamTrack.MediaType.MEDIA_TYPE_AUDIO -> "audio"
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO -> "video"
        }
        val supported = codecs.filter { codec ->
            supportedCodecs.any { supportedName ->
                codec.name.equals(supportedName, ignoreCase = true) ||
                    codec.mimeType.equals("$mediaKind/$supportedName", ignoreCase = true) ||
                    codec.mimeType.endsWith("/$supportedName", ignoreCase = true)
            }
        }
        if (supported.isEmpty()) return
        val preferred = supported.filter { codec ->
            codec.name.equals(preferredCodec, ignoreCase = true) ||
                codec.mimeType.equals("$mediaKind/$preferredCodec", ignoreCase = true) ||
                codec.mimeType.endsWith("/$preferredCodec", ignoreCase = true)
        }
        val ordered = preferred + supported.filterNot { codec ->
            preferred.any { it.preferredPayloadType == codec.preferredPayloadType }
        }
        transceiver.setCodecPreferences(ordered)
    }

    private fun logPeerStateChange(label: String, state: String) {
        logIceEvent(
            "$label state=$state sessionId=${currentSessionId()} role=$WEBRTC_ROLE " +
                "localDescriptionSet=$localDescriptionSet remoteDescriptionSet=$remoteDescriptionSet",
        )
    }

    private fun logIceEvent(message: String) {
        val formatted = "[WebRTC][ICE] tsMs=${System.currentTimeMillis()} role=$WEBRTC_ROLE " +
            "sessionId=${currentSessionId()} $message"
        Log.i(NATIVE_LOG_TAG, formatted)
        recordSignalLog(formatted)
    }

    private fun logIceEventChunks(prefix: String, content: String) {
        if (content.isBlank()) return
        val chunkSize = 2500
        val total = (content.length + chunkSize - 1) / chunkSize
        for (index in 0 until total) {
            val start = index * chunkSize
            val end = (start + chunkSize).coerceAtMost(content.length)
            logIceEvent("$prefix chunk=${index + 1}/$total ${content.substring(start, end)}")
        }
    }

    private fun recordSignalLog(message: String) {
        synchronized(diagnosticsLock) {
            if (recentSignalLogs.size >= 10) {
                recentSignalLogs.removeFirst()
            }
            recentSignalLogs.addLast(message)
        }
    }

    private fun recentSignalLogSummary(): String {
        return synchronized(diagnosticsLock) {
            if (recentSignalLogs.isEmpty()) {
                "none"
            } else {
                recentSignalLogs.joinToString(" || ")
            }
        }
    }

    private fun currentSessionId(): String {
        return activeSessionId ?: "<pending>"
    }

    private fun logSdpOperation(
        operation: String,
        phase: String,
        sdp: String?,
    ) {
        logIceEvent(
            buildString {
                append("sdpOperation=")
                append(operation)
                append(' ')
                append("phase=")
                append(phase)
                append(' ')
                append(sdpSummary(sdp))
            },
        )
        if (phase.endsWith(".begin") && !sdp.isNullOrBlank()) {
            logIceEventChunks(
                prefix = "sdpOperation=$operation phase=$phase redactedSdp",
                content = redactSdpForLog(sdp),
            )
        }
    }

    /**
     * answer 应用成功后的结构化汇总：每个 m-line 的 payload、direction、rtpmap/fmtp/ssrc、
     * setup、fingerprint 与 candidate 数量，供设备/后端直接核对。
     */
    private fun logAnswerProcessedSummary(sdp: String) {
        val lines = sdp.replace("\r\n", "\n").split('\n')
        val sections = mutableListOf<Pair<String, List<String>>>()
        var kind = ""
        var sectionLines = mutableListOf<String>()
        for (line in lines) {
            if (line.startsWith("m=")) {
                if (sectionLines.isNotEmpty()) {
                    sections += kind to sectionLines
                }
                kind = when {
                    line.startsWith("m=video") -> "video"
                    line.startsWith("m=audio") -> "audio"
                    else -> "other"
                }
                sectionLines = mutableListOf()
                sectionLines += line
            } else if (line.startsWith("a=candidate:")) {
                sectionLines += "a=candidate:+1"
            } else if (
                line.startsWith("a=sendonly") ||
                line.startsWith("a=sendrecv") ||
                line.startsWith("a=recvonly") ||
                line.startsWith("a=inactive") ||
                line.startsWith("a=rtpmap:") ||
                line.startsWith("a=fmtp:") ||
                line.startsWith("a=ssrc:") ||
                line.startsWith("a=setup:") ||
                line.startsWith("a=fingerprint:")
            ) {
                sectionLines += if (line.startsWith("a=fingerprint:")) {
                    "a=fingerprint:<redacted>"
                } else {
                    line
                }
            }
        }
        if (sectionLines.isNotEmpty()) {
            sections += kind to sectionLines
        }
        logIceEvent(
            buildString {
                append("answerProcessed sdpLength=")
                append(sdp.length)
                append(" sections=")
                append(sections.size)
                sections.forEach { (sectionKind, summaryLines) ->
                    append(" | ")
                    append(sectionKind)
                    append("=")
                    append(summaryLines.joinToString(";"))
                }
            },
        )
    }

    private fun logRemoteCandidateMessage(message: NativeSignalMessage, candidate: Map<String, Any?>) {
        logIceEvent(
            buildString {
                append("remoteCandidateReceived messageId=")
                append(message.messageId)
                append(" seqId=")
                append(message.seqId)
                append(' ')
                append(candidateDetails(candidate))
            },
        )
    }

    private fun logFailureDiagnostics(state: String) {
        logIceEvent(
            buildString {
                append("failureDiagnostics latestIceState=")
                append(state)
                append(" localDescriptionSet=")
                append(localDescriptionSet)
                append(" remoteDescriptionSet=")
                append(remoteDescriptionSet)
                append(" relayCandidateCollected=")
                append(relayCandidateCollected)
                append(" remoteCandidateReceived=")
                append(remoteCandidateReceived)
                append(" remoteCandidateAdded=")
                append(remoteCandidateAdded)
                append(" remoteCandidateAddFailed=")
                append(remoteCandidateAddFailed)
                append(" turnUrl=")
                append(currentTurnUrl ?: "<empty>")
                append(" turnRealm=")
                append(currentTurnRealm ?: "<empty>")
                append(" turnToken=")
                append(maskSecret(currentTurnToken))
                append(" recentSignals=")
                append(recentSignalLogSummary())
            },
        )
        if (!failureCandidatePairStatsLogged) {
            failureCandidatePairStatsLogged = true
            logCandidatePairStats("failureState=$state")
        }
    }

    private fun logSelectedCandidatePairIfNeeded(reason: String) {
        if (selectedCandidatePairLogged) return
        val peerConnection = peerConnection ?: return
        selectedCandidatePairLogged = true
        peerConnection.getStats { report ->
            val pair = findSelectedCandidatePair(report)
            if (pair == null) {
                logIceEvent("selectedCandidatePair reason=$reason result=<not-found>")
                return@getStats
            }
            logIceEvent(
                buildString {
                    append("selectedCandidatePair reason=")
                    append(reason)
                    append(' ')
                    append("pairId=")
                    append(pair.pairId)
                    append(" localCandidateId=")
                    append(pair.localCandidateId ?: "<empty>")
                    append(" remoteCandidateId=")
                    append(pair.remoteCandidateId ?: "<empty>")
                    append(" rttMs=")
                    append(pair.currentRoundTripTime?.let { it * 1000.0 } ?: "<empty>")
                    append(" bytesSent=")
                    append(pair.bytesSent ?: "<empty>")
                    append(" bytesReceived=")
                    append(pair.bytesReceived ?: "<empty>")
                    append(' ')
                    append(formatCandidateStats("local", pair.localCandidate))
                    append(' ')
                    append(formatCandidateStats("remote", pair.remoteCandidate))
                },
            )
            if ((pair.localCandidate?.type?.equals("relay", ignoreCase = true) == true) ||
                (pair.remoteCandidate?.type?.equals("relay", ignoreCase = true) == true)
            ) {
                logIceEvent("当前连接使用 TURN relay")
            }
        }
    }

    private fun logCandidatePairStats(reason: String) {
        val peerConnection = peerConnection ?: run {
            logIceEvent("candidatePairStats reason=$reason result=peerConnectionNull")
            return
        }
        peerConnection.getStats { report ->
            val statsMap = report.statsMap
            val statsValues = statsMap.values.toList()
            logIceEvent(
                buildString {
                    append("candidatePairStats reason=")
                    append(reason)
                    append(" statsCount=")
                    append(statsValues.size)
                    append(" typeHistogram=")
                    append(formatStatsTypeHistogram(statsValues))
                },
            )
            logInboundRtpStats(reason, statsMap)
            logCodecStats(reason, statsMap)
            logDtlsAndCertificateStats(reason, statsMap)
            logMediaActivity(reason, statsMap)
            logStatsSamples(reason, statsValues)
            val candidatePairs = statsValues
                .filter { isCandidatePairStats(it) }
                .sortedWith(
                    compareByDescending<org.webrtc.RTCStats> {
                        it.booleanMember("selected") == true
                    }.thenByDescending {
                        it.booleanMember("nominated") == true
                    }.thenBy {
                        it.stringMember("state").orEmpty()
                    },
                )
            logIceEvent("candidatePairStats reason=$reason pairCount=${candidatePairs.size}")
            candidatePairs.take(12).forEachIndexed { index, pairStats ->
                val localCandidateId = pairStats.stringMember("localCandidateId")
                    ?: pairStats.stringMember("googLocalCandidateId")
                val remoteCandidateId = pairStats.stringMember("remoteCandidateId")
                    ?: pairStats.stringMember("googRemoteCandidateId")
                val local = localCandidateId?.let { findCandidateStats(statsMap, it) }
                val remote = remoteCandidateId?.let { findCandidateStats(statsMap, it) }
                logIceEvent(
                    buildString {
                        append("candidatePairStats pairIndex=")
                        append(index)
                        append(" pairId=")
                        append(pairStats.id)
                        append(" state=")
                        append(pairStats.stringMember("state") ?: "<empty>")
                        append(" selected=")
                        append(pairStats.booleanMember("selected") ?: "<empty>")
                        append(" nominated=")
                        append(pairStats.booleanMember("nominated") ?: "<empty>")
                        append(" writable=")
                        append(pairStats.booleanMember("writable") ?: "<empty>")
                        append(" bytesSent=")
                        append(pairStats.longMember("bytesSent") ?: "<empty>")
                        append(" bytesReceived=")
                        append(pairStats.longMember("bytesReceived") ?: "<empty>")
                        append(" rttMs=")
                        append(pairStats.doubleMember("currentRoundTripTime")?.let { it * 1000.0 } ?: "<empty>")
                        append(" totalRoundTripTimeMs=")
                        append(pairStats.doubleMember("totalRoundTripTime")?.let { it * 1000.0 } ?: "<empty>")
                        append(" requestsSent=")
                        append(pairStats.longMember("requestsSent") ?: "<empty>")
                        append(" requestsReceived=")
                        append(pairStats.longMember("requestsReceived") ?: "<empty>")
                        append(" responsesSent=")
                        append(pairStats.longMember("responsesSent") ?: "<empty>")
                        append(" responsesReceived=")
                        append(pairStats.longMember("responsesReceived") ?: "<empty>")
                        append(' ')
                        append(formatCandidateStats("local", local))
                        append(' ')
                        append(formatCandidateStats("remote", remote))
                    },
                )
            }
            if (candidatePairs.isEmpty()) {
                val transportStats = statsValues.filter { isTransportStats(it) }
                transportStats.take(8).forEachIndexed { index, transport ->
                    logIceEvent(
                        buildString {
                            append("candidatePairStats transportIndex=")
                            append(index)
                            append(" transportId=")
                            append(transport.id)
                            append(" type=")
                            append(transport.type ?: "<empty>")
                            append(" selectedCandidatePairId=")
                            append(transport.stringMember("selectedCandidatePairId") ?: "<empty>")
                            append(" activeCandidatePairId=")
                            append(transport.stringMember("activeCandidatePairId") ?: "<empty>")
                            append(" dtlsState=")
                            append(transport.stringMember("dtlsState") ?: "<empty>")
                            append(" iceRole=")
                            append(transport.stringMember("iceRole") ?: "<empty>")
                            append(" bytesSent=")
                            append(transport.longMember("bytesSent") ?: "<empty>")
                            append(" bytesReceived=")
                            append(transport.longMember("bytesReceived") ?: "<empty>")
                            append(" memberKeys=")
                            append(statsMemberKeysSummary(transport))
                        },
                    )
                }
            }
        }
    }

    private fun findSelectedCandidatePair(report: RTCStatsReport): SelectedCandidatePairDetails? {
        val statsMap = report.statsMap
        val pairStats = statsMap.values.firstOrNull { stats ->
            isCandidatePairStats(stats) &&
                (stats.booleanMember("selected") == true ||
                    stats.booleanMember("nominated") == true ||
                    stats.stringMember("state")?.equals("succeeded", ignoreCase = true) == true)
        } ?: statsMap.values.firstOrNull { stats ->
            isCandidatePairStats(stats) &&
                stats.stringMember("state")?.equals("succeeded", ignoreCase = true) == true
        } ?: statsMap.values.firstOrNull { stats ->
            isTransportStats(stats) &&
                !stats.stringMember("selectedCandidatePairId").isNullOrBlank()
        } ?: return null
        val candidatePairStats = if (isTransportStats(pairStats)) {
            val pairId = pairStats.stringMember("selectedCandidatePairId")
                ?: pairStats.stringMember("activeCandidatePairId")
            if (pairId.isNullOrBlank()) {
                return null
            }
            statsMap[pairId] ?: statsMap.values.firstOrNull {
                it.id == pairId && isCandidatePairStats(it)
            } ?: return null
        } else {
            pairStats
        }
        val localCandidateId = candidatePairStats.stringMember("localCandidateId")
            ?: candidatePairStats.stringMember("googLocalCandidateId")
        val remoteCandidateId = candidatePairStats.stringMember("remoteCandidateId")
            ?: candidatePairStats.stringMember("googRemoteCandidateId")
        return SelectedCandidatePairDetails(
            pairId = candidatePairStats.id,
            localCandidateId = localCandidateId,
            remoteCandidateId = remoteCandidateId,
            currentRoundTripTime = candidatePairStats.doubleMember("currentRoundTripTime"),
            bytesSent = candidatePairStats.longMember("bytesSent"),
            bytesReceived = candidatePairStats.longMember("bytesReceived"),
            localCandidate = localCandidateId?.let { findCandidateStats(statsMap, it) },
            remoteCandidate = remoteCandidateId?.let { findCandidateStats(statsMap, it) },
        )
    }

    private fun findCandidateStats(
        statsMap: Map<String, org.webrtc.RTCStats>,
        candidateId: String,
    ): CandidateStatsDetails? {
        val stats = statsMap[candidateId] ?: statsMap.values.firstOrNull { it.id == candidateId }
            ?: return null
        return CandidateStatsDetails(
            id = stats.id,
            type = stats.stringMember("candidateType")
                ?: stats.stringMember("type")
                ?: stats.type,
            protocol = stats.stringMember("protocol")
                ?: stats.stringMember("relayProtocol"),
            ip = stats.stringMember("ip")
                ?: stats.stringMember("address"),
            port = stats.intMember("port"),
            relatedAddress = stats.stringMember("relatedAddress")
                ?: stats.stringMember("raddr"),
            relatedPort = stats.intMember("relatedPort")
                ?: stats.intMember("rport"),
            foundation = stats.stringMember("foundation"),
            priority = stats.longMember("priority"),
            tcpType = stats.stringMember("tcpType"),
        )
    }

    private fun formatCandidateStats(label: String, candidate: CandidateStatsDetails?): String {
        return if (candidate == null) {
            "$label Candidate=<empty>"
        } else {
            buildString {
                append(label)
                append("Candidate={id=")
                append(candidate.id)
                append(",type=")
                append(candidate.type ?: "<empty>")
                append(",protocol=")
                append(candidate.protocol ?: "<empty>")
                append(",ip=")
                append(candidate.ip ?: "<empty>")
                append(",port=")
                append(candidate.port ?: "<empty>")
                append(",relatedAddress=")
                append(candidate.relatedAddress ?: "<empty>")
                append(",relatedPort=")
                append(candidate.relatedPort ?: "<empty>")
                append(",foundation=")
                append(candidate.foundation ?: "<empty>")
                append(",priority=")
                append(candidate.priority ?: "<empty>")
                append(",tcpType=")
                append(candidate.tcpType ?: "<empty>")
                append("}")
            }
        }
    }

    private fun logStatsSamples(reason: String, statsValues: List<org.webrtc.RTCStats>) {
        statsValues
            .sortedBy { it.id }
            .take(12)
            .forEachIndexed { index, stats ->
                logIceEvent(
                    buildString {
                        append("candidatePairStats sampleIndex=")
                        append(index)
                        append(" reason=")
                        append(reason)
                        append(" id=")
                        append(stats.id)
                        append(" type=")
                        append(stats.type ?: "<empty>")
                        append(" memberKeys=")
                        append(statsMemberKeysSummary(stats))
                    },
                )
            }
    }

    /**
     * 输出 inbound-rtp 的实际数值（之前只打印 memberKeys），用于区分：
     * 包没到 / 帧到了但解不出 / 解码器在等关键帧（firCount/pliCount 上涨）。
     */
    private fun logInboundRtpStats(
        reason: String,
        statsMap: Map<String, org.webrtc.RTCStats>,
    ) {
        statsMap.values
            .filter { isInboundRtpStats(it) }
            .sortedBy { it.id }
            .forEach { stats ->
                val codec = stats.stringMember("codecId")?.let { statsMap[it] }
                val mediaType = stats.stringMember("mediaType")
                    ?: if (stats.id.contains("V", ignoreCase = true)) "video" else "audio"
                val bytesReceived = stats.longMember("bytesReceived") ?: 0L
                if (!firstInboundMediaPacketLogged && bytesReceived > 0L) {
                    firstInboundMediaPacketLogged = true
                    logIceEvent(
                        "inboundMediaFirstPacket " +
                            "id=${stats.id} mediaType=$mediaType " +
                            "ssrc=${stats.stringMember("ssrc") ?: "<empty>"} " +
                            "bytesReceived=$bytesReceived reason=$reason",
                    )
                }
                logIceEvent(
                    buildString {
                        append("inboundRtp reason=")
                        append(reason)
                        append(" id=")
                        append(stats.id)
                        append(" mediaType=")
                        append(mediaType)
                        append(" ssrc=")
                        append(stats.stringMember("ssrc") ?: "<empty>")
                        append(" codecId=")
                        append(stats.stringMember("codecId") ?: "<empty>")
                        append(" codec=")
                        append(codec?.stringMember("mimeType") ?: "<empty>")
                        append(" payloadType=")
                        append(codec?.longMember("payloadType") ?: "<empty>")
                        append(" bytesReceived=")
                        append(stats.longMember("bytesReceived") ?: "<empty>")
                        append(" headerBytesReceived=")
                        append(stats.longMember("headerBytesReceived") ?: "<empty>")
                        append(" packetsReceived=")
                        append(stats.longMember("packetsReceived") ?: "<empty>")
                        append(" packetsLost=")
                        append(stats.longMember("packetsLost") ?: "<empty>")
                        append(" packetsDiscarded=")
                        append(stats.longMember("packetsDiscarded") ?: "<empty>")
                        append(" jitterMs=")
                        append(stats.doubleMember("jitter")?.let { "%.1f".format(it * 1000.0) } ?: "<empty>")
                        append(" jitterBufferDelay=")
                        append(stats.doubleMember("jitterBufferDelay") ?: "<empty>")
                        append(" jitterBufferEmittedCount=")
                        append(stats.longMember("jitterBufferEmittedCount") ?: "<empty>")
                        append(" framesReceived=")
                        append(stats.longMember("framesReceived") ?: "<empty>")
                        append(" framesAssembledFromMultiplePackets=")
                        append(stats.longMember("framesAssembledFromMultiplePackets") ?: "<empty>")
                        append(" framesDecoded=")
                        append(stats.longMember("framesDecoded") ?: "<empty>")
                        append(" framesDropped=")
                        append(stats.longMember("framesDropped") ?: "<empty>")
                        append(" keyFramesDecoded=")
                        append(stats.longMember("keyFramesDecoded") ?: "<empty>")
                        append(" firCount=")
                        append(stats.longMember("firCount") ?: "<empty>")
                        append(" pliCount=")
                        append(stats.longMember("pliCount") ?: "<empty>")
                        append(" nackCount=")
                        append(stats.longMember("nackCount") ?: "<empty>")
                        append(" freezeCount=")
                        append(stats.longMember("freezeCount") ?: "<empty>")
                        append(" pauseCount=")
                        append(stats.longMember("pauseCount") ?: "<empty>")
                        append(" lastPacketReceivedTimestamp=")
                        append(stats.doubleMember("lastPacketReceivedTimestamp") ?: "<empty>")
                        append(" frameWidth=")
                        append(stats.longMember("frameWidth") ?: "<empty>")
                        append(" frameHeight=")
                        append(stats.longMember("frameHeight") ?: "<empty>")
                        append(" fps=")
                        append(stats.doubleMember("framesPerSecond") ?: "<empty>")
                        append(" totalSamplesReceived=")
                        append(stats.longMember("totalSamplesReceived") ?: "<empty>")
                        append(" concealedSamples=")
                        append(stats.longMember("concealedSamples") ?: "<empty>")
                        append(" concealmentEvents=")
                        append(stats.longMember("concealmentEvents") ?: "<empty>")
                        append(" interruptionCount=")
                        append(stats.longMember("interruptionCount") ?: "<empty>")
                        append(" delayedPacketOutageSamples=")
                        append(stats.longMember("delayedPacketOutageSamples") ?: "<empty>")
                        append(" audioLevel=")
                        append(stats.doubleMember("audioLevel") ?: "<empty>")
                    },
                )
            }
    }

    /**
     * 输出接收器侧注册的 codec 统计（mimeType/payloadType/channels/clockRate/fmtp），
     * 用来核对 App 实际把协商出的 PT/codec 关联到了哪条接收流。
     */
    private fun logCodecStats(
        reason: String,
        statsMap: Map<String, org.webrtc.RTCStats>,
    ) {
        statsMap.values
            .filter {
                val type = it.type?.lowercase(Locale.US).orEmpty()
                type == "codec" || type == "googcodec"
            }
            .sortedBy { it.id }
            .forEach { stats ->
                logIceEvent(
                    buildString {
                        append("codecStats reason=")
                        append(reason)
                        append(" id=")
                        append(stats.id)
                        append(" transportId=")
                        append(stats.stringMember("transportId") ?: "<empty>")
                        append(" mimeType=")
                        append(stats.stringMember("mimeType") ?: "<empty>")
                        append(" payloadType=")
                        append(stats.longMember("payloadType") ?: "<empty>")
                        append(" channels=")
                        append(stats.longMember("channels") ?: "<empty>")
                        append(" clockRate=")
                        append(stats.longMember("clockRate") ?: "<empty>")
                        append(" sdpFmtpLine=")
                        append(stats.stringMember("sdpFmtpLine") ?: "<empty>")
                    },
                )
            }
    }

    /**
     * DTLS 状态与本地/远端证书指纹，用于核对 answer 的 a=fingerprint 是否一致。
     */
    private fun logDtlsAndCertificateStats(
        reason: String,
        statsMap: Map<String, org.webrtc.RTCStats>,
    ) {
        val transport = statsMap.values.firstOrNull { isTransportStats(it) }
        if (transport != null) {
            logIceEvent(
                buildString {
                    append("dtlsStats reason=")
                    append(reason)
                    append(" dtlsState=")
                    append(transport.stringMember("dtlsState") ?: "<empty>")
                    append(" iceRole=")
                    append(transport.stringMember("iceRole") ?: "<empty>")
                    append(" selectedCandidatePairId=")
                    append(transport.stringMember("selectedCandidatePairId") ?: "<empty>")
                    append(" bytesSent=")
                    append(transport.longMember("bytesSent") ?: "<empty>")
                    append(" bytesReceived=")
                    append(transport.longMember("bytesReceived") ?: "<empty>")
                },
            )
        }
        statsMap.values
            .filter {
                val type = it.type?.lowercase(Locale.US).orEmpty()
                type == "certificate" || type == "googcertificate"
            }
            .sortedBy { it.id }
            .forEach { cert ->
                logIceEvent(
                    buildString {
                        append("certificateStats reason=")
                        append(reason)
                        append(" id=")
                        append(cert.id)
                        append(" fingerprintAlgorithm=")
                        append(cert.stringMember("fingerprintAlgorithm") ?: "<empty>")
                        append(" fingerprint=")
                        append(cert.stringMember("fingerprint") ?: "<empty>")
                        append(" base64CertificateLength=")
                        append(cert.stringMember("base64Certificate")?.length ?: "<empty>")
                    },
                )
            }
    }

    /**
     * 网络层（candidate-pair/transport）字节 vs 媒体层（inbound-rtp）字节的对比：
     * 直接回答"设备推的数据 App 网络层收到了没有、有没有进到媒体接收器"。
     */
    private fun logMediaActivity(
        reason: String,
        statsMap: Map<String, org.webrtc.RTCStats>,
    ) {
        val pairBytesReceived = statsMap.values
            .filter { isCandidatePairStats(it) }
            .maxOfOrNull { it.longMember("bytesReceived") ?: 0L } ?: 0L
        val transportBytesReceived = statsMap.values
            .filter { isTransportStats(it) }
            .maxOfOrNull { it.longMember("bytesReceived") ?: 0L } ?: 0L
        val inbound = statsMap.values.filter { isInboundRtpStats(it) }
        val videoInbound = inbound.filter { it.id.contains("V", ignoreCase = true) }
        val audioInbound = inbound.filter { it.id.contains("A", ignoreCase = true) }
        val videoBytes = videoInbound.sumOf { it.longMember("bytesReceived") ?: 0L }
        val videoFramesDecoded = videoInbound.sumOf { it.longMember("framesDecoded") ?: 0L }
        val audioBytes = audioInbound.sumOf { it.longMember("bytesReceived") ?: 0L }
        val audioSamples = audioInbound.sumOf { it.longMember("totalSamplesReceived") ?: 0L }
        logIceEvent(
            "mediaActivity reason=$reason " +
                "pairBytesReceived=$pairBytesReceived " +
                "transportBytesReceived=$transportBytesReceived " +
                "inboundVideoBytes=$videoBytes inboundVideoFramesDecoded=$videoFramesDecoded " +
                "inboundAudioBytes=$audioBytes inboundAudioSamples=$audioSamples",
        )
        if (!mediaDemuxMismatchLogged &&
            remoteDescriptionSet &&
            pairBytesReceived >= 16_384L &&
            videoBytes == 0L &&
            audioBytes == 0L
        ) {
            mediaDemuxMismatchLogged = true
            logIceEvent(
                "mediaDemuxMismatch networkLayerReceives=${pairBytesReceived}B " +
                    "but inbound-rtp video/audio bytes=0 — 设备推的 UDP 载荷未进入协商的媒体流（SSRC/PT/封装不匹配）",
            )
        }
    }

    private fun isInboundRtpStats(stats: org.webrtc.RTCStats): Boolean {
        val type = stats.type?.lowercase(Locale.US).orEmpty()
        return type == "inbound-rtp" || type == "googinboundrtp"
    }

    private fun scheduleIceCheckingTimeoutIfNeeded() {
        if (iceCheckingTimeoutScheduled) return
        iceCheckingTimeoutScheduled = true
        mainHandler.postDelayed(iceCheckingTimeoutRunnable, ICE_CHECKING_TIMEOUT_MS)
    }

    private fun cancelIceCheckingTimeout() {
        if (!iceCheckingTimeoutScheduled) return
        iceCheckingTimeoutScheduled = false
        mainHandler.removeCallbacks(iceCheckingTimeoutRunnable)
    }

    private fun formatStatsTypeHistogram(statsValues: List<org.webrtc.RTCStats>): String {
        return statsValues
            .groupingBy { it.type?.lowercase(Locale.US) ?: "<empty>" }
            .eachCount()
            .entries
            .sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key })
            .joinToString(",") { "${it.key}:${it.value}" }
    }

    private fun statsMemberKeysSummary(stats: org.webrtc.RTCStats, limit: Int = 12): String {
        val keys = stats.getMembers().keys.sorted()
        return if (keys.isEmpty()) {
            "<empty>"
        } else {
            keys.take(limit).joinToString("|") + if (keys.size > limit) "|..." else ""
        }
    }

    private fun isCandidatePairStats(stats: org.webrtc.RTCStats): Boolean {
        val type = stats.type?.lowercase(Locale.US).orEmpty()
        return type == "candidate-pair" ||
            type == "googcandidatepair" ||
            type.contains("candidate-pair") ||
            type.contains("candidatepair")
    }

    private fun isTransportStats(stats: org.webrtc.RTCStats): Boolean {
        val type = stats.type?.lowercase(Locale.US).orEmpty()
        return type == "transport" || type.contains("transport")
    }

    private fun candidateDetails(candidate: Map<String, Any?>?): String {
        val value = candidate?.get("candidate")?.toString().orEmpty()
        if (value.isBlank()) return "candidate=<empty>"
        val parsed = parseCandidateDetails(value)
        return buildString {
            append("candidateRaw=")
            append(value)
            append(' ')
            append("candidateType=")
            append(parsed.candidateType ?: "unknown")
            append(' ')
            append("candidateProtocol=")
            append(parsed.protocol ?: "unknown")
            append(' ')
            append("candidateAddress=")
            append(parsed.address?.let(::maskCandidateAddress) ?: "unknown")
            append(' ')
            append("candidatePort=")
            append(parsed.port ?: "unknown")
            append(' ')
            append("foundation=")
            append(parsed.foundation ?: "unknown")
            append(' ')
            append("priority=")
            append(parsed.priority ?: "unknown")
            append(' ')
            append("relatedAddress=")
            append(parsed.relatedAddress?.let(::maskCandidateAddress) ?: "unknown")
            append(' ')
            append("relatedPort=")
            append(parsed.relatedPort ?: "unknown")
            append(' ')
            append("tcpType=")
            append(parsed.tcpType ?: "unknown")
            append(' ')
            append("sdpMid=")
            append(candidate?.get("sdpMid"))
            append(' ')
            append("sdpMLineIndex=")
            append(candidate?.get("sdpMLineIndex"))
            append(' ')
            append("candidateLength=")
            append(value.length)
        }
    }

    private fun parseCandidateDetails(value: String): CandidateDetails {
        val tokens = value.trim().split(Regex("\\s+"))
        val foundation = tokens.getOrNull(0)?.substringAfter("candidate:", "")
            ?.takeIf { it.isNotBlank() }
        val component = tokens.getOrNull(1)
        val protocol = tokens.getOrNull(2)
        val priority = tokens.getOrNull(3)?.toLongOrNull()
        val address = tokens.getOrNull(4)
        val port = tokens.getOrNull(5)?.toIntOrNull()
        val typeIndex = tokens.indexOf("typ")
        val candidateType = tokens.getOrNull(typeIndex + 1)
        val relatedAddress = tokens.indexOf("raddr").takeIf { it >= 0 }?.let { tokens.getOrNull(it + 1) }
        val relatedPort = tokens.indexOf("rport").takeIf { it >= 0 }?.let { tokens.getOrNull(it + 1)?.toIntOrNull() }
        val tcpType = tokens.indexOf("tcptype").takeIf { it >= 0 }?.let { tokens.getOrNull(it + 1) }
        return CandidateDetails(
            raw = value,
            foundation = foundation,
            component = component,
            protocol = protocol,
            priority = priority,
            address = address,
            port = port,
            candidateType = candidateType,
            relatedAddress = relatedAddress,
            relatedPort = relatedPort,
            tcpType = tcpType,
        )
    }

    private fun maskSecret(secret: String?): String {
        val value = secret.orEmpty()
        if (value.isBlank()) return "<empty>"
        if (value.length <= 8) return "***${value.takeLast(1)}"
        return "${value.take(4)}***${value.takeLast(4)}"
    }

    private fun candidateSummary(candidate: Map<String, Any?>?): String {
        return candidateDetails(candidate)
    }

    private fun sdpSummary(sdp: String?): String {
        val value = sdp.orEmpty()
        val lines = value.lineSequence().count { it.isNotBlank() }
        return "sdpLength=${value.length} " +
            "sdpLines=$lines " +
            "hasVideo=${value.contains("m=video")} " +
            "hasAudio=${value.contains("m=audio")} " +
            "hasH264=${value.contains("H264/90000", ignoreCase = true) || value.contains("H264", ignoreCase = true)} " +
            "hasH265=${value.contains("H265/90000", ignoreCase = true) || value.contains("H265", ignoreCase = true)} " +
            "hasPcma=${value.contains("PCMA/8000", ignoreCase = true) || value.contains("PCMA", ignoreCase = true)} " +
            "hasPcmu=${value.contains("PCMU/8000", ignoreCase = true) || value.contains("PCMU", ignoreCase = true)} " +
            "hasG711A=${value.contains("G711A", ignoreCase = true)} " +
            "hasRecvonly=${value.contains("a=recvonly")} " +
            "hasRelayCandidate=${value.contains(" typ relay", ignoreCase = true)} " +
            "hasCandidate=${value.contains("a=candidate")}"
    }

    private fun redactSdpForLog(sdp: String): String {
        return sdp
            .replace("\r\n", "\n")
            .lineSequence()
            .map { line ->
                when {
                    line.startsWith("a=ice-pwd:", ignoreCase = true) -> "a=ice-pwd:<redacted>"
                    line.startsWith("a=ice-ufrag:", ignoreCase = true) -> "a=ice-ufrag:<redacted>"
                    line.startsWith("a=fingerprint:", ignoreCase = true) -> {
                        val parts = line.split(Regex("\\s+"), limit = 2)
                        "${parts.firstOrNull().orEmpty()} <redacted>"
                    }
                    line.startsWith("a=candidate:", ignoreCase = true) -> redactCandidateLine(line)
                    line.startsWith("c=IN IP4 ", ignoreCase = true) ||
                        line.startsWith("c=IN IP6 ", ignoreCase = true) -> redactConnectionLine(line)
                    else -> line
                }
            }
            .joinToString("\\n")
    }

    private fun redactCandidateLine(line: String): String {
        val tokens = line.trim().split(Regex("\\s+")).toMutableList()
        if (tokens.size > 4) {
            tokens[4] = maskCandidateAddress(tokens[4])
        }
        val relatedAddressIndex = tokens.indexOf("raddr")
        if (relatedAddressIndex >= 0 && relatedAddressIndex + 1 < tokens.size) {
            tokens[relatedAddressIndex + 1] = maskCandidateAddress(tokens[relatedAddressIndex + 1])
        }
        return tokens.joinToString(" ")
    }

    private fun redactConnectionLine(line: String): String {
        val tokens = line.trim().split(Regex("\\s+")).toMutableList()
        if (tokens.size >= 3) {
            tokens[tokens.lastIndex] = maskCandidateAddress(tokens.last())
        }
        return tokens.joinToString(" ")
    }


    private fun logSdpNegotiationFallback(media: StartWebRtcMedia?) {
        if (!(options["enableLog"] as? Boolean ?: false)) return
        val rawVideoCodec = media?.videoCodec()
        val rawVideoWidth = media?.videoWidth()
        val rawVideoHeight = media?.videoHeight()
        val rawVideoFps = media?.videoFps()
        val rawVideoBitrateKbps = media?.videoBitrateKbps()
        val rawVideoClockRate = media?.videoClockRate()
        val rawVideoFmtp = media?.videoFmtp()
        val rawAudioEnabled = media?.audioEnabled()
        val rawAudioCodec = media?.audioCodec()
        val rawAudioPayloadType = media?.audioPayloadType()
        val rawAudioClockRate = media?.audioClockRate()
        val rawAudioChannels = media?.audioChannels()
        val rawAudioBitsPerSample = media?.audioBitsPerSample()
        val fallbackReasons = mutableListOf<String>()

        val videoCodec = resolveVideoCodec(media)
        val videoWidth = rawVideoWidth ?: DEFAULT_VIDEO_WIDTH
        val videoHeight = rawVideoHeight ?: DEFAULT_VIDEO_HEIGHT
        val videoFps = rawVideoFps ?: DEFAULT_VIDEO_FPS
        val videoBitrateKbps = rawVideoBitrateKbps ?: DEFAULT_VIDEO_BITRATE_KBPS
        val videoClockRate = rawVideoClockRate ?: DEFAULT_VIDEO_CLOCK_RATE
        val videoFmtp = resolveVideoFmtp(media, videoCodec)
        if (rawVideoCodec.isNullOrBlank()) {
            fallbackReasons += "Video.Codec=$videoCodec(default)"
        } else if (!rawVideoCodec.equals(videoCodec, ignoreCase = true)) {
            fallbackReasons += "Video.Codec=${rawVideoCodec}->$videoCodec"
        }
        if (rawVideoFmtp.isNullOrBlank()) {
            fallbackReasons += "Video.Fmtp=default"
        }
        if (rawVideoWidth == null) fallbackReasons += "Video.Width=$videoWidth(default)"
        if (rawVideoHeight == null) fallbackReasons += "Video.Height=$videoHeight(default)"
        if (rawVideoFps == null) fallbackReasons += "Video.FPS=$videoFps(default)"
        if (rawVideoBitrateKbps == null) {
            fallbackReasons += "Video.BitrateKbps=$videoBitrateKbps(default)"
        }
        if (rawVideoClockRate == null) fallbackReasons += "Video.ClockRate=$videoClockRate(default)"

        val audioEnabled = resolveAudioEnabled(media)
        if (rawAudioEnabled == null) {
            fallbackReasons += "Audio.Enabled=$audioEnabled(request/default)"
        }
        val audioCodec = resolveAudioCodec(media)
        if (rawAudioCodec.isNullOrBlank()) {
            fallbackReasons += "Audio.Codec=$audioCodec(default)"
        } else if (rawAudioCodec.equals("PCM16", ignoreCase = true) ||
            rawAudioCodec.equals("AAC", ignoreCase = true)
        ) {
            fallbackReasons += "Audio.Codec=${rawAudioCodec}(unsupported by WebRTC)->$audioCodec"
        } else if (!rawAudioCodec.equals("G711A", ignoreCase = true) &&
            !rawAudioCodec.equals("G711U", ignoreCase = true)
        ) {
            fallbackReasons += "Audio.Codec=${rawAudioCodec}->$audioCodec"
        }
        val audioPayloadType = resolveAudioPayloadType(media)
        if (rawAudioPayloadType == null) {
            fallbackReasons += "Audio.PayloadType=$audioPayloadType(default)"
        }
        val audioClockRate = resolveAudioClockRate(media)
        if (rawAudioClockRate == null) {
            fallbackReasons += "Audio.ClockRate=$audioClockRate(default)"
        }
        val audioChannels = resolveAudioChannels(media)
        if (rawAudioChannels == null) {
            fallbackReasons += "Audio.Channels=$audioChannels(default)"
        }
        val audioBitsPerSample = rawAudioBitsPerSample ?: DEFAULT_AUDIO_BITS_PER_SAMPLE
        if (rawAudioBitsPerSample == null) {
            fallbackReasons += "Audio.BitsPerSample=$audioBitsPerSample(default)"
        }

        Log.i(
            NATIVE_LOG_TAG,
            buildString {
                append("playerId=")
                append(playerId)
                append(" sdpNegotiation ")
                append("source=")
                append(if (media == null) "default" else "media")
                append(" video={codec=")
                append(videoCodec)
                append(",width=")
                append(videoWidth)
                append(",height=")
                append(videoHeight)
                append(",fps=")
                append(videoFps)
                append(",bitrateKbps=")
                append(videoBitrateKbps)
                append(",clockRate=")
                append(videoClockRate)
                append(",fmtp=")
                append(videoFmtp)
                append("} audio={enabled=")
                append(audioEnabled)
                append(",codec=")
                append(audioCodec)
                append(",payloadType=")
                append(audioPayloadType)
                append(",clockRate=")
                append(audioClockRate)
                append(",channels=")
                append(audioChannels)
                append(",bitsPerSample=")
                append(audioBitsPerSample)
                append("} ")
                append("mediaPresent=")
                append(media != null)
                append(" fallbacks=")
                append(if (fallbackReasons.isEmpty()) "none" else fallbackReasons.joinToString(","))
            },
        )
    }


    private fun applyPlaybackMute() {
        remoteAudioTrack?.setEnabled(!muted)
        audioDeviceModule?.setSpeakerMute(muted)
    }

    private fun applyTalkEnabled() {
        // 对讲开启：解除麦克风静音并启动录音通路，WebRTC 内部把 16 位 PCM 按
        // SDP 协商的音频编码（PCMA/PCMU/OPUS）编码后经 RTP 上行；关闭立即停止发送，
        // 不关闭 PeerConnection，直播下行不受影响。
        localAudioTrack?.setEnabled(talkEnabled)
        if (talkEnabled) {
            // 防御性恢复：建链时 WebRTC 自动启动的录音若初始化失败，录音状态会卡死
            // （"InitRecording called twice without StopRecording"），后续无法再启动。
            // 开启对讲时先关闭再开启录音通路，强制 StopRecording → 重新 InitRecording。
            audioDeviceModule?.setMicrophoneMute(true)
            peerConnection?.setAudioRecording(false)
            mainHandler.postDelayed(
                {
                    if (talkEnabled) {
                        audioDeviceModule?.setMicrophoneMute(false)
                        peerConnection?.setAudioRecording(true)
                    }
                },
                TALK_AUDIO_RESTART_DELAY_MS,
            )
        } else {
            audioDeviceModule?.setMicrophoneMute(true)
            peerConnection?.setAudioRecording(false)
        }
    }

    private fun applySpeakerRoute() {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return
        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val preferredType = if (speakerEnabled) {
                AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
            } else {
                AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
            }
            val device = audioManager.availableCommunicationDevices
                .firstOrNull { it.type == preferredType }
            if (device != null) {
                audioManager.setCommunicationDevice(device)
            } else if (!speakerEnabled) {
                audioManager.clearCommunicationDevice()
            }
        } else {
            @Suppress("DEPRECATION")
            audioManager.isSpeakerphoneOn = speakerEnabled
        }
    }

    private fun buildIceServers(): List<PeerConnection.IceServer> {
        return iceServers.flatMap { entry ->
            entry.urls.map { url ->
                val builder = PeerConnection.IceServer.builder(url)
                if (url.startsWith("turn:", ignoreCase = true) ||
                    url.startsWith("turns:", ignoreCase = true)
                ) {
                    entry.credential?.let {
                        builder.setUsername(it)
                        builder.setPassword(it)
                    }
                }
                builder.createIceServer()
            }
        }
    }

    private fun buildIceCandidate(candidate: Map<String, Any?>): IceCandidate {
        val sdp = candidate["candidate"]?.toString()
            ?: throw IllegalArgumentException("candidate.candidate is required.")
        val sdpMid = candidate["sdpMid"]?.toString()
        val mLineIndex = when (val value = candidate["sdpMLineIndex"]) {
            is Number -> value.toInt()
            is String -> value.toIntOrNull()
            else -> null
        } ?: throw IllegalArgumentException("candidate.sdpMLineIndex is required.")
        return IceCandidate(sdpMid, mLineIndex, sdp)
    }

    private fun awaitSdp(create: (SdpObserver) -> Unit): SessionDescription {
        var error: Throwable? = null
        var description: SessionDescription? = null
        val latch = CountDownLatch(1)
        create(
            object : SdpObserver {
                override fun onCreateSuccess(sdp: SessionDescription) {
                    description = sdp
                    latch.countDown()
                }

                override fun onSetSuccess() = Unit

                override fun onCreateFailure(errorMessage: String) {
                    error = IllegalStateException(errorMessage)
                    latch.countDown()
                }

                override fun onSetFailure(errorMessage: String) = Unit
            },
        )
        if (!latch.await(10, TimeUnit.SECONDS)) {
            throw IllegalStateException("Timed out creating offer SDP.")
        }
        error?.let { throw it }
        return description ?: throw IllegalStateException("Offer SDP was null.")
    }

    private fun awaitVoid(action: (SdpObserver) -> Unit) {
        var error: Throwable? = null
        val latch = CountDownLatch(1)
        action(
            object : SdpObserver {
                override fun onCreateSuccess(sdp: SessionDescription) = Unit

                override fun onSetSuccess() {
                    latch.countDown()
                }

                override fun onCreateFailure(errorMessage: String) = Unit

                override fun onSetFailure(errorMessage: String) {
                    error = IllegalStateException(errorMessage)
                    latch.countDown()
                }
            },
        )
        if (!latch.await(10, TimeUnit.SECONDS)) {
            throw IllegalStateException("Timed out waiting for SDP operation.")
        }
        error?.let { throw it }
    }

    private inner class NativePlaybackSession(
        private val config: PlaybackConfig,
        private val request: PlaybackRequest,
        private val tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
    ) {
        private val executor = Executors.newSingleThreadExecutor()
        private val heartbeatExecutor = Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "webrtc-talk-heartbeat").apply { isDaemon = true }
        }
        @Volatile
        private var stopped = false
        @Volatile
        private var mqttClient: NativeMqttClient? = null
        @Volatile
        private var sessionInfo: NativeSessionInfo? = null
        @Volatile
        private var stage: String = "idle"
        @Volatile
        private var pendingTalk: PendingTalkSignal? = null
        @Volatile
        private var talkTimeoutTask: ScheduledFuture<*>? = null
        @Volatile
        private var heartbeatTask: ScheduledFuture<*>? = null
        @Volatile
        private var trafficTracker: WebrtcMediaTrafficTracker? = null

        fun start() {
            executor.execute {
                runCatching { runPlayback() }.onFailure { error ->
                    // 会话内任何阶段失败（MQTT 建连/join 超时/TURN 拒绝/SDP 失败…）
                    // 都必须留痕：此前只回事件不打日志，logcat 全静默，线上只能看到
                    // 「不起流」而无法定位阶段。
                    Log.w(
                        NATIVE_LOG_TAG,
                        "playerId=$playerId session failed stage=$stage " +
                            "error=${error.message ?: error::class.java.simpleName}",
                    )
                    if (stage.startsWith("mqtt")) {
                        // 连接已坏（多为切网络后的半开 TCP，订阅报 Broken pipe）：
                        // 丢掉池里的这条连接，下一次重试才会重建。
                        WebRtcMqttPool.discard(mqttClient)
                    }
                    if (!stopped) {
                        emit(
                            mapOf(
                                "event" to "error",
                                "playerId" to playerId,
                                "code" to signalingFailureCode(error, "PLAYBACK_FAILED"),
                                "message" to (error.message ?: "Native playback failed."),
                                "stage" to stage,
                                "stackTrace" to error.stackTraceToString(),
                            ),
                        )
                    }
                }
            }
        }

        fun stop() {
            stopped = true
            // 先取 sessionInfo：只有会话已建立（拿到 SessionID）才需要通知服务端回收。
            val session = sessionInfo
            // PC 仍存活时先补发最后一次媒体流量快照，再由外层销毁连接。
            trafficTracker?.flushFinalAndStop()
            trafficTracker = null
            stopHeartbeat()
            talkTimeoutTask?.cancel(false)
            talkTimeoutTask = null
            val pending = pendingTalk
            pendingTalk = null
            if (pending != null) {
                pending.onResult(
                    TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话已结束，对讲未生效。"),
                )
            }
            // 参考单目 SDK 的 DISCONNECT 语义：先告诉设备立即释放会话，再关本地 MQTT。
            // 只调服务端 stop 接口时设备收不到通知，只能等“替换最老会话”或 ICE 超时
            // （约 30s），回看/直播反复切换就会把设备会话槽占满。
            val disconnectClient = mqttClient
            if (session != null && disconnectClient != null) {
                // MQTT publish 是网络 I/O，stop() 在主线程调用，直接发会抛
                // NetworkOnMainThreadException（真机日志 11-02 已证实）。信封在主线程拼好，
                // 发送放到 daemon 线程并最多等 400ms，确保 disconnect 先于 MQTT 关闭发出。
                val disconnectPayload = runCatching {
                    buildSignalEnvelope(
                        type = "disconnect",
                        messageId = "disconnect-${System.currentTimeMillis()}",
                        sessionId = session.sessionId,
                        userId = session.userId,
                    )
                }.getOrNull()
                if (disconnectPayload != null) {
                    val disconnectThread = Thread(
                        {
                            runCatching {
                                // 平台已验证会转发 ControlWebRTCPlayback：Action=stop 让设备立刻关会话
                                val stopSignalId = "stop-$playerId-${System.currentTimeMillis()}"
                                disconnectClient.publish(
                                    session.publishTopic,
                                    buildPlaybackControlEnvelope(
                                        action = "stop",
                                        messageId = stopSignalId,
                                        commandId = stopSignalId,
                                        sessionId = session.sessionId,
                                    ),
                                )
                            }
                            runCatching {
                                disconnectClient.publish(
                                    session.publishTopic,
                                    disconnectPayload,
                                )
                                if (config.enableLog) {
                                    Log.i(
                                        NATIVE_LOG_TAG,
                                        "playerId=$playerId signal=publish_disconnect " +
                                            "sessionId=${maskSecretForLog(session.sessionId)}",
                                    )
                                }
                            }.onFailure { error ->
                                Log.w(
                                    NATIVE_LOG_TAG,
                                    "playerId=$playerId publish disconnect failed: " +
                                        "${error.message ?: error::class.java.simpleName}",
                                )
                            }
                        },
                        "webrtc-live-disconnect",
                    )
                    disconnectThread.isDaemon = true
                    disconnectThread.start()
                    runCatching { disconnectThread.join(400L) }
                }
            }
            WebRtcMqttPool.release(mqttClient)
            mqttClient = null
            executor.shutdownNow()
            heartbeatExecutor.shutdownNow()
            // 直播正常退出：通知服务端立即删除 Redis 会话，避免残留额度导致马上
            // 重开报 WEBRTC_SESSION_USER_BUSY。请求放 daemon 线程、不阻塞播放器
            // 销毁；失败只打日志不回抛（异常退出仍由服务端 TTL + 清扫器兜底）。
            if (session != null) {
                val stopThread = Thread(
                    {
                        postWebRtcLiveStop(
                            baseUrl = config.baseUrl,
                            request = request,
                            tokenProvider = tokenProvider,
                            sessionId = session.sessionId,
                            connectTimeoutMs = config.connectTimeoutMs,
                        )
                    },
                    "webrtc-live-stop",
                )
                stopThread.isDaemon = true
                stopThread.start()
            }
        }

        /// ICE 建连成功：让统计组件立刻取快照建立基线（短会话也能完整计量）。
        fun notifyWebRtcConnected() {
            trafficTracker?.onWebRtcConnected()
        }

        /// 发送 talk 开关信令，并等待设备回复确认（开启/关闭都要以回复为准）。
        ///
        /// 同一时间只允许一个未完成的 talk 请求；重复点击会先被拒绝，避免状态不同步。
        fun setTalk(enabled: Boolean, onResult: (TalkSignalResult) -> Unit) {
            try {
                executor.execute {
                    if (stopped) {
                        onResult(
                            TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话已结束。"),
                        )
                        return@execute
                    }
                    if (pendingTalk != null) {
                        onResult(
                            TalkSignalResult.Failure(
                                "TALK_PENDING",
                                "上一次对讲切换尚未完成，请稍候再试。",
                            ),
                        )
                        return@execute
                    }
                    val session = sessionInfo
                    val client = mqttClient
                    if (session == null || client == null) {
                        onResult(
                            TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话尚未建立。"),
                        )
                        return@execute
                    }
                    val messageId = newWebRtcMessageId("sig-talk")
                    pendingTalk = PendingTalkSignal(enabled, messageId, onResult)
                    if (config.enableLog) {
                        Log.i(
                            NATIVE_LOG_TAG,
                            "playerId=$playerId signal=publish_talk enabled=$enabled " +
                                "messageId=${maskSecretForLog(messageId)}",
                        )
                    }
                    client.publish(
                        session.publishTopic,
                        buildSignalEnvelope(
                            type = "talk",
                            messageId = messageId,
                            sessionId = session.sessionId,
                            userId = session.userId,
                            enabled = enabled,
                        ),
                    )
                    val timeoutMs = config.signalingTimeoutMs
                    talkTimeoutTask?.cancel(false)
                    talkTimeoutTask = heartbeatExecutor.schedule(
                        {
                            val pendingRequest = pendingTalk
                            if (pendingRequest != null &&
                                pendingRequest.messageId == messageId
                            ) {
                                pendingTalk = null
                                talkTimeoutTask = null
                                pendingRequest.onResult(
                                    TalkSignalResult.Failure(
                                        "TALK_TIMEOUT",
                                        "设备对讲响应超时，请确认直播正常后重试。",
                                    ),
                                )
                            }
                        },
                        timeoutMs.toLong(),
                        TimeUnit.MILLISECONDS,
                    )
                }
            } catch (error: java.util.concurrent.RejectedExecutionException) {
                onResult(
                    TalkSignalResult.Failure("TALK_UNAVAILABLE", "直播会话已结束。"),
                )
            }
        }

        private fun handleTalkReply(message: NativeSignalMessage) {
            val pending = pendingTalk ?: return
            // 相同 MessageID 的重复/过期回复按幂等丢弃；MessageID 不匹配也不属于当前请求。
            val result = evaluateTalkReply(
                expectedMessageId = pending.messageId,
                requestedEnabled = pending.enabled,
                message = message,
            ) ?: return
            pendingTalk = null
            talkTimeoutTask?.cancel(false)
            talkTimeoutTask = null
            pending.onResult(result)
        }

        /// 编码对齐失败等场景下向设备补发 talk(Enabled=false)，保持设备侧开关与 App 一致。
        /// 不等待回复：设备收到即关闭下行接收，直播不受影响。
        fun closeTalkSilently() {
            try {
                executor.execute {
                    if (stopped) return@execute
                    val session = sessionInfo ?: return@execute
                    val client = mqttClient ?: return@execute
                    runCatching {
                        client.publish(
                            session.publishTopic,
                            buildSignalEnvelope(
                                type = "talk",
                                messageId = newWebRtcMessageId("sig-talk"),
                                sessionId = session.sessionId,
                                userId = session.userId,
                                enabled = false,
                            ),
                        )
                    }
                }
            } catch (error: java.util.concurrent.RejectedExecutionException) {
                // 会话已结束，无需补发关闭信令。
            }
        }

        private fun startHeartbeat() {
            stopHeartbeat()
            heartbeatTask = heartbeatExecutor.scheduleAtFixedRate(
                {
                    if (stopped) return@scheduleAtFixedRate
                    val session = sessionInfo
                    val client = mqttClient
                    if (session == null || client == null) return@scheduleAtFixedRate
                    runCatching {
                        client.publish(
                            session.publishTopic,
                            buildSignalEnvelope(
                                type = "ping",
                                messageId = newWebRtcMessageId(TALK_PING_MESSAGE_ID_PREFIX),
                                sessionId = session.sessionId,
                                userId = session.userId,
                            ),
                        )
                    }.onFailure { error ->
                        // 心跳失败不重试：下一条心跳会继续续期，MQTT 断开另有错误事件。
                        Log.w(
                            NATIVE_LOG_TAG,
                            "playerId=$playerId signal=heartbeat_publish_failed " +
                                "error=${error.message ?: error::class.java.simpleName}",
                        )
                    }
                },
                TALK_HEARTBEAT_INTERVAL_MS,
                TALK_HEARTBEAT_INTERVAL_MS,
                TimeUnit.MILLISECONDS,
            )
        }

        private fun stopHeartbeat() {
            heartbeatTask?.cancel(false)
            heartbeatTask = null
        }

        fun publishLocalIceCandidate(candidate: IceCandidate) {
            val session = sessionInfo ?: return
            val client = mqttClient ?: return
            if (stopped) return
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId signal=publish_local_candidate " +
                        candidateSummary(
                            mapOf(
                                "candidate" to candidate.sdp,
                                "sdpMid" to candidate.sdpMid,
                                "sdpMLineIndex" to candidate.sdpMLineIndex,
                            ),
                        ),
                )
            }
            client.publish(
                session.publishTopic,
                buildSignalEnvelope(
                    type = "candidate",
                    messageId = newWebRtcMessageId("sig-candidate"),
                    sessionId = session.sessionId,
                    userId = session.userId,
                    candidate = mapOf(
                        "candidate" to candidate.sdp,
                        "sdpMid" to candidate.sdpMid,
                        "sdpMLineIndex" to candidate.sdpMLineIndex,
                    ),
                ),
            )
        }

        private fun runPlayback() {
            // 没有 App 下发的用户级信令账号就不建流：不再回退任何写死账号，
            // 缺失时由这里打 error 日志并中止（stage 会带进失败事件）。
            stage = "mqttCredentials"
            val (mqttUsername, mqttPassword) =
                requireSignalingMqttCredentials(config, NATIVE_LOG_TAG, playerId)
            emitState("creatingSession")
            stage = "startWebRtcSession"
            val session = startWebRtcSession()
            sessionInfo = session
            // 是否上报以后端会话级 TrafficReport 为准：relay+client 或 p2p 由 App 统计；
            // relay 会话上报时对端是平台，Path 固定 turn，避免污染 direct 直连口径。
            trafficTracker?.flushFinalAndStop()
            trafficTracker = if (shouldReportWebrtcMediaTraffic(session.mode, session.trafficReport)) {
                WebrtcMediaTrafficTracker(
                    baseUrl = config.baseUrl,
                    request = request,
                    tokenProvider = tokenProvider,
                    logTag = NATIVE_LOG_TAG,
                    collectSnapshot = this@NativeWebRtcPlayer::collectMediaTrafficSnapshot,
                    sessionId = session.sessionId,
                    pathOverride = resolveWebrtcMediaTrafficPathOverride(session.mode),
                ).also { tracker ->
                    tracker.onMediaStall = { idleMs ->
                        if (!stopped) {
                            Log.w(
                                NATIVE_LOG_TAG,
                                "playerId=$playerId media stall idleMs=$idleMs, reconnecting",
                            )
                            emit(
                                mapOf(
                                    "event" to "error",
                                    "playerId" to playerId,
                                    "code" to "MEDIA_STALL",
                                    "message" to "no media for ${idleMs}ms",
                                ),
                            )
                        }
                    }
                    tracker.start()
                }
            } else {
                null
            }
            logIceEvent(
                buildString {
                    append("sessionReady stunUrl=")
                    append(session.stunUrl ?: "<empty>")
                    append(" turnUrl=")
                    append(session.turnUrl)
                    append(" turnRealm=")
                    append(session.turnRealm ?: "<empty>")
                    append(" turnToken=")
                    append(maskSecret(session.turnToken))
                    append(" iceServers=")
                    append(session.iceServers.size)
                    append(" mediaPresent=")
                    append(session.media != null)
                },
            )
            emit(
                mapOf(
                    "event" to "sessionReady",
                    "playerId" to playerId,
                    "session" to buildMap<String, Any?> {
                        put("userId", session.userId)
                        put("sessionId", session.sessionId)
                        put("accessToken", session.accessToken)
                        put("mqttUrl", session.mqttUrl)
                        put("publishTopic", session.publishTopic)
                        put("subscribeTopic", session.subscribeTopic)
                        put("stunUrl", session.stunUrl)
                        put("turnUrl", session.turnUrl)
                        put("turnRealm", session.turnRealm)
                        put("mode", session.mode)
                        put("trafficReport", session.trafficReport)
                        put("publishSessionId", session.publishSessionId)
                        put("iceServers", session.iceServers.map { it.toJson() })
                        put("media", session.media?.toJson())
                    },
                ),
            )
            emitState("connectingMqtt")
            stage = "mqttConnect"
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId mqttConnect begin url=${session.mqttUrl} " +
                        "clientId=${config.mqttClientId ?: "<auto>"}",
                )
            }
            val mqttKey = WebRtcMqttPool.key(
                session.mqttUrl,
                mqttUsername,
                config.mqttClientId,
            )
            val obtained = WebRtcMqttPool.obtain(mqttKey) {
                NativeMqttClient(
                    mqttUrl = session.mqttUrl,
                    clientId = config.mqttClientId,
                    username = mqttUsername,
                    password = mqttPassword,
                    connectTimeoutMs = config.connectTimeoutMs,
                    onMessage = { _, _ -> },
                    onError = { error ->
                        if (!stopped) {
                            emit(
                                mapOf(
                                    "event" to "error",
                                    "playerId" to playerId,
                                    "code" to "MQTT_ERROR",
                                    "message" to error.message,
                                    "stackTrace" to error.stackTraceToString(),
                                ),
                            )
                        }
                    },
                )
            }
            val client = obtained.first
            mqttClient = client
            val reusedMqtt = obtained.second
            // 复用连接时清掉上一次会话遗留的信令计数，避免误判 joined。
            client.resetSignalLatches()
            client.setMessageHandler { _, payload ->
                handleSignalMessage(session, payload)
            }
            if (!reusedMqtt) {
                client.connect()
            }
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId mqttConnect ${if (reusedMqtt) "reused" else "success"}",
                )
            }
            stage = "mqttSubscribe"
            client.subscribe(session.subscribeTopic)
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId mqttSubscribe topic=${session.subscribeTopic}",
                )
            }
            emitState("joining")
            stage = "mqttJoin"
            client.publish(
                session.publishTopic,
                buildSignalEnvelope(
                    type = "join",
                    messageId = newWebRtcMessageId("sig-join-app"),
                    sessionId = session.sessionId,
                    accessToken = session.accessToken,
                    userId = session.userId,
                ),
            )
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId mqttJoin published topic=${session.publishTopic}",
                )
            }
            client.awaitMessage("joined", config.signalingTimeoutMs, session.sessionId)
            if (config.enableLog) {
                Log.i(NATIVE_LOG_TAG, "playerId=$playerId mqttJoined received")
            }
            // 信令会话已加入，开始 30s 心跳续期；退出直播页时随 stop() 停止。
            startHeartbeat()
            emitState("waitingPeer")
            stage = "waitPeerJoined"
            client.awaitMessage("peer_joined", config.signalingTimeoutMs, session.sessionId)
            if (stopped) return
            if (config.enableLog) {
                Log.i(NATIVE_LOG_TAG, "playerId=$playerId mqttPeerJoined received")
            }

            stage = "attachRenderer"
            val effectiveIceServers = session.iceServers.takeIf { it.isNotEmpty() }
                ?: config.iceServers
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId iceServers " +
                        "source=${if (session.iceServers.isNotEmpty()) "session" else "config"} " +
                        "count=${effectiveIceServers.size}",
                )
            }
            runOnMainThreadSync {
                start(
                    effectiveIceServers,
                    session.media,
                    session.sessionId,
                    session.turnUrl,
                    session.turnToken,
                    session.turnRealm,
                    mapOf(
                        "audio" to request.audio,
                        "streamId" to request.streamId,
                        "enableLog" to config.enableLog,
                    ),
                )
            }
            emitState("creatingOffer")
            stage = "createOffer"
            val offer = createOffer()
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId signal=publish_offer ${sdpSummary(offer)}",
                )
            }
            stage = "publishOffer"
            client.publish(
                session.publishTopic,
                buildSignalEnvelope(
                    type = "offer",
                    messageId = newWebRtcMessageId("sig-offer"),
                    sessionId = session.sessionId,
                    userId = session.userId,
                    sdp = offer,
                ),
            )
            emitState("connectingWebRtc")
            stage = "awaitAnswer"
        }

        private fun startWebRtcSession(): NativeSessionInfo {
            val accessToken = tokenProvider(config.baseUrl, request)
            val url = URL(
                coalballpetGatewayUrl(config.baseUrl, "/device/media/webrtc/start"),
            )
            val readTimeoutMs = (request.timeoutMs + START_WEBRTC_READ_TIMEOUT_BUFFER_MS)
                .coerceAtLeast(config.signalingTimeoutMs + START_WEBRTC_READ_TIMEOUT_BUFFER_MS)
            val startMs = System.currentTimeMillis()
            val connection = (url.openConnection() as java.net.HttpURLConnection).apply {
                connectTimeout = config.connectTimeoutMs
                readTimeout = readTimeoutMs
                requestMethod = "POST"
                doInput = true
                doOutput = true
                setRequestProperty("Authorization", "Bearer $accessToken")
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Content-Type", "application/json")
            }
            val body = JSONObject(
                mapOf(
                    "CompanyId" to request.companyId,
                    "ProductId" to request.productId,
                    "License" to request.license,
                    "UserID" to request.userId,
                    "CamID" to request.camId,
                    "StreamID" to request.streamId,
                    "Audio" to request.audio,
                    "TimeoutMs" to request.timeoutMs,
                ).toMutableMap().apply {
                    // 老版本不传 Mode：仅分享/多观众场景走平台汇聚 relay。
                    request.mode?.let { put("Mode", it) }
                },
            )
            val requestBody = body.toString()
            val requestBytes = requestBody.toByteArray(StandardCharsets.UTF_8)
            connection.setFixedLengthStreamingMode(requestBytes.size)
            Log.i(
                NATIVE_LOG_TAG,
                "HTTP StartWebRTC begin url=$url connectTimeoutMs=${config.connectTimeoutMs} " +
                    "readTimeoutMs=$readTimeoutMs requestTimeoutMs=${request.timeoutMs} " +
                    "body=${redactStartWebRtcRequestBody(requestBody)}",
            )
            connection.outputStream.use { output -> output.write(requestBytes) }
            val responseCode = try {
                connection.responseCode
            } catch (error: Throwable) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "HTTP StartWebRTC responseCode failed elapsedMs=${System.currentTimeMillis() - startMs} " +
                        "error=${error.message ?: error::class.java.simpleName}",
                )
                throw error
            }
            val responseStream = if (responseCode in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream ?: connection.inputStream
            }
            val responseBody = responseStream.bufferedReader().use { it.readText() }
            Log.i(
                NATIVE_LOG_TAG,
                "HTTP StartWebRTC response statusCode=$responseCode " +
                    "elapsedMs=${System.currentTimeMillis() - startMs} bodyLength=${responseBody.length}",
            )
            if (responseCode !in 200..299) {
                throw IllegalStateException(
                    "StartWebRTC HTTP $responseCode: ${responseBody.take(300)}",
                )
            }
            val json = JSONObject(responseBody)
            val code = json.optInt("Code", -1)
            if (code != 0) {
                throw IllegalStateException(
                    json.optString("ErrMsg", "StartWebRTC returned Code $code."),
                )
            }
            val bodyJson = json.optJSONObject("Body")
                ?: throw IllegalStateException("StartWebRTC response Body must be a JSON object.")
            val stunIp = readOptionalJsonString(bodyJson, "StunIP", "StunIp", "stunIP", "stunIp")
            val stunPort = readOptionalJsonInt(bodyJson, "StunPort", "StunPORT", "stunPort")
            val turnUrl = readOptionalJsonString(bodyJson, "TurnURL", "TurnUrl", "turnURL", "turnUrl")
                ?: throw IllegalStateException("StartWebRTC response Body.TurnURL is required.")
            val turnToken = readOptionalJsonString(bodyJson, "TurnToken", "TurnTOKEN", "turnToken")
                ?: throw IllegalStateException("StartWebRTC response Body.TurnToken is required.")
            val turnRealm = readOptionalJsonString(bodyJson, "TurnRealm", "Turnrealm", "turnRealm")
            val media = parseStartWebRtcMedia(readOptionalJsonValue(bodyJson, "Media", "media"))
            return NativeSessionInfo(
                userId = requireString(bodyJson, "UserID"),
                sessionId = requireString(bodyJson, "SessionID"),
                accessToken = requireString(bodyJson, "AccessToken"),
                mqttUrl = requireString(bodyJson, "MqttURL"),
                publishTopic = requireString(bodyJson, "PublishTopic"),
                subscribeTopic = requireString(bodyJson, "SubscribeTopic"),
                stunUrl = buildStunUrl(stunIp, stunPort),
                turnUrl = turnUrl,
                turnToken = turnToken,
                turnRealm = turnRealm,
                mode = readOptionalJsonString(bodyJson, "Mode", "mode"),
                trafficReport = readOptionalJsonString(bodyJson, "TrafficReport", "trafficReport"),
                publishSessionId = readOptionalJsonString(
                    bodyJson,
                    "PublishSessionID",
                    "PublishSessionId",
                    "publishSessionId",
                ),
                iceServers = buildIceServers(stunIp, stunPort, turnUrl, turnToken),
                media = media,
            )
        }

        private fun handleSignalMessage(session: NativeSessionInfo, payload: String) {
            if (stopped) return
            val message = parseSignalMessage(payload)
            if (message.sessionId != session.sessionId) return
            mqttClient?.markSignalType(message.type, session.sessionId)
            recordSignalLog(
                "signal message type=${message.type} messageId=${message.messageId} seqId=${message.seqId} " +
                    "${sdpSummary(message.sdp)} ${candidateSummary(message.candidate)}",
            )
            if (config.enableLog) {
                Log.i(
                    NATIVE_LOG_TAG,
                    "playerId=$playerId signal=received type=${message.type} " +
                        "messageId=${message.messageId} " +
                        "${sdpSummary(message.sdp)} " +
                        candidateSummary(message.candidate),
                )
            }
            when (message.type) {
                "joined" -> {
                    emit(
                        mapOf(
                            "event" to "stateChanged",
                            "playerId" to playerId,
                            "state" to "joining",
                        ),
                    )
                }
                "peer_joined" -> {
                    emit(
                        mapOf(
                            "event" to "peerJoined",
                            "playerId" to playerId,
                            "payload" to message.toEnvelope(),
                        ),
                    )
                }
                "answer" -> {
                    message.sdp?.let {
                        setRemoteAnswer(it)
                        if (config.enableLog) {
                            Log.i(
                                NATIVE_LOG_TAG,
                                "playerId=$playerId signal=set_remote_answer_success " +
                                    sdpSummary(it),
                            )
                        }
                    }
                }
                "candidate" -> {
                    message.candidate?.let {
                        addIceCandidate(message)
                        if (config.enableLog) {
                            Log.i(
                                NATIVE_LOG_TAG,
                                "playerId=$playerId signal=add_remote_candidate_dispatched " +
                                    candidateSummary(it),
                            )
                        }
                    }
                }
                "talk" -> handleTalkReply(message)
                "pong" -> {
                    // 心跳续期成功确认；无需处理，下一条心跳继续续期。
                    mqttClient?.markSignalType("pong")
                }
                "error" -> {
                    // 服务端错误回复（如未 join 等）；若正在等对讲回复则按失败处理。
                    if (pendingTalk != null) {
                        handleTalkReply(message)
                    }
                }
            }
        }
    }

    private data class NativeSessionInfo(
        val userId: String,
        val sessionId: String,
        val accessToken: String,
        val mqttUrl: String,
        val publishTopic: String,
        val subscribeTopic: String,
        val stunUrl: String?,
        val turnUrl: String,
        val turnToken: String,
        val turnRealm: String?,
        val mode: String?,
        val trafficReport: String?,
        val publishSessionId: String?,
        val iceServers: List<IceServerConfig>,
        val media: StartWebRtcMedia?,
    )

    private fun emitState(state: String) {
        markState(state)
    }
}

internal data class NativeSignalMessage(
    val seqId: String?,
    val type: String,
    val messageId: String,
    val sessionId: String,
    val userId: String?,
    val accessToken: String?,
    val sdp: String?,
    val candidate: Map<String, Any?>?,
    val code: Int?,
    val errMsg: String?,
    val enabled: Boolean?,
    val audioDecoder: TalkAudioDecoder?,
) {
    fun toEnvelope(): Map<String, Any?> {
        return mapOf(
            "SeqID" to newWebRtcSeqId(),
            "Code" to 0,
            "ErrMsg" to "",
            "FuncName" to "WebRTCSignal",
            "Body" to buildMap<String, Any?> {
                put("Type", type)
                put("MessageID", messageId)
                put("SessionID", sessionId)
                userId?.let { put("UserID", it) }
                accessToken?.let { put("AccessToken", it) }
                sdp?.let { put("SDP", it) }
                candidate?.let { put("Candidate", it) }
                enabled?.let { put("Enabled", it) }
                audioDecoder?.let {
                    put(
                        "AudioDecoder",
                        buildMap<String, Any?> {
                            put("Codec", it.codec)
                            put("SampleRate", it.sampleRate)
                            put("Channels", it.channels)
                            put("BitsPerSample", it.bitsPerSample)
                        },
                    )
                }
            },
        )
    }
}

/// 设备对讲开启回复中的音频解码能力，App 按此编码发送。
internal data class TalkAudioDecoder(
    val codec: String,
    val sampleRate: Int,
    val channels: Int,
    val bitsPerSample: Int,
) {
    companion object {
        fun fromJson(json: JSONObject?): TalkAudioDecoder? {
            val raw = json ?: return null
            val codec = raw.optString("Codec").takeIf { it.isNotBlank() } ?: return null
            return TalkAudioDecoder(
                codec = codec,
                sampleRate = raw.optInt("SampleRate", 0),
                channels = raw.optInt("Channels", 0),
                bitsPerSample = raw.optInt("BitsPerSample", 0),
            )
        }
    }
}

/// talk 开关信令的结果：成功以设备回复为准，失败携带 App 侧错误码。
internal sealed interface TalkSignalResult {
    data class Success(
        val enabled: Boolean,
        val audioDecoder: TalkAudioDecoder?,
    ) : TalkSignalResult

    data class Failure(
        val code: String,
        val message: String,
    ) : TalkSignalResult
}

/// 对讲前置条件：ICE 已建连且未进入失败/关闭状态。
/// `connected` 与 `completed` 均为可发送 talk 信令的稳态（completed 是收敛完成后的常态）。
/// 运行时状态来自枚举 `PeerConnection.IceConnectionState.name`（大写），这里大小写不敏感比较，
/// 避免枚举名与实际字符串大小写不一致导致已建连仍被误判为未就绪。
internal fun isIceReadyForTalk(state: String?): Boolean =
    state.equals("CONNECTED", ignoreCase = true) ||
        state.equals("COMPLETED", ignoreCase = true)

/// 一次未完成的 talk 开关请求；同一时间只允许一个在途请求。
private data class PendingTalkSignal(
    val enabled: Boolean,
    val messageId: String,
    val onResult: (TalkSignalResult) -> Unit,
)

/// 对讲请求在 ICE 未建连时的暂存项；连接就绪后由 NativeWebRtcPlayer 自动补发。
private data class PendingTalkWhenReady(
    val enabled: Boolean,
    val onResult: (TalkSignalResult) -> Unit,
)

/// 校验设备 talk 回复并生成结果；返回 `null` 表示与当前请求无关的重复/过期回复，
/// 按幂等丢弃。规则对齐全双工对讲协议：
/// - 必须回显请求的 MessageID，否则不属于当前请求；
/// - `Code == 0` 才算成功（缺失 Code 同样按失败处理）；
/// - `Enabled` 必须与请求一致，不一致回滚；
/// - 开启时 `AudioDecoder` 缺失或编码不支持（AAC 等不在协商列表）按失败处理。
internal fun evaluateTalkReply(
    expectedMessageId: String,
    requestedEnabled: Boolean,
    message: NativeSignalMessage,
): TalkSignalResult? {
    if (message.messageId != expectedMessageId) return null
    if (message.code != 0) {
        return TalkSignalResult.Failure(
            "TALK_NOT_SUPPORTED",
            message.errMsg ?: "设备不支持语音对讲。",
        )
    }
    if (message.enabled != requestedEnabled) {
        return TalkSignalResult.Failure(
            "TALK_STATE_MISMATCH",
            "设备对讲状态与请求不一致，已回滚。",
        )
    }
    if (requestedEnabled) {
        val decoder = message.audioDecoder
        if (decoder == null) {
            return TalkSignalResult.Failure(
                "TALK_NOT_SUPPORTED",
                "设备未声明对讲音频编码，不支持对讲。",
            )
        }
        val codec = decoder.codec.uppercase(Locale.US)
        if (codec != TALK_CODEC_PCMA &&
            codec != TALK_CODEC_PCMU &&
            codec != TALK_CODEC_OPUS
        ) {
            val reason = if (codec == TALK_CODEC_AAC) {
                "AAC 对讲编码当前版本暂不支持，无法开启对讲。"
            } else {
                "设备对讲编码 $codec 当前版本暂不支持，无法开启对讲。"
            }
            return TalkSignalResult.Failure("TALK_CODEC_UNSUPPORTED", reason)
        }
    }
    return TalkSignalResult.Success(requestedEnabled, message.audioDecoder)
}

internal fun buildSignalEnvelope(
    type: String,
    messageId: String,
    sessionId: String,
    accessToken: String? = null,
    userId: String? = null,
    sdp: String? = null,
    candidate: Map<String, Any?>? = null,
    enabled: Boolean? = null,
): String {
    val body = JSONObject().apply {
        put("Type", type)
        put("MessageID", messageId)
        put("SessionID", sessionId)
        accessToken?.let { put("AccessToken", it) }
        put("Role", "app")
        userId?.let { put("UserID", it) }
        sdp?.let { put("SDP", it) }
        candidate?.let { put("Candidate", JSONObject(it)) }
        enabled?.let { put("Enabled", it) }
    }
    return JSONObject().apply {
        put("SeqID", newWebRtcSeqId())
        put("Code", 0)
        put("ErrMsg", "")
        put("FuncName", "WebRTCSignal")
        put("Body", body)
    }.toString()
}


internal fun parseSignalMessage(payload: String): NativeSignalMessage {
    val json = JSONObject(payload)
    val body = json.optJSONObject("Body")
        ?: throw IllegalArgumentException("WebRTCSignal Body must be an object.")
    val candidateJson = body.optJSONObject("Candidate")
    val candidate = candidateJson?.keys()?.asSequence()?.associateWith { key ->
        candidateJson.get(key)
    }
    return NativeSignalMessage(
        seqId = json.opt("SeqID")?.takeUnless { it == JSONObject.NULL }?.toString(),
        type = requireString(body, "Type"),
        messageId = requireString(body, "MessageID"),
        sessionId = requireString(body, "SessionID"),
        userId = body.optString("UserID").takeIf { it.isNotEmpty() },
        accessToken = body.optString("AccessToken").takeIf { it.isNotEmpty() },
        sdp = body.optString("SDP").takeIf { it.isNotEmpty() },
        candidate = candidate,
        code = json.opt("Code")?.let { value ->
            when (value) {
                is Int -> value
                is Long -> value.toInt()
                is Double -> value.toInt()
                is String -> value.toIntOrNull()
                else -> null
            }
        },
        errMsg = json.optString("ErrMsg").takeIf { it.isNotEmpty() },
        enabled = when (val value = body.opt("Enabled")) {
            is Boolean -> value
            is Number -> value.toInt() != 0
            is String -> value.equals("true", ignoreCase = true)
            else -> null
        },
        audioDecoder = TalkAudioDecoder.fromJson(body.optJSONObject("AudioDecoder")),
    )
}

private fun requireString(json: JSONObject, key: String): String {
    val value = json.optString(key)
    if (value.isBlank()) {
        throw IllegalArgumentException("$key is required.")
    }
    return value
}

private fun buildIceServers(
    stunIp: String?,
    stunPort: Int?,
    turnUrl: String,
    turnToken: String,
): List<IceServerConfig> {
    val servers = mutableListOf<IceServerConfig>()
    if (!stunIp.isNullOrBlank() && stunPort != null && stunPort > 0) {
        servers += IceServerConfig(
            urls = listOf("stun:$stunIp:$stunPort"),
            credential = null,
        )
    }
    servers += IceServerConfig(
        urls = listOf(turnUrl),
        credential = turnToken,
    )
    return servers
}

private fun buildStunUrl(stunIp: String?, stunPort: Int?): String? {
    if (stunIp.isNullOrBlank() || stunPort == null || stunPort <= 0) return null
    return "stun:$stunIp:$stunPort"
}

private fun parseStartWebRtcMedia(raw: Any?): StartWebRtcMedia? {
    if (raw == null || raw == JSONObject.NULL) return null
    val media = raw as? JSONObject
        ?: throw IllegalStateException("StartWebRTC response Body.Media must be a JSON object.")
    return StartWebRtcMedia(media)
}

private fun readOptionalJsonString(json: JSONObject, vararg keys: String): String? {
    return readOptionalJsonValue(json, *keys)
        ?.toString()
        ?.takeIf { it.isNotBlank() }
}

private fun readOptionalJsonInt(json: JSONObject, vararg keys: String): Int? {
    val value = readOptionalJsonValue(json, *keys) ?: return null
    return when (value) {
        is Number -> value.toInt()
        is String -> value.toIntOrNull()
        else -> null
    }
}

private fun readOptionalJsonValue(json: JSONObject, vararg keys: String): Any? {
    for (key in keys) {
        if (json.has(key) && !json.isNull(key)) {
            return json.get(key)
        }
    }
    return null
}

internal fun applyMediaToOfferSdp(sdp: String?, media: StartWebRtcMedia?): String? {
    val value = sdp ?: return sdp
    val lines = value.replace("\r\n", "\n").split('\n').toMutableList()
    val sections = findSdpSections(lines)
    for (section in sections) {
        when (section.kind) {
            "video" -> rewriteVideoSection(lines, section, media)
            "audio" -> rewriteAudioSection(lines, section, media)
        }
    }
    return lines.joinToString("\r\n")
}

internal fun resolveVideoCodec(media: StartWebRtcMedia?): String {
    val codec = media?.videoCodec()?.takeIf { it.isNotBlank() } ?: return DEFAULT_VIDEO_CODEC
    return when (codec.uppercase(Locale.US)) {
        "H264", "AVC" -> "H264"
        "H265", "HEVC" -> "H265"
        else -> codec
    }
}

internal fun resolveVideoFmtp(media: StartWebRtcMedia?, codec: String): String {
    media?.videoFmtp()?.takeIf { it.isNotBlank() }?.let { return it }
    return if (codec.equals("H265", ignoreCase = true)) DEFAULT_H265_FMTP else DEFAULT_VIDEO_FMTP
}

internal fun resolveAudioEnabled(media: StartWebRtcMedia?): Boolean {
    return media?.audioEnabled() ?: DEFAULT_AUDIO_ENABLED
}

internal fun resolveAudioCodec(media: StartWebRtcMedia?): String {
    return when (media?.audioCodec()?.uppercase(Locale.US)) {
        "G711U" -> "PCMU"
        "G711A" -> "PCMA"
        "OPUS" -> "opus"
        // 未声明或无法识别的编码按 G711A→PCMA 默认回退（与文档契约一致）。
        else -> "PCMA"
    }
}

internal fun resolveAudioPayloadType(media: StartWebRtcMedia?): Int {
    val payloadType = media?.audioPayloadType()
    return when {
        payloadType != null -> payloadType
        resolveAudioCodec(media) == "PCMU" -> 0
        else -> DEFAULT_AUDIO_PAYLOAD_TYPE
    }
}

internal fun resolveAudioClockRate(media: StartWebRtcMedia?): Int {
    return media?.audioClockRate() ?: DEFAULT_AUDIO_CLOCK_RATE
}

internal fun resolveAudioChannels(media: StartWebRtcMedia?): Int {
    return media?.audioChannels() ?: DEFAULT_AUDIO_CHANNELS
}

private fun rewriteVideoSection(
    lines: MutableList<String>,
    section: SdpSection,
    media: StartWebRtcMedia?,
) {
    val codec = resolveVideoCodec(media).uppercase(Locale.US)
    if (codec !in SUPPORTED_VIDEO_CODECS) return
    val rtpMap = findRtpMapLine(lines, section, codec) ?: return
    val fmtp = resolveVideoFmtp(media, codec)
    replaceOrInsertFmtpLine(lines, section, rtpMap.payloadType, fmtp)
}

private fun rewriteAudioSection(
    lines: MutableList<String>,
    section: SdpSection,
    media: StartWebRtcMedia?,
) {
    if (!resolveAudioEnabled(media)) return
    val codec = resolveAudioCodec(media)
    // opus 保持 libwebrtc 标准 rtpmap（111/48000/2），与本地 RtpSender 参数一致；
    // 手工改写声道数/时钟会让 setLocalDescription 校验失败（Failed to set local
    // audio description recv parameters for m-section with mid='1'）。
    if (codec.equals("opus", ignoreCase = true)) return
    val rtpMap = findRtpMapLine(lines, section, codec) ?: return
    val payloadType = resolveAudioPayloadType(media)
    val clockRate = resolveAudioClockRate(media)
    val channels = resolveAudioChannels(media)
    lines[rtpMap.index] = buildRtpMapLine(payloadType, codec, clockRate, channels)
    if (payloadType != rtpMap.payloadType) {
        lines[section.start] = rewritePayloadList(lines[section.start], rtpMap.payloadType, payloadType)
        replacePayloadReferences(lines, section, rtpMap.payloadType, payloadType)
    }
}

private fun findSdpSections(lines: List<String>): List<SdpSection> {
    val sections = mutableListOf<SdpSection>()
    var startIndex = -1
    var kind = ""
    for (index in lines.indices) {
        val line = lines[index]
        if (!line.startsWith("m=")) continue
        if (startIndex >= 0) {
            sections += SdpSection(startIndex, index - 1, kind)
        }
        startIndex = index
        kind = when {
            line.startsWith("m=audio") -> "audio"
            line.startsWith("m=video") -> "video"
            else -> ""
        }
    }
    if (startIndex >= 0) {
        sections += SdpSection(startIndex, lines.lastIndex, kind)
    }
    return sections
}

private fun findRtpMapLine(
    lines: List<String>,
    section: SdpSection,
    codecName: String,
): RtpMapLine? {
    for (index in section.start..section.end) {
        val line = lines.getOrNull(index) ?: continue
        val match = RTPMAP_REGEX.matchEntire(line) ?: continue
        val codec = match.groupValues[2]
        if (!codec.equals(codecName, ignoreCase = true)) continue
        return RtpMapLine(
            index = index,
            payloadType = match.groupValues[1].toInt(),
            codec = codec,
            clockRate = match.groupValues[3].toIntOrNull(),
            channels = match.groupValues[4].toIntOrNull(),
        )
    }
    return null
}

private fun replaceOrInsertFmtpLine(
    lines: MutableList<String>,
    section: SdpSection,
    payloadType: Int,
    fmtp: String,
) {
    val existingIndex = (section.start..section.end).firstOrNull { index ->
        val line = lines.getOrNull(index) ?: return@firstOrNull false
        line.startsWith("a=fmtp:$payloadType ") || line == "a=fmtp:$payloadType"
    }
    val newLine = "a=fmtp:$payloadType $fmtp"
    if (existingIndex != null) {
        lines[existingIndex] = newLine
        return
    }
    val insertIndex = (section.start..section.end).firstOrNull { index ->
        lines.getOrNull(index)?.startsWith("a=rtpmap:") == true
    }?.plus(1) ?: (section.end + 1)
    lines.add(insertIndex.coerceAtMost(lines.size), newLine)
}

private fun rewritePayloadList(line: String, oldPayloadType: Int, newPayloadType: Int): String {
    val parts = line.split(" ").toMutableList()
    if (parts.size < 4) return line
    val payloads = parts.drop(3).filter { it.isNotBlank() }.toMutableList()
    val old = oldPayloadType.toString()
    val new = newPayloadType.toString()
    for (index in payloads.indices) {
        if (payloads[index] == old) {
            payloads[index] = new
        }
    }
    if (!payloads.contains(new)) {
        payloads.add(0, new)
    }
    return parts.take(3).joinToString(" ") + " " + payloads.distinct().joinToString(" ")
}

private fun replacePayloadReferences(
    lines: MutableList<String>,
    section: SdpSection,
    oldPayloadType: Int,
    newPayloadType: Int,
) {
    val old = oldPayloadType.toString()
    val new = newPayloadType.toString()
    for (index in section.start..section.end) {
        val line = lines.getOrNull(index) ?: continue
        if (line.startsWith("a=rtpmap:")) {
            continue
        }
        if (line.contains("a=fmtp:$old")) {
            lines[index] = line.replace("a=fmtp:$old", "a=fmtp:$new")
        }
    }
}

private fun buildRtpMapLine(
    payloadType: Int,
    codec: String,
    clockRate: Int,
    channels: Int?,
): String {
    return buildString {
        append("a=rtpmap:")
        append(payloadType)
        append(' ')
        append(codec)
        append('/')
        append(clockRate)
        if (channels != null && channels > 1) {
            append('/')
            append(channels)
        }
    }
}


private data class SdpSection(
    val start: Int,
    val end: Int,
    val kind: String,
)

private data class RtpMapLine(
    val index: Int,
    val payloadType: Int,
    val codec: String,
    val clockRate: Int?,
    val channels: Int?,
)

private data class CandidateDetails(
    val raw: String,
    val foundation: String?,
    val component: String?,
    val protocol: String?,
    val priority: Long?,
    val address: String?,
    val port: Int?,
    val candidateType: String?,
    val relatedAddress: String?,
    val relatedPort: Int?,
    val tcpType: String?,
)

private data class SelectedCandidatePairDetails(
    val pairId: String,
    val localCandidateId: String?,
    val remoteCandidateId: String?,
    val currentRoundTripTime: Double?,
    val bytesSent: Long?,
    val bytesReceived: Long?,
    val localCandidate: CandidateStatsDetails?,
    val remoteCandidate: CandidateStatsDetails?,
)

private data class CandidateStatsDetails(
    val id: String,
    val type: String?,
    val protocol: String?,
    val ip: String?,
    val port: Int?,
    val relatedAddress: String?,
    val relatedPort: Int?,
    val foundation: String?,
    val priority: Long?,
    val tcpType: String?,
)

private val RTPMAP_REGEX = Regex("^a=rtpmap:(\\d+)\\s+([^/\\s]+)(?:/(\\d+))(?:/(\\d+))?$")

private fun newWebRtcMessageId(prefix: String): String {
    return "$prefix-${System.currentTimeMillis()}-${UUID.randomUUID().toString().take(8)}"
}

private fun newWebRtcSeqId(): String {
    return System.currentTimeMillis().toString()
}

private fun maskCandidateAddress(value: String): String {
    val parts = value.split('.')
    if (parts.size == 4) {
        return "${parts[0]}.${parts[1]}.*.${parts[3]}"
    }
    return if (value.length <= 8) value else "${value.take(4)}***${value.takeLast(4)}"
}

private fun redactStartWebRtcRequestBody(body: String): String {
    return runCatching {
        val json = JSONObject(body)
        listOf("License", "UserID").forEach { key ->
            if (json.has(key) && !json.isNull(key)) {
                json.put(key, maskSecretForLog(json.optString(key)))
            }
        }
        json.toString()
    }.getOrElse {
        "<redact-failed length=${body.length}>"
    }
}

private fun maskSecretForLog(secret: String?): String {
    val value = secret.orEmpty()
    if (value.isBlank()) return "<empty>"
    if (value.length <= 8) return "***${value.takeLast(1)}"
    return "${value.take(4)}***${value.takeLast(4)}"
}

private fun org.webrtc.RTCStats.stringMember(key: String): String? {
    return getMembers()[key]?.toString()?.takeIf { it.isNotBlank() }
}

private fun org.webrtc.RTCStats.doubleMember(key: String): Double? {
    return when (val value = getMembers()[key]) {
        is Number -> value.toDouble()
        is String -> value.toDoubleOrNull()
        else -> null
    }
}

private fun org.webrtc.RTCStats.longMember(key: String): Long? {
    return when (val value = getMembers()[key]) {
        is Number -> value.toLong()
        is String -> value.toLongOrNull()
        else -> null
    }
}

private fun org.webrtc.RTCStats.intMember(key: String): Int? {
    return when (val value = getMembers()[key]) {
        is Number -> value.toInt()
        is String -> value.toIntOrNull()
        else -> null
    }
}

private fun org.webrtc.RTCStats.booleanMember(key: String): Boolean? {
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
