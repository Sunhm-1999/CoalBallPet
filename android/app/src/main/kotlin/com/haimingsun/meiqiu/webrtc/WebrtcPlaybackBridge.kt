package com.haimingsun.meiqiu.webrtc

import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.platform.PlatformViewRegistry
import org.json.JSONObject
import org.webrtc.AudioTrack
import org.webrtc.DefaultVideoDecoderFactory
import org.webrtc.DefaultVideoEncoderFactory
import org.webrtc.EglBase
import org.webrtc.IceCandidate
import org.webrtc.MediaConstraints
import org.webrtc.MediaStream
import org.webrtc.MediaStreamTrack
import org.webrtc.PeerConnection
import org.webrtc.PeerConnectionFactory
import org.webrtc.RendererCommon
import org.webrtc.RtpReceiver
import org.webrtc.RtpTransceiver
import org.webrtc.SdpObserver
import org.webrtc.SessionDescription
import org.webrtc.VideoTrack
import org.webrtc.audio.JavaAudioDeviceModule
import java.net.URL
import java.nio.charset.StandardCharsets
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/// WebRTC 引擎全局初始化（进程内仅一次）。
///
/// `PeerConnectionFactory.initialize()` 是进程级操作：直播与点播两条链路各自
/// 创建自己的 PeerConnectionFactory 实例，但引擎初始化只能执行一次；重复
/// initialize 会破坏 native 全局状态，导致后续 `createPeerConnection` 返回
/// null 并抛 "Unable to create PeerConnection"。
internal object WebRtcEngineInitializer {
    private val lock = Any()
    @Volatile
    private var initialized = false

    fun ensureInitialized(context: Context, enableLog: Boolean) {
        if (initialized) return
        synchronized(lock) {
            if (initialized) return
            val options = PeerConnectionFactory.InitializationOptions
                .builder(context.applicationContext)
                .createInitializationOptions()
            PeerConnectionFactory.initialize(options)
            org.webrtc.Logging.enableLogToDebugOutput(
                if (enableLog) {
                    org.webrtc.Logging.Severity.LS_INFO
                } else {
                    org.webrtc.Logging.Severity.LS_WARNING
                },
            )
            org.webrtc.Logging.enableLogThreads()
            org.webrtc.Logging.enableLogTimeStamps()
            initialized = true
        }
    }
}

/// 录像点播（StartRecord）专用原生桥。
///
/// 与实时直播完全独立：独立的 MethodChannel / EventChannel / 平台视图
/// （`webrtc_playback_player/*`）、独立的播放器实例与会话；仅复用底层
/// 基础设施（MQTT 客户端、设备 AccessToken、渲染器、SDP/信令工具）。
internal class WebrtcPlaybackBridge(
    private val applicationContext: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private val mainHandler: Handler by lazy { Handler(Looper.getMainLooper()) }
    private val nextPlayerId = AtomicInteger(1)
    private val players = ConcurrentHashMap<Int, NativeRecordPlaybackPlayer>()
    private val deviceAccessTokenProvider = DeviceAccessTokenProvider()
    private var eventSink: EventChannel.EventSink? = null

    fun register(
        binaryMessenger: BinaryMessenger,
        platformViewRegistry: PlatformViewRegistry,
    ) {
        val method = MethodChannel(binaryMessenger, PLAYBACK_METHOD_CHANNEL)
        method.setMethodCallHandler(this)
        methodChannel = method

        val event = EventChannel(binaryMessenger, PLAYBACK_EVENT_CHANNEL)
        event.setStreamHandler(this)
        eventChannel = event

        platformViewRegistry.registerViewFactory(
            PLAYBACK_VIEW_TYPE,
            WebrtcPlaybackViewFactory(applicationContext, players),
        )
    }

    fun dispose() {
        players.values.forEach { it.dispose() }
        players.clear()
        deviceAccessTokenProvider.shutdown()
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "createPlayer" -> {
                val playerId = nextPlayerId.getAndIncrement()
                players[playerId] = NativeRecordPlaybackPlayer(
                    applicationContext,
                    playerId,
                ) { event ->
                    postToMainThread { eventSink?.success(event) }
                }
                result.success(playerId)
            }
            "startRecordPlayback" -> playerCall(call, result) { player ->
                val config = parsePlaybackConfig(call.argument<Map<String, Any?>>("config"))
                val request = parsePlaybackRequest(call.argument<Map<String, Any?>>("request"))
                player.startRecordPlayback(config, request) { baseUrl, playbackRequest ->
                    deviceAccessTokenProvider.call(baseUrl, playbackRequest)
                }
                result.success(null)
            }
            "playbackControl" -> playerCall(call, result) { player ->
                player.sendRecordPlaybackControl(
                    action = call.argument<String>("action") ?: "",
                    startUtcMs = call.argument<Number>("startUtcMs")?.toLong() ?: 0L,
                    endUtcMs = call.argument<Number>("endUtcMs")?.toLong() ?: 0L,
                    positionUtcMs = call.argument<Number>("positionUtcMs")?.toLong() ?: 0L,
                )
                result.success(null)
            }
            "stop" -> playerCall(call, result) { player ->
                player.stop()
                result.success(null)
            }
            "dispose" -> {
                val playerId = call.argument<Int>("playerId")
                if (playerId != null) {
                    players.remove(playerId)?.dispose()
                }
                result.success(null)
            }
            "setMuted" -> playerCall(call, result) { player ->
                player.muted = call.argument<Boolean>("muted") ?: false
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

    private fun playerCall(
        call: MethodCall,
        result: MethodChannel.Result,
        block: (NativeRecordPlaybackPlayer) -> Unit,
    ) {
        val playerId = call.argument<Int>("playerId")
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
                "NATIVE_PLAYBACK_ERROR",
                t.message ?: "Unexpected native playback failure.",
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

    private companion object {
        const val PLAYBACK_METHOD_CHANNEL = "webrtc_playback_player/method"
        const val PLAYBACK_EVENT_CHANNEL = "webrtc_playback_player/events"
        const val PLAYBACK_VIEW_TYPE = "webrtc_playback_player/view"
    }
}

/// 点播播放器实例表（与直播 store 相互独立）。
internal class WebrtcPlaybackViewFactory(
    private val context: Context,
    private val players: ConcurrentHashMap<Int, NativeRecordPlaybackPlayer>,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(
        context: Context?,
        viewId: Int,
        args: Any?,
    ): PlatformView {
        val playerId = (args as? Map<*, *>)?.get("playerId") as? Int
        val player = playerId?.let { players[it] }
        return WebrtcPlaybackPlatformView(context ?: this.context, player)
    }
}

internal class WebrtcPlaybackPlatformView(
    context: Context,
    private val player: NativeRecordPlaybackPlayer?,
) : PlatformView {
    private val container = FrameLayout(context).apply {
        setBackgroundColor(Color.BLACK)
    }

    init {
        player?.container = container
    }

    override fun getView(): View = container

    override fun dispose() {
        if (player?.container === container) {
            player.container = null
        }
        container.removeAllViews()
    }
}

/// 点播专用精简播放器：只承载渲染、PeerConnection、offer/answer/ICE 与
/// 回放状态；不含对讲/直播诊断。音频 transceiver 固定 RECV_ONLY（点播不上行音频）。
internal class NativeRecordPlaybackPlayer(
    private val context: Context,
    val playerId: Int,
    val emit: (Map<String, Any?>) -> Unit,
) {
    var muted: Boolean = false
        set(value) {
            field = value
            applyPlaybackMute()
        }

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

    /// 本地 ICE candidate 回调（由会话设置，用于经 MQTT 上行）。
    var onLocalIceCandidate: ((IceCandidate) -> Unit)? = null

    private var iceServers: List<IceServerConfig> = emptyList()
    private var media: StartWebRtcMedia? = null
    private var options: Map<String, Any?> = emptyMap()
    private var peerConnectionFactory: PeerConnectionFactory? = null
    private var audioDeviceModule: JavaAudioDeviceModule? = null
    @Volatile
    private var peerConnection: PeerConnection? = null
    private var renderer: WebRtcTextureViewRenderer? = null
    private var eglBase: EglBase? = null
    private var videoTrack: VideoTrack? = null
    private var audioTransceiver: RtpTransceiver? = null
    private var remoteAudioTrack: AudioTrack? = null
    private var peerConnectionInitialized = false
    private var localDescriptionSet = false
    private var remoteDescriptionSet = false
    private var playbackSession: NativeRecordPlaybackSession? = null
    private val mainHandler: Handler by lazy { Handler(Looper.getMainLooper()) }

    private fun postToMainThread(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    private fun <T> runOnMainThreadSync(block: () -> T): T {
        if (Looper.myLooper() == Looper.getMainLooper()) return block()
        val result = Array<Any?>(1) { null }
        val latch = java.util.concurrent.CountDownLatch(1)
        mainHandler.post {
            try {
                result[0] = block()
            } finally {
                latch.countDown()
            }
        }
        latch.await()
        @Suppress("UNCHECKED_CAST")
        return result[0] as T
    }

    fun start(
        iceServers: List<IceServerConfig>,
        media: StartWebRtcMedia?,
        sessionId: String?,
        options: Map<String, Any?>,
    ) {
        this.iceServers = iceServers
        this.media = media
        this.options = options
        localDescriptionSet = false
        remoteDescriptionSet = false
        // EglBase / TextureView 渲染器必须在主线程创建，否则 EglBase14Impl
        // 在 TextureView 回调里抛 "Not on main thread!"（EGL 上下文线程断言）。
        runOnMainThreadSync {
            ensureRenderer()
            applyPlaybackMute()
        }
    }

    fun startRecordPlayback(
        config: PlaybackConfig,
        request: PlaybackRequest,
        tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
    ) {
        playbackSession?.stop()
        val session = NativeRecordPlaybackSession(this, config, request, tokenProvider)
        playbackSession = session
        session.start()
    }

    fun sendRecordPlaybackControl(
        action: String,
        startUtcMs: Long,
        endUtcMs: Long,
        positionUtcMs: Long,
    ) {
        playbackSession?.sendControl(action, startUtcMs, endUtcMs, positionUtcMs)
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

    /// 读取当前录像点播会话的媒体流量快照（transport 级优先，缺失时回退 RTP
    /// 汇总），供 [WebrtcMediaTrafficTracker] 统计上报；无会话/无连接时回调 null。
    fun collectMediaTrafficSnapshot(
        onResult: (WebrtcMediaTrafficSnapshot?) -> Unit,
    ) {
        postToMainThread {
            val peer = peerConnection
            if (peer == null) {
                onResult(null)
                return@postToMainThread
            }
            peer.getStats { report ->
                onResult(extractWebrtcMediaTrafficSnapshot(report))
            }
        }
    }

    fun createOffer(): String {
        markState("creatingOffer")
        val peerConnection = runOnMainThreadSync { ensurePeerConnection() }
        val offer = awaitSdp { observer ->
            runOnMainThreadSync {
                peerConnection.createOffer(observer, MediaConstraints())
            }
        }
        // 与直播一致：按 StartRecord 返回的 Media（录像真实录制参数）重写
        // offer 的 codec/fmtp/rtpmap，避免协商设备不支持的编码。
        val adjustedSdp = applyMediaToOfferSdp(offer.description, media)
        val adjustedOffer = if (adjustedSdp != offer.description) {
            SessionDescription(offer.type, adjustedSdp)
        } else {
            offer
        }
        try {
            awaitVoid { observer ->
                runOnMainThreadSync {
                    peerConnection.setLocalDescription(observer, adjustedOffer)
                }
            }
            localDescriptionSet = true
            if (options["enableLog"] as? Boolean ?: false) {
                Log.i(
                    PLAYBACK_LOG_TAG,
                    "playerId=$playerId record=setLocalDescription_success " +
                        "sdpLength=${adjustedOffer.description?.length ?: 0}",
                )
            }
        } catch (error: Throwable) {
            Log.w(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=setLocalDescription_failed " +
                    "error=${error.message ?: error::class.java.simpleName}",
            )
            throw error
        }
        return adjustedOffer.description
            ?: throw IllegalStateException("Offer SDP was null.")
    }

    fun setRemoteAnswer(sdp: String?) {
        if (sdp.isNullOrBlank()) return
        val peerConnection = runOnMainThreadSync { ensurePeerConnection() }
        // 设备点播 answer 可能携带 fmt 列表外的 rtx 冗余编码（如
        // a=rtpmap:101 rtx/90000），webrtc 解析器会因此解析失败并报
        // "Failed to parse codecs correctly."，播放不需要 rtx，直接移除。
        val sanitized = sanitizeRemoteSdp(sdp)
        val answer = SessionDescription(SessionDescription.Type.ANSWER, sanitized)
        try {
            awaitVoid { observer ->
                runOnMainThreadSync {
                    peerConnection.setRemoteDescription(observer, answer)
                }
            }
            remoteDescriptionSet = true
            if (options["enableLog"] as? Boolean ?: false) {
                Log.i(
                    PLAYBACK_LOG_TAG,
                    "playerId=$playerId record=setRemoteDescription_success " +
                        "sdpLength=${sanitized.length} original=${sdp.length}",
                )
            }
        } catch (error: Throwable) {
            Log.w(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=setRemoteDescription_failed " +
                    "error=${error.message ?: error::class.java.simpleName}\n" +
                    playbackSdpLinesForLog(sanitized),
            )
            throw error
        }
    }

    /// 移除 SDP 中 rtx 冗余编码：rtpmap rtx 行、对应 fmtp apt 行，
    /// 以及 m-line fmt 列表中的 rtx payload 编号。
    private fun sanitizeRemoteSdp(sdp: String): String {
        val rtxPayloads = mutableSetOf<String>()
        val rtpMapPattern = Regex("^a=rtpmap:(\\d+)\\s+rtx/")
        val fmtpAptPattern = Regex("^a=fmtp:(\\d+)\\s+apt=")
        val mLinePattern = Regex("^(m=video|m=audio|m=application)\\s+(\\d+)\\s+([^ ]+)(?:\\s+(.*))?$")
        for (line in sdp.split('\n')) {
            val trimmed = line.trim()
            rtpMapPattern.find(trimmed)?.let { rtxPayloads.add(it.groupValues[1]) }
        }
        if (rtxPayloads.isEmpty()) return sdp
        val filtered = mutableListOf<String>()
        for (line in sdp.split('\n')) {
            val trimmed = line.trim()
            if (rtpMapPattern.containsMatchIn(trimmed) ||
                fmtpAptPattern.containsMatchIn(trimmed)
            ) {
                continue
            }
            val mLine = mLinePattern.find(trimmed)
            if (mLine != null) {
                val payloads = mLine.groupValues[4]
                    .trim()
                    .split(Regex("\\s+"))
                    .filter { it.isNotEmpty() && it !in rtxPayloads }
                val rebuilt = buildList {
                    add(mLine.groupValues[1])
                    add(mLine.groupValues[2])
                    add(mLine.groupValues[3])
                    if (payloads.isNotEmpty()) add(payloads.joinToString(" "))
                }.joinToString(" ")
                filtered.add(rebuilt)
                continue
            }
            filtered.add(line)
        }
        val result = filtered.joinToString("\n")
        if (options["enableLog"] as? Boolean ?: false) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=sanitize_remote_sdp rtxPayloads=$rtxPayloads " +
                    "before=${sdp.length} after=${result.length}",
            )
        }
        return result
    }

    fun addIceCandidate(message: NativeSignalMessage) {
        val candidate = message.candidate ?: return
        val iceCandidate = buildIceCandidate(candidate)
        val peerConnection = runOnMainThreadSync { peerConnection }
        if (peerConnection == null) {
            // remote description 就绪前的 candidate 由平台缓存并补投，直接丢弃即可。
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=drop_candidate_before_peer " +
                    playbackCandidateSummary(candidate),
            )
            return
        }
        runOnMainThreadSync {
            peerConnection.addIceCandidate(
                iceCandidate,
                object : org.webrtc.AddIceObserver {
                    override fun onAddSuccess() = Unit
                    override fun onAddFailure(error: String) {
                        Log.w(
                            PLAYBACK_LOG_TAG,
                            "playerId=$playerId record=add_candidate_failed error=$error",
                        )
                    }
                },
            )
        }
    }

    fun stop() {
        playbackSession?.stop()
        playbackSession = null
        runOnMainThreadSync {
            renderer?.let { currentRenderer -> videoTrack?.removeSink(currentRenderer) }
        }
        runOnMainThreadSync {
            peerConnection?.close()
            peerConnection?.dispose()
            peerConnection = null
        }
        videoTrack = null
        remoteAudioTrack = null
        audioTransceiver = null
        peerConnectionInitialized = false
        localDescriptionSet = false
        remoteDescriptionSet = false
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
        synchronized(NativeRecordPlaybackPlayer::class.java) {
            if (peerConnectionFactory != null) return peerConnectionFactory!!
            // 引擎初始化进程内只允许一次（与直播共用），此处仅创建本链路的 factory。
            WebRtcEngineInitializer.ensureInitialized(
                context,
                options["enableLog"] as? Boolean ?: false,
            )
            val egl = eglBase ?: EglBase.create().also { eglBase = it }
            val audioModule = JavaAudioDeviceModule.builder(context.applicationContext)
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
                emit(
                    mapOf(
                        "event" to "signalingStateChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
            }

            override fun onIceConnectionChange(newState: PeerConnection.IceConnectionState) {
                if (options["enableLog"] as? Boolean ?: false) {
                    Log.i(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=ice_connection_state " +
                            "state=${newState.name}",
                    )
                }
                emit(
                    mapOf(
                        "event" to "iceConnectionChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
                if (newState == PeerConnection.IceConnectionState.CONNECTED ||
                    newState == PeerConnection.IceConnectionState.COMPLETED
                ) {
                    playbackSession?.notifyWebRtcConnected()
                }
            }

            override fun onIceConnectionReceivingChange(receiving: Boolean) = Unit

            override fun onIceGatheringChange(newState: PeerConnection.IceGatheringState) = Unit

            override fun onIceCandidate(candidate: IceCandidate) {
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
                onLocalIceCandidate?.invoke(candidate)
            }

            override fun onIceCandidatesRemoved(candidates: Array<out IceCandidate>) = Unit

            override fun onAddStream(stream: MediaStream) = Unit

            override fun onRemoveStream(stream: MediaStream) = Unit

            override fun onDataChannel(dataChannel: org.webrtc.DataChannel) = Unit

            override fun onRenegotiationNeeded() = Unit

            override fun onAddTrack(
                receiver: RtpReceiver,
                streams: Array<out MediaStream>,
            ) {
                if (receiver.track() is VideoTrack) {
                    videoTrack = receiver.track() as VideoTrack
                    val currentRenderer = renderer
                    if (currentRenderer != null) {
                        videoTrack?.addSink(currentRenderer)
                    }
                    emit(
                        mapOf(
                            "event" to "remoteVideoSizeChanged",
                            "playerId" to playerId,
                            "width" to 0,
                            "height" to 0,
                            "value" to 0,
                        ),
                    )
                } else if (receiver.track() is AudioTrack) {
                    remoteAudioTrack = receiver.track() as AudioTrack
                    applyPlaybackMute()
                }
            }

            override fun onConnectionChange(newState: PeerConnection.PeerConnectionState) {
                emit(
                    mapOf(
                        "event" to "peerConnectionStateChanged",
                        "playerId" to playerId,
                        "value" to newState.name,
                    ),
                )
            }
        }
        val pc = factory.createPeerConnection(configuration, observer)
            ?: throw IllegalStateException("Unable to create PeerConnection.")
        addTransceivers(pc)
        peerConnection = pc
        peerConnectionInitialized = true
        return pc
    }

    /// 点播只收音视频，不上行音频（无对讲）：音频 transceiver 固定 RECV_ONLY。
    private fun addTransceivers(peerConnection: PeerConnection) {
        if (peerConnectionInitialized) return
        // 与直播一致：codec 从 StartRecord 响应的 Media 解析（H264/H265、PCMA/PCMU/opus），
        // 而不是硬编码，保证协商参数与录像真实录制参数一致。
        val videoCodec = resolveVideoCodec(media)
        val videoInit = RtpTransceiver.RtpTransceiverInit(
            RtpTransceiver.RtpTransceiverDirection.RECV_ONLY,
        )
        val videoTransceiver = peerConnection.addTransceiver(
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO,
            videoInit,
        )
        setCodecPreference(
            videoTransceiver,
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO,
            preferredCodec = videoCodec,
        )
        if (resolveAudioEnabled(media)) {
            val audioCodec = resolveAudioCodec(media)
            val audioInit = RtpTransceiver.RtpTransceiverInit(
                RtpTransceiver.RtpTransceiverDirection.RECV_ONLY,
            )
            audioTransceiver = peerConnection.addTransceiver(
                MediaStreamTrack.MediaType.MEDIA_TYPE_AUDIO,
                audioInit,
            )
            setCodecPreference(
                audioTransceiver,
                MediaStreamTrack.MediaType.MEDIA_TYPE_AUDIO,
                preferredCodec = audioCodec,
            )
        }
    }

    private fun setCodecPreference(
        transceiver: RtpTransceiver?,
        mediaType: MediaStreamTrack.MediaType,
        preferredCodec: String,
    ) {
        val target = transceiver ?: return
        val factory = ensurePeerConnectionFactory()
        val codecs = factory.getRtpReceiverCapabilities(mediaType).codecs
        val mediaKind = when (mediaType) {
            MediaStreamTrack.MediaType.MEDIA_TYPE_AUDIO -> "audio"
            MediaStreamTrack.MediaType.MEDIA_TYPE_VIDEO -> "video"
        }
        val preferred = codecs.filter { codec ->
            codec.name.equals(preferredCodec, ignoreCase = true) ||
                codec.mimeType.equals("$mediaKind/$preferredCodec", ignoreCase = true) ||
                codec.mimeType.endsWith("/$preferredCodec", ignoreCase = true)
        }
        if (preferred.isEmpty()) return
        // 点播只协商录像真实参数对应的 codec（视频 H264、音频 PCMA）。
        // 不这样做时 offer 会带满 VP8/VP9/AV1/H265/opus 等设备不支持的 codec，
        // 设备 SDK 解析异常（answer 带 rtx/101、不回 ICE 探测），导致连接卡死。
        target.setCodecPreferences(preferred)
    }

    private fun buildIceServers(): List<PeerConnection.IceServer> {
        return iceServers.flatMap { entry ->
            entry.urls.map { url ->
                val builder = PeerConnection.IceServer.builder(url)
                if (url.startsWith("turn:", ignoreCase = true) ||
                    url.startsWith("turns:", ignoreCase = true)
                ) {
                    // 平台 TURN 临时凭据约定：username 与 password 同为 TurnToken；
                    // username 为空会导致 native CreatePeerConnection 校验失败。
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
        val sdp = candidate["candidate"]?.toString() ?: ""
        val sdpMid = candidate["sdpMid"]?.toString()
        val sdpMLineIndex = (candidate["sdpMLineIndex"] as? Number)?.toInt() ?: 0
        return IceCandidate(sdpMid, sdpMLineIndex, sdp)
    }

    private fun awaitSdp(create: (SdpObserver) -> Unit): SessionDescription {
        val latch = java.util.concurrent.CountDownLatch(1)
        var result: SessionDescription? = null
        var failure: String? = null
        create(
            object : SdpObserver {
                override fun onCreateSuccess(sdp: SessionDescription) {
                    result = sdp
                    latch.countDown()
                }

                override fun onCreateFailure(errorMessage: String) {
                    failure = errorMessage
                    latch.countDown()
                }

                override fun onSetSuccess() = Unit
                override fun onSetFailure(errorMessage: String) = Unit
            },
        )
        latch.await()
        failure?.let { throw IllegalStateException("Create SDP failed: $it") }
        return result ?: throw IllegalStateException("Create SDP returned null.")
    }

    private fun awaitVoid(create: (SdpObserver) -> Unit) {
        val latch = java.util.concurrent.CountDownLatch(1)
        var failure: String? = null
        create(
            object : SdpObserver {
                override fun onCreateSuccess(sdp: SessionDescription) = Unit
                override fun onCreateFailure(errorMessage: String) = Unit

                override fun onSetSuccess() {
                    latch.countDown()
                }

                override fun onSetFailure(errorMessage: String) {
                    failure = errorMessage
                    latch.countDown()
                }
            },
        )
        latch.await()
        failure?.let { throw IllegalStateException("Set SDP failed: $it") }
    }

    private fun applyPlaybackMute() {
        remoteAudioTrack?.setEnabled(!muted)
    }
}

/// 录像点播会话（StartRecord）。
///
/// 打开卡回看页即建链（不带起播时间戳）：HTTP `playback/start` 取会话参数
/// → MQTT over WebSocket 连接订阅 → join/offer/answer/ICE；起播与切换目标
/// 走 `ControlWebRTCPlayback`（同一连接反复下发）；设备回放状态经
/// `WebRTCPlaybackState` 上报；退出时先发 Action=stop 再调 `playback/stop`
/// 回收会话。点播不支持对讲（Talk=false），不发 talk 信令。
internal class NativeRecordPlaybackSession(
    private val player: NativeRecordPlaybackPlayer,
    private val config: PlaybackConfig,
    private val request: PlaybackRequest,
    private val tokenProvider: (baseUrl: String, request: PlaybackRequest) -> String,
) {
    private val playerId: Int = player.playerId
    private val executor = Executors.newSingleThreadExecutor()
    private val heartbeatExecutor: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "webrtc-record-heartbeat").apply { isDaemon = true }
        }
    @Volatile
    private var stopped = false
    @Volatile
    private var mqttClient: NativeMqttClient? = null
    @Volatile
    private var sessionInfo: PlaybackSessionInfo? = null
    @Volatile
    private var stage: String = "idle"
    @Volatile
    private var heartbeatTask: ScheduledFuture<*>? = null
    @Volatile
    private var trafficTracker: WebrtcMediaTrafficTracker? = null
    private val controlSequence = AtomicInteger(1)

    fun start() {
        executor.execute {
            runCatching { runPlayback() }.onFailure { error ->
                // 与直播同因：会话失败必须留痕，否则 logcat 全静默、只能看到「不出画」。
                Log.w(
                    PLAYBACK_LOG_TAG,
                    "playerId=$playerId session failed stage=$stage " +
                        "error=${error.message ?: error::class.java.simpleName}",
                )
                if (!stopped) {
                    emit(
                        mapOf(
                            "event" to "error",
                            "playerId" to playerId,
                            "code" to signalingFailureCode(
                                error,
                                "RECORD_PLAYBACK_FAILED",
                            ),
                            "message" to (error.message ?: "Native record playback failed."),
                            "stage" to stage,
                            "stackTrace" to error.stackTraceToString(),
                        ),
                    )
                }
            }
        }
    }

    /// 退出会话：先发 Action=stop（不回 ack），再调 `playback/stop` 让平台
    /// 回收 Session，最后关闭 MQTT 与线程池。异常退出时平台会在 TTL 到期后
    /// 自动下发 StopWebRTC 兜底，因此本流程不阻塞调用线程。
    fun stop() {
        if (stopped) return
        stopped = true
        // 外层随后会销毁 PeerConnection：先补发最后一次媒体流量快照。
        trafficTracker?.flushFinalAndStop()
        trafficTracker = null
        stopHeartbeat()
        val thread = Thread({ runStopProtocol() }, "webrtc-record-stop")
        thread.isDaemon = true
        thread.start()
    }

    /// ICE 建连成功：让统计组件立刻取快照建立基线（短会话也能完整计量）。
    fun notifyWebRtcConnected() {
        trafficTracker?.onWebRtcConnected()
    }

    fun sendControl(
        action: String,
        startUtcMs: Long,
        endUtcMs: Long,
        positionUtcMs: Long,
    ) {
        if (stopped) return
        val session = sessionInfo
        val client = mqttClient
        if (session == null || client == null) return
        val commandId = "cmd-${System.currentTimeMillis()}-${controlSequence.getAndIncrement()}"
        val envelope = buildPlaybackControlEnvelope(
            action = action,
            messageId = playbackNewMessageId("sig-playback"),
            commandId = commandId,
            sessionId = session.sessionId,
            startUtcMs = startUtcMs,
            endUtcMs = endUtcMs,
            positionUtcMs = positionUtcMs,
        )
        // 控制命令经 MethodChannel 在主线程进入；MQTT socket 写必须切到
        // 会话后台 executor，否则 Android 抛 NetworkOnMainThreadException。
        try {
            executor.execute {
                if (stopped) return@execute
                if (config.enableLog) {
                    Log.i(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=control action=$action " +
                            "startUtcMs=$startUtcMs endUtcMs=$endUtcMs positionUtcMs=$positionUtcMs " +
                            "commandId=${playbackMaskSecret(commandId)}",
                    )
                }
                runCatching {
                    client.publish(session.publishTopic, envelope)
                }.onFailure { error ->
                    Log.w(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=control_publish_failed action=$action " +
                            "error=${error.message ?: error::class.java.simpleName}",
                    )
                }
            }
        } catch (error: java.util.concurrent.RejectedExecutionException) {
            Log.w(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=control_dropped action=$action " +
                    "error=${error.message ?: error::class.java.simpleName}",
            )
        }
    }

    private fun runPlayback() {
        // 与直播同源：没有 App 下发的用户级信令账号就不建流，缺失即打 error 日志并中止。
        stage = "mqttCredentials"
        val (mqttUsername, mqttPassword) =
            requireSignalingMqttCredentials(config, PLAYBACK_LOG_TAG, playerId)
        player.markState("creatingSession")
        stage = "startRecordSession"
        val session = startRecordSession()
        sessionInfo = session
        // 是否上报以后端会话级 TrafficReport 为准：relay+client 或 p2p 由 App 统计；
        // relay 会话上报时对端是平台，Path 固定 turn，避免污染 direct 直连口径。
        trafficTracker?.flushFinalAndStop()
        trafficTracker = if (shouldReportWebrtcMediaTraffic(session.mode, session.trafficReport)) {
            WebrtcMediaTrafficTracker(
                baseUrl = config.baseUrl,
                request = request,
                tokenProvider = tokenProvider,
                logTag = PLAYBACK_LOG_TAG,
                collectSnapshot = player::collectMediaTrafficSnapshot,
                sessionId = session.sessionId,
                pathOverride = resolveWebrtcMediaTrafficPathOverride(session.mode),
            ).also { it.start() }
        } else {
            null
        }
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
                    put("mode", session.mode)
                    put("trafficReport", session.trafficReport)
                    put("publishSessionId", session.publishSessionId)
                    put("iceServers", session.iceServers.map { it.toJson() })
                    put("media", session.media?.toJson())
                },
            ),
        )
        player.markState("connectingMqtt")
        stage = "mqttConnect"
        if (config.enableLog) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId mqttConnect begin url=${session.mqttUrl}",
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
                PLAYBACK_LOG_TAG,
                "playerId=$playerId mqttConnect ${if (reusedMqtt) "reused" else "success"}",
            )
        }
        stage = "mqttSubscribe"
        client.subscribe(session.subscribeTopic)
        if (config.enableLog) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId mqttSubscribe topic=${session.subscribeTopic}",
            )
        }
        player.markState("joining")
        stage = "mqttJoin"
        client.publish(
            session.publishTopic,
            buildSignalEnvelope(
                type = "join",
                messageId = playbackNewMessageId("sig-join-app"),
                sessionId = session.sessionId,
                accessToken = session.accessToken,
                userId = session.userId,
            ),
        )
        if (config.enableLog) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId mqttJoin published topic=${session.publishTopic}",
            )
        }
        client.awaitMessage("joined", config.signalingTimeoutMs, session.sessionId)
        if (config.enableLog) {
            Log.i(PLAYBACK_LOG_TAG, "playerId=$playerId mqttJoined received")
        }
        startHeartbeat()
        player.markState("waitingPeer")
        stage = "waitPeerJoined"
        client.awaitMessage("peer_joined", config.signalingTimeoutMs, session.sessionId)
        if (stopped) return
        if (config.enableLog) {
            Log.i(PLAYBACK_LOG_TAG, "playerId=$playerId mqttPeerJoined received")
        }

        stage = "attachRenderer"
        val effectiveIceServers = session.iceServers.takeIf { it.isNotEmpty() }
            ?: config.iceServers
        player.start(
            effectiveIceServers,
            session.media,
            session.sessionId,
            mapOf(
                "audio" to request.audio,
                "streamId" to request.streamId,
                "enableLog" to config.enableLog,
            ),
        )
        // 本地 ICE candidate 由点播播放器回调后经 MQTT 上行。
        player.onLocalIceCandidate = { candidate ->
            publishLocalIceCandidate(candidate)
        }
        player.markState("creatingOffer")
        stage = "createOffer"
        val offer = player.createOffer()
        stage = "publishOffer"
        client.publish(
            session.publishTopic,
            buildSignalEnvelope(
                type = "offer",
                messageId = playbackNewMessageId("sig-offer"),
                sessionId = session.sessionId,
                userId = session.userId,
                sdp = offer,
            ),
        )
        player.markState("connectingWebRtc")
        stage = "awaitAnswer"
    }

    private fun startRecordSession(): PlaybackSessionInfo {
        val accessToken = tokenProvider(config.baseUrl, request)
        val url = URL(
            coalballpetGatewayUrl(
                config.baseUrl,
                "/device/media/webrtc/playback/start",
            ),
        )
        val readTimeoutMs = (request.timeoutMs + START_RECORD_READ_TIMEOUT_BUFFER_MS)
            .coerceAtLeast(config.signalingTimeoutMs + START_RECORD_READ_TIMEOUT_BUFFER_MS)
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
        // StartRecord 建链不带起播时间戳；Talk 点播必须 false。
        val body = JSONObject(
            mapOf(
                "CompanyId" to request.companyId,
                "ProductId" to request.productId,
                "License" to request.license,
                "UserID" to request.userId,
                "CamID" to request.camId,
                "StreamID" to request.streamId,
                "Audio" to request.audio,
                "Talk" to false,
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
            PLAYBACK_LOG_TAG,
            "HTTP StartRecord begin url=$url connectTimeoutMs=${config.connectTimeoutMs} " +
                "readTimeoutMs=$readTimeoutMs requestTimeoutMs=${request.timeoutMs} " +
                "body=${playbackRedactRequestBody(requestBody)}",
        )
        connection.outputStream.use { output -> output.write(requestBytes) }
        val responseCode = try {
            connection.responseCode
        } catch (error: Throwable) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "HTTP StartRecord responseCode failed elapsedMs=${System.currentTimeMillis() - startMs} " +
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
            PLAYBACK_LOG_TAG,
            "HTTP StartRecord response statusCode=$responseCode " +
                "elapsedMs=${System.currentTimeMillis() - startMs} bodyLength=${responseBody.length}",
        )
        if (responseCode !in 200..299) {
            throw IllegalStateException(
                "StartRecord HTTP $responseCode: ${responseBody.take(300)}",
            )
        }
        val json = JSONObject(responseBody)
        val code = json.optInt("Code", -1)
        if (code != 0) {
            throw IllegalStateException(
                json.optString("ErrMsg", "StartRecord returned Code $code."),
            )
        }
        val bodyJson = json.optJSONObject("Body")
            ?: throw IllegalStateException("StartRecord response Body must be a JSON object.")
        val stunIp = playbackOptionalString(bodyJson, "StunIP", "StunIp", "stunIP", "stunIp")
        val stunPort = playbackOptionalInt(bodyJson, "StunPort", "StunPORT", "stunPort")
        val turnUrl = playbackOptionalString(bodyJson, "TurnURL", "TurnUrl", "turnURL", "turnUrl")
            ?: throw IllegalStateException("StartRecord response Body.TurnURL is required.")
        val turnToken = playbackOptionalString(bodyJson, "TurnToken", "TurnTOKEN", "turnToken")
            ?: throw IllegalStateException("StartRecord response Body.TurnToken is required.")
        val media = playbackParseMedia(playbackOptionalValue(bodyJson, "Media", "media"))
        return PlaybackSessionInfo(
            userId = playbackRequireString(bodyJson, "UserID"),
            sessionId = playbackRequireString(bodyJson, "SessionID"),
            accessToken = playbackRequireString(bodyJson, "AccessToken"),
            mqttUrl = playbackRequireString(bodyJson, "MqttURL"),
            publishTopic = playbackRequireString(bodyJson, "PublishTopic"),
            subscribeTopic = playbackRequireString(bodyJson, "SubscribeTopic"),
            mode = playbackOptionalString(bodyJson, "Mode", "mode"),
            trafficReport = playbackOptionalString(bodyJson, "TrafficReport", "trafficReport"),
            publishSessionId = playbackOptionalString(
                bodyJson,
                "PublishSessionID",
                "PublishSessionId",
                "publishSessionId",
            ),
            iceServers = buildPlaybackIceServers(stunIp, stunPort, turnUrl, turnToken),
            media = media,
        )
    }

    /// 请求平台回收 Session：`POST /coalballpet/device/media/webrtc/playback/stop`，
    /// 请求体仅 SessionID；鉴权与建链一致（Bearer 设备 AccessToken，
    /// 来自 `/coalballpet/auth/device-access-token`，不是 StartRecord 响应里的信令 token）。
    private fun stopSessionHttp(session: PlaybackSessionInfo) {
        val accessToken = runCatching { tokenProvider(config.baseUrl, request) }
            .getOrNull()
            ?: return
        val url = URL(
            coalballpetGatewayUrl(
                config.baseUrl,
                "/device/media/webrtc/playback/stop",
            ),
        )
        val connection = (url.openConnection() as java.net.HttpURLConnection).apply {
            connectTimeout = config.connectTimeoutMs
            readTimeout = 8000
            requestMethod = "POST"
            doInput = true
            doOutput = true
            setRequestProperty("Authorization", "Bearer $accessToken")
            setRequestProperty("Accept", "application/json")
            setRequestProperty("Content-Type", "application/json")
        }
        val body = JSONObject(mapOf("SessionID" to session.sessionId)).toString()
        val requestBytes = body.toByteArray(StandardCharsets.UTF_8)
        connection.setFixedLengthStreamingMode(requestBytes.size)
        Log.i(
            PLAYBACK_LOG_TAG,
            "HTTP playback/stop begin url=$url " +
                "sessionId=${playbackMaskSecret(session.sessionId)}",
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
                PLAYBACK_LOG_TAG,
                "HTTP playback/stop response statusCode=$responseCode " +
                    "bodyLength=${responseBody.length}",
            )
        } finally {
            connection.disconnect()
        }
    }

    private fun runStopProtocol() {
        val session = sessionInfo
        val client = mqttClient
        if (session != null && client != null) {
            runCatching {
                client.publish(
                    session.publishTopic,
                    buildPlaybackControlEnvelope(
                        action = "stop",
                        messageId = playbackNewMessageId("sig-playback-stop"),
                        commandId = "cmd-${System.currentTimeMillis()}",
                        sessionId = session.sessionId,
                    ),
                )
            }
        }
        if (session != null) {
            runCatching { stopSessionHttp(session) }
        }
        WebRtcMqttPool.release(client)
        mqttClient = null
        executor.shutdownNow()
        heartbeatExecutor.shutdownNow()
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
                            messageId = playbackNewMessageId("sig-ping"),
                            sessionId = session.sessionId,
                            userId = session.userId,
                        ),
                    )
                }.onFailure { error ->
                    Log.w(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=heartbeat_publish_failed " +
                            "error=${error.message ?: error::class.java.simpleName}",
                    )
                }
            },
            HEARTBEAT_INTERVAL_MS,
            HEARTBEAT_INTERVAL_MS,
            TimeUnit.MILLISECONDS,
        )
    }

    private fun stopHeartbeat() {
        heartbeatTask?.cancel(false)
        heartbeatTask = null
    }

    private fun handleSignalMessage(session: PlaybackSessionInfo, payload: String) {
        if (stopped) return
        val playbackState = parsePlaybackStateMessage(payload)
        if (playbackState != null) {
            if (playbackState.sessionId != session.sessionId) return
            if (config.enableLog) {
                Log.i(
                    PLAYBACK_LOG_TAG,
                    "playerId=$playerId record=state state=${playbackState.state} " +
                        "positionUtcMs=${playbackState.positionUtcMs} " +
                        "reason=${playbackState.reason ?: "<empty>"}",
                )
            }
            emit(
                mapOf(
                    "event" to "playbackStateChanged",
                    "playerId" to playerId,
                    "state" to playbackState.state,
                    "positionUtcMs" to playbackState.positionUtcMs,
                    "reason" to playbackState.reason,
                ),
            )
            return
        }
        // 状态消息解析失败诊断：打印实际 payload 供排查固件版本差异。
        if (config.enableLog) {
            Log.w(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=state_parse_failed " +
                    "payload=${payload.take(400)}",
            )
        }
        val message = runCatching { parseSignalMessage(payload) }.getOrNull() ?: return
        if (message.sessionId != session.sessionId) return
        mqttClient?.markSignalType(message.type, session.sessionId)
        if (config.enableLog) {
            Log.i(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=signal received type=${message.type} " +
                    "messageId=${message.messageId} " +
                    playbackSdpSummary(message.sdp) +
                    playbackCandidateSummary(message.candidate),
            )
        }
        when (message.type) {
            "joined" -> player.markState("joining")
            "peer_joined" -> emit(
                mapOf(
                    "event" to "peerJoined",
                    "playerId" to playerId,
                ),
            )
            "answer" -> message.sdp?.let { player.setRemoteAnswer(it) }
            "candidate" -> message.candidate?.let { player.addIceCandidate(message) }
            "pong" -> mqttClient?.markSignalType("pong")
            "error" -> Log.w(
                PLAYBACK_LOG_TAG,
                "playerId=$playerId record=signal_error " +
                    "errMsg=${message.errMsg ?: "<empty>"}",
            )
        }
    }

    private fun publishLocalIceCandidate(candidate: IceCandidate) {
        val session = sessionInfo
        val client = mqttClient
        if (session == null || client == null || stopped) return
        val envelope = buildSignalEnvelope(
            type = "candidate",
            messageId = playbackNewMessageId("sig-candidate"),
            sessionId = session.sessionId,
            userId = session.userId,
            candidate = mapOf(
                "candidate" to candidate.sdp,
                "sdpMid" to candidate.sdpMid,
                "sdpMLineIndex" to candidate.sdpMLineIndex,
            ),
        )
        try {
            executor.execute {
                if (stopped) return@execute
                if (config.enableLog) {
                    Log.i(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=publish_local_candidate " +
                            playbackCandidateSummary(
                                mapOf(
                                    "candidate" to candidate.sdp,
                                    "sdpMid" to candidate.sdpMid,
                                    "sdpMLineIndex" to candidate.sdpMLineIndex,
                                ),
                            ),
                    )
                }
                runCatching {
                    client.publish(session.publishTopic, envelope)
                }.onFailure { error ->
                    Log.w(
                        PLAYBACK_LOG_TAG,
                        "playerId=$playerId record=publish_candidate_failed " +
                            "error=${error.message ?: error::class.java.simpleName}",
                    )
                }
            }
        } catch (error: java.util.concurrent.RejectedExecutionException) {
            // 会话已停止，候选丢弃，不影响连接释放流程。
        }
    }

    private fun emit(event: Map<String, Any?>) {
        player.emit(event)
    }
}

private data class PlaybackSessionInfo(
    val userId: String,
    val sessionId: String,
    val accessToken: String,
    val mqttUrl: String,
    val publishTopic: String,
    val subscribeTopic: String,
    val mode: String?,
    val trafficReport: String?,
    val publishSessionId: String?,
    val iceServers: List<IceServerConfig>,
    val media: StartWebRtcMedia?,
)

internal data class NativePlaybackStateMessage(
    val state: String,
    val sessionId: String,
    val positionUtcMs: Long?,
    val reason: String?,
)

/// 录像点播控制命令信封（`ControlWebRTCPlayback`，App → 设备）。
///
/// Action=start 时携带 StartUtcMs/EndUtcMs；seek 时携带 PositionUtcMs；
/// pause/resume/stop 不带额外参数。协议不回 ack，CommandID 仅用于去重。
internal fun buildPlaybackControlEnvelope(
    action: String,
    messageId: String,
    commandId: String,
    sessionId: String,
    startUtcMs: Long = 0L,
    endUtcMs: Long = 0L,
    positionUtcMs: Long = 0L,
): String {
    val body = JSONObject().apply {
        put("Type", "command")
        put("SessionID", sessionId)
        put("Role", "app")
        put("MessageID", messageId)
        put("CommandID", commandId)
        put("Action", action)
        // 按 Action 只带协议要求的字段：start 带 StartUtcMs/EndUtcMs/Audio；
        // seek 带 PositionUtcMs；pause/resume/stop 不带额外参数。
        when (action) {
            "start" -> {
                put("StartUtcMs", startUtcMs)
                put("EndUtcMs", endUtcMs)
                // 点播不支持对讲；与建链 Audio 一致，按协议示例固定 false。
                put("Audio", false)
            }
            "seek" -> put("PositionUtcMs", positionUtcMs)
        }
    }
    return JSONObject().apply {
        put("SeqID", playbackNewSeqId())
        put("Code", 0)
        put("ErrMsg", "")
        put("FuncName", "ControlWebRTCPlayback")
        put("Body", body)
    }.toString()
}

/// 解析 `WebRTCPlaybackState`；非该 FuncName 或结构不合法返回 null。
internal fun parsePlaybackStateMessage(payload: String): NativePlaybackStateMessage? {
    val json = runCatching { JSONObject(payload) }.getOrNull() ?: return null
    val body = json.optJSONObject("Body") ?: return null
    // 状态消息识别：标准 FuncName=WebRTCPlaybackState；同时兼容设备固件
    // 版本差异——信令消息从不携带 State 字段，只要 Body 带非空 State 且无
    // SDP/Candidate，即按录像点播状态处理（FuncName 仅作提示，不强制）。
    val state = body.optString("State").takeIf { it.isNotBlank() } ?: return null
    if (json.optString("FuncName") != "WebRTCPlaybackState" &&
        (body.has("SDP") || body.has("Candidate"))) {
        return null
    }
    val sessionId = body.optString("SessionID").takeIf { it.isNotBlank() } ?: return null
    val positionRaw = body.opt("PositionUtcMs")
    val positionUtcMs = when (positionRaw) {
        null, JSONObject.NULL -> null
        is Number -> positionRaw.toLong()
        is String -> positionRaw.toLongOrNull()
        else -> null
    }
    val reason = body.optString("Reason").takeIf { it.isNotBlank() }
    return NativePlaybackStateMessage(
        state = state,
        sessionId = sessionId,
        positionUtcMs = positionUtcMs,
        reason = reason,
    )
}

private const val PLAYBACK_LOG_TAG = "WebRtcPlaybackNative"
private const val START_RECORD_READ_TIMEOUT_BUFFER_MS = 5000
private const val HEARTBEAT_INTERVAL_MS = 30_000L

private fun playbackNewMessageId(prefix: String): String {
    return "$prefix-${System.currentTimeMillis()}-${UUID.randomUUID().toString().take(8)}"
}

private fun playbackNewSeqId(): String {
    return System.currentTimeMillis().toString()
}

private fun playbackMaskSecret(value: String): String {
    val secret = value.ifBlank { return "<empty>" }
    return if (secret.length <= 8) {
        "***${secret.takeLast(1)}"
    } else {
        "${secret.take(4)}***${secret.takeLast(4)}"
    }
}

private fun playbackRedactRequestBody(body: String): String {
    return runCatching {
        val json = JSONObject(body)
        listOf("License", "UserID").forEach { key ->
            if (json.has(key) && !json.isNull(key)) {
                json.put(key, playbackMaskSecret(json.optString(key)))
            }
        }
        json.toString()
    }.getOrElse {
        "<redact-failed length=${body.length}>"
    }
}

private fun playbackOptionalString(json: JSONObject, vararg keys: String): String? {
    return playbackOptionalValue(json, *keys)?.toString()?.takeIf { it.isNotBlank() }
}

private fun playbackOptionalInt(json: JSONObject, vararg keys: String): Int? {
    val value = playbackOptionalValue(json, *keys) ?: return null
    return when (value) {
        is Number -> value.toInt()
        is String -> value.toIntOrNull()
        else -> null
    }
}

private fun playbackOptionalValue(json: JSONObject, vararg keys: String): Any? {
    for (key in keys) {
        if (json.has(key) && !json.isNull(key)) {
            return json.get(key)
        }
    }
    return null
}

private fun playbackRequireString(json: JSONObject, key: String): String {
    val value = json.optString(key)
    if (value.isBlank()) {
        throw IllegalArgumentException("$key is required.")
    }
    return value
}

private fun playbackParseMedia(raw: Any?): StartWebRtcMedia? {
    if (raw == null || raw == JSONObject.NULL) return null
    val media = raw as? JSONObject
        ?: throw IllegalStateException("StartRecord response Body.Media must be a JSON object.")
    return StartWebRtcMedia(media)
}

private fun buildPlaybackIceServers(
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

private fun playbackSdpSummary(sdp: String?): String {
    if (sdp.isNullOrBlank()) return " sdpLength=0 sdpLines=0"
    val lines = sdp.count { it == '\n' } + 1
    return " sdpLength=${sdp.length} sdpLines=$lines"
}

/// 失败诊断：按行打印 SDP 内容（IP 打码，最多 30 行）。
private fun playbackSdpLinesForLog(sdp: String?): String {
    if (sdp.isNullOrBlank()) return "sdp=<empty>"
    val lines = sdp.split('\n').map { line ->
        line.replace(Regex("\\b(\\d{1,3}\\.){3}\\d{1,3}\\b"), "x.x.x.x")
            .replace(Regex("\\b[0-9a-f]{4}:[0-9a-f:]{4,}\\b"), "v6***")
    }
    return buildString {
        append("sdp length=${sdp.length} lines=${lines.size}\n")
        lines.take(30).forEachIndexed { index, line ->
            append("%02d|%s\n".format(index + 1, line))
        }
    }
}

private fun playbackCandidateSummary(candidate: Map<String, Any?>?): String {
    if (candidate == null) return " candidate=<empty>"
    val raw = candidate["candidate"]?.toString().orEmpty()
    return " candidateRaw=${playbackMaskSecret(raw.take(160))}"
}
