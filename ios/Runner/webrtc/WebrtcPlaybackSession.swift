import AVFoundation
import Network
import UIKit
import WebRTC

/// 原生播放链路诊断日志：写 stderr（`flutter run` 会转发到终端；NSLog 不会）。
func playbackNativeLog(_ message: String) {
  FileHandle.standardError.write(Data(("[WebRtcPlayback] " + message + "\n").utf8))
}

/// 原生播放会话：PeerConnection、渲染、音频/对讲控制。
///
/// 当前负责连接与渲染能力；HTTP StartWebRTC/MQTT 信令接入后，
/// 由会话持有会话信息并驱动 offer/answer/ICE 流程。
final class NativeWebRtcPlayer: NSObject {
  let playerId: Int
  var muted = false {
    didSet {
      applyPlaybackMute()
    }
  }
  var speakerEnabled = true {
    didSet {
      applyAudioRoute()
    }
  }
  var talkEnabled = false {
    didSet {
      applyTalkEnabled()
    }
  }
  var streamId = 0
  /// 本地 ICE candidate 回调（由点播/直播会话设置，经 MQTT 上行）。
  var onLocalIceCandidate: (([String: Any]) -> Void)?
  /// 首帧渲染回调（直播会话用它取消「首帧看门狗」）。
  var onFirstFrameRendered: (() -> Void)?
  /// ICE 连接状态回调（直播会话据此判断能否下发对讲信令）。
  var onIceConnectionStateChanged: ((String) -> Void)?
  /// 原生调试诊断回调（ICE gathering 等），只进日志。
  var onDiagnostic: ((String) -> Void)?
  /// 对讲本地音轨：仅在 `options["talk"] == true` 的直播会话里创建，
  /// 默认禁用（不发包），对讲开启后才启用。
  private var localAudioTrack: RTCAudioTrack?
  private var localAudioSource: RTCAudioSource?
  weak var containerView: UIView? {
    didSet {
      if let containerView {
        attachRenderer(to: containerView)
      }
    }
  }

  let emit: ([String: Any?]) -> Void
  private var iceServers: [RTCIceServerConfig] = []
  private var options: [String: Any] = [:]
  private var media: [String: Any]?
  private var peerConnectionFactory: RTCPeerConnectionFactory?
  private var peerConnection: RTCPeerConnection?
  private var videoRendererView: RTCMTLVideoView?
  private var videoRendererBridge: VideoRendererBridge?
  private var latestFrame: RTCVideoFrame?
  private var audioTransceiver: RTCRtpTransceiver?
  private var remoteAudioTrack: RTCAudioTrack?
  /// 已挂到渲染器的远端视频轨（receiver.track 每次读取返回新实例，按 trackId 去重）。
  /// 必须**强持有** track 包装对象：WebRTC iOS 的 renderer adapter 挂在这个包装
  /// 实例上，包装被释放后 sink 就没了（表现为「framesDecoded 在涨、画面全黑」）。
  private var attachedVideoTracks: [RTCVideoTrack] = []
  private var attachedVideoTrackIds = Set<String>()

  init(playerId: Int, emit: @escaping ([String: Any?]) -> Void) {
    self.playerId = playerId
    self.emit = emit
    super.init()
  }

  func start(iceServers: [RTCIceServerConfig], options: [String: Any], media: [String: Any]? = nil) {
    self.iceServers = iceServers
    self.options = options
    self.media = media
    // 对讲开关一律以设备回复为准：建链时保持关闭（音轨禁用），由会话在
    // `talk(Enabled=true)` 被设备确认后再打开。
    talkEnabled = false
    ensureRenderer()
    // 先配好音频会话再建 PeerConnection：对讲音轨会在建 PC 时创建，
    // WebRTC 的音频设备会随即初始化；此时若会话还是默认 category，
    // 音频单元可能以错误配置启动（后续对讲/下行声音都会受影响）。
    applyAudioRoute()
    applyPlaybackMute()
    ensurePeerConnection()
    applyTalkEnabled()
  }

  func markState(_ state: String) {
    emit([
      "event": "stateChanged",
      "playerId": playerId,
      "state": state,
    ])
  }

  func createOffer() throws -> String {
    markState("creatingOffer")
    let peerConnection = ensurePeerConnection()
    let constraints = RTCMediaConstraints(
      mandatoryConstraints: nil,
      optionalConstraints: nil
    )
    let offer: RTCSessionDescription = try awaitResult { callback in
      peerConnection.offer(for: constraints) { sdp, error in
        if let error {
          callback(.failure(error))
          return
        }
        guard let sdp else {
          callback(.failure(NSError(
            domain: "webrtc_live_player",
            code: -1,
            userInfo: [NSLocalizedDescriptionKey: "Offer SDP was null."]
          )))
          return
        }
        callback(.success(sdp))
      }
    }
    try awaitResultVoid { callback in
      peerConnection.setLocalDescription(offer) { error in
        if let error {
          callback(.failure(error))
          return
        }
        callback(.success(()))
      }
    }
    return offer.sdp
  }

  /// 应用远端 answer；失败时返回错误（调用方据此打日志/决定重连）。
  ///
  /// 之前是 `try?` 静默吞掉：SDP 方向不兼容时 setRemoteDescription 会失败，
  /// 但会话继续往下跑，结果 ICE 永远不启动、表现为「回看一直加载」。
  ///
  /// 设备点播 answer 会把音频 m-line 回成 `a=sendrecv`，而 App 的 offer 是
  /// `recvonly`（回看不上行音频）。以 offer 的实际方向为准先纠正这条不合法的
  /// 方向（见 [normalizedAnswerSdp]），否则 iOS 侧 libwebrtc 直接拒绝
  /// "Incompatible send direction"。直播 offer 音频是 sendrecv，不会被改动。
  @discardableResult
  func setRemoteAnswer(sdp: String?) -> Error? {
    guard let sdp, !sdp.isEmpty else { return nil }
    let peerConnection = ensurePeerConnection()
    let normalizedSdp = normalizedAnswerSdp(
      answer: sdp,
      offer: peerConnection.localDescription?.sdp
    )
    if normalizedSdp != sdp {
      onDiagnostic?(
        "answer direction normalized: \(sdpMediaDirections(sdp)) -> "
          + "\(sdpMediaDirections(normalizedSdp))"
      )
    }
    let answer = RTCSessionDescription(type: .answer, sdp: normalizedSdp)
    do {
      try awaitResultVoid { callback in
        peerConnection.setRemoteDescription(answer) { error in
          if let error {
            callback(.failure(error))
            return
          }
          callback(.success(()))
        }
      }
      return nil
    } catch {
      onDiagnostic?("setRemoteAnswer failed: \(error.localizedDescription)")
      return error
    }
  }

  func addIceCandidate(_ candidate: [String: Any]) {
    guard
      let sdp = candidate["candidate"] as? String,
      let sdpMid = candidate["sdpMid"] as? String,
      let indexValue = candidate["sdpMLineIndex"] as? NSNumber
    else {
      return
    }
    let iceCandidate = RTCIceCandidate(
      sdp: sdp,
      sdpMLineIndex: indexValue.int32Value,
      sdpMid: sdpMid
    )
    peerConnection?.add(iceCandidate)
  }

  func stop() {
    peerConnection?.close()
    peerConnection = nil
    audioTransceiver = nil
    remoteAudioTrack = nil
    localAudioTrack = nil
    localAudioSource = nil
    attachedVideoTrackIds.removeAll()
    attachedVideoTracks.removeAll()
    talkEnabled = false
    videoRendererBridge?.detach()
    videoRendererView?.removeFromSuperview()
    videoRendererView = nil
    videoRendererBridge = nil
    markState("stopped")
    emit([
      "event": "stopped",
      "playerId": playerId,
    ])
  }

  func dispose() {
    containerView?.subviews.forEach { $0.removeFromSuperview() }
    containerView = nil
    stop()
    peerConnectionFactory = nil
  }

  /// 把远端视频轨挂到渲染器上（幂等）。
  ///
  /// 不依赖 `didAddReceiver` 回调：WebRTC 的 receiver 回调在某些版本/时序下
  /// 不可靠，而统计里 framesDecoded 已经在涨、画面却是黑的，就是「解码了但
  /// 没有 sink」——这里直接遍历 receivers 兜底挂载。
  func attachRemoteVideoRendererIfNeeded() {
    ensureRenderer()
    guard let peerConnection else {
      onDiagnostic?("renderer attach: no peer connection")
      return
    }
    guard let bridge = videoRendererBridge else {
      onDiagnostic?("renderer attach: no renderer bridge")
      return
    }
    var attached = 0
    for receiver in peerConnection.receivers {
      guard let track = receiver.track as? RTCVideoTrack else { continue }
      let trackId = track.trackId
      if attachedVideoTrackIds.contains(trackId) { continue }
      attachedVideoTrackIds.insert(trackId)
      attachedVideoTracks.append(track)
      track.isEnabled = true
      track.add(bridge)
      attached += 1
    }
    onDiagnostic?(
      "renderer attach: receivers=\(peerConnection.receivers.count) attached=\(attached) "
        + "knownTracks=\(attachedVideoTrackIds.count)"
    )
  }

  /// 采集入站媒体统计：排查「ICE 已连但一帧没有」——区分「设备没发 RTP」
  /// 与「收到了但解码/渲染没出帧」。
  func reportInboundStats() {
    guard let peerConnection else {
      onDiagnostic?("stats: no peer connection")
      return
    }
    peerConnection.statistics { [weak self] report in
      guard let self else { return }
      var lines: [String] = []
      for (_, stat) in report.statistics {
        switch stat.type {
        case "inbound-rtp":
          let kind = stat.values["kind"] as? String ?? "?"
          let bytes = (stat.values["bytesReceived"] as? NSNumber)?.intValue ?? 0
          let packets = (stat.values["packetsReceived"] as? NSNumber)?.intValue ?? 0
          let frames = (stat.values["framesDecoded"] as? NSNumber)?.intValue ?? 0
          let keyFrames =
            (stat.values["keyFramesDecoded"] as? NSNumber)?.intValue ?? 0
          lines.append(
            "inbound[\(kind)] bytes=\(bytes) packets=\(packets) "
              + "frames=\(frames) key=\(keyFrames)"
          )
        case "transport":
          let dtls = stat.values["dtlsState"] as? String ?? "?"
          lines.append("transport dtls=\(dtls)")
        default:
          break
        }
      }
      self.onDiagnostic?(lines.isEmpty ? "stats: empty" : lines.joined(separator: "; "))
    }
  }

  /// ICE 状态名（大写，与 Android `IceConnectionState.name` 对齐）。
  static func iceStateName(_ state: RTCIceConnectionState) -> String {
    switch state {
    case .new: return "NEW"
    case .checking: return "CHECKING"
    case .connected: return "CONNECTED"
    case .completed: return "COMPLETED"
    case .failed: return "FAILED"
    case .disconnected: return "DISCONNECTED"
    case .closed: return "CLOSED"
    case .count: return "COUNT"
    @unknown default: return "UNKNOWN"
    }
  }

  /// 抓取当前渲染的最后一帧，返回 JPEG 编码数据；无可用画面时返回 nil。
  ///
  /// iOS 侧原生拉流信令尚未接入，此方法在真实直播接通后可正常复用；
  /// 当前无帧时由桥返回 NO_FRAME，Flutter 侧降级为占位图。
  func captureSnapshot() -> Data? {
    guard let frame = latestFrame else { return nil }
    guard let pixelBuffer = (frame.buffer as? RTCCVPixelBuffer)?.pixelBuffer else {
      return nil
    }
    let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
    let context = CIContext()
    guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
      return nil
    }
    var image = UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    image = image.rotated(byDegrees: frame.rotation.rawValue)
      .downscaled(toMaxWidth: 700)
    return image.jpegData(compressionQuality: 0.8)
  }

  private func ensurePeerConnectionFactory() -> RTCPeerConnectionFactory {
    if let peerConnectionFactory {
      return peerConnectionFactory
    }
    let encoderFactory = RTCDefaultVideoEncoderFactory()
    let decoderFactory = RTCDefaultVideoDecoderFactory()
    let factory = RTCPeerConnectionFactory(
      encoderFactory: encoderFactory,
      decoderFactory: decoderFactory
    )
    peerConnectionFactory = factory
    return factory
  }

  private func ensureRenderer() {
    if videoRendererView != nil {
      return
    }
    let view = RTCMTLVideoView()
    view.videoContentMode = .scaleAspectFit
    view.backgroundColor = .black
    let bridge = VideoRendererBridge(
      target: view,
      onFirstFrame: { [weak self] in
        self?.emit([
          "event": "firstFrameRendered",
          "playerId": self?.playerId,
        ])
        self?.onFirstFrameRendered?()
      },
      onSizeChanged: { [weak self] width, height in
        self?.emit([
          "event": "remoteVideoSizeChanged",
          "playerId": self?.playerId,
          "width": width,
          "height": height,
        ])
      },
      onFrame: { [weak self] frame in
        self?.latestFrame = frame
      }
    )
    videoRendererView = view
    videoRendererBridge = bridge
    if let containerView {
      attachRenderer(to: containerView)
    }
  }

  private func attachRenderer(to container: UIView) {
    guard let videoRendererView else { return }
    container.subviews.forEach { $0.removeFromSuperview() }
    videoRendererView.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(videoRendererView)
    NSLayoutConstraint.activate([
      videoRendererView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      videoRendererView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      videoRendererView.topAnchor.constraint(equalTo: container.topAnchor),
      videoRendererView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
    ])
  }

  private func ensurePeerConnection() -> RTCPeerConnection {
    if let peerConnection {
      return peerConnection
    }
    let configuration = RTCConfiguration()
    configuration.sdpSemantics = .unifiedPlan
    configuration.iceServers = iceServers.flatMap { $0.toRTC() }
    let constraints = RTCMediaConstraints(
      mandatoryConstraints: nil,
      optionalConstraints: nil
    )
    let factory = ensurePeerConnectionFactory()
    let connection = factory.peerConnection(
      with: configuration,
      constraints: constraints,
      delegate: self
    ) ?? {
      fatalError("Unable to create RTCPeerConnection.")
    }()
    addTransceivers(to: connection)
    peerConnection = connection
    return connection
  }

  private func addTransceivers(to connection: RTCPeerConnection) {
    let videoInit = RTCRtpTransceiverInit()
    videoInit.direction = .recvOnly
    let videoTransceiver = connection.addTransceiver(of: .video, init: videoInit)
    try? setCodecPreference(
      transceiver: videoTransceiver,
      mediaKind: kRTCMediaStreamTrackKindVideo,
      preferredCodec: resolveVideoCodec(media),
      preferredOnly: true
    )
    let audioEnabled = resolveAudioEnabled(media)
    if audioEnabled {
      let audioInit = RTCRtpTransceiverInit()
      // 直播支持对讲：音频 m-line 方向 sendrecv，复用同一条音轨做上行；
      // 点播（回看）不支持对讲，保持 recvOnly，避免改变设备侧协商。
      let talkCapable = (options["talk"] as? Bool) ?? false
      if talkCapable {
        let factory = ensurePeerConnectionFactory()
        let constraints = RTCMediaConstraints(
          mandatoryConstraints: nil,
          optionalConstraints: nil
        )
        let source = factory.audioSource(with: constraints)
        let track = factory.audioTrack(with: source, trackId: "webrtc_talk_audio")
        track.isEnabled = talkEnabled
        localAudioSource = source
        localAudioTrack = track
        audioInit.direction = .sendRecv
        audioTransceiver = connection.addTransceiver(with: track, init: audioInit)
      } else {
        audioInit.direction = .recvOnly
        audioTransceiver = connection.addTransceiver(of: .audio, init: audioInit)
      }
      try? setCodecPreference(
        transceiver: audioTransceiver,
        mediaKind: kRTCMediaStreamTrackKindAudio,
        preferredCodec: resolveAudioCodec(media),
        preferredOnly: true
      )
    }
  }

  /// 与直播一致：编解码从 StartRecord 响应的 Media 解析（录像真实录制参数）。
  private func resolveVideoCodec(_ media: [String: Any]?) -> String {
    guard
      let video = media?["Video"] as? [String: Any],
      let codec = video["Codec"] as? String,
      !codec.isEmpty
    else {
      return "H264"
    }
    switch codec.uppercased() {
    case "H264", "AVC":
      return "H264"
    case "H265", "HEVC":
      return "H265"
    default:
      return codec
    }
  }

  private func resolveAudioCodec(_ media: [String: Any]?) -> String {
    let codec = (media?["Audio"] as? [String: Any])?["Codec"] as? String
    switch codec?.uppercased() {
    case "G711U":
      return "PCMU"
    case "G711A":
      return "PCMA"
    case "OPUS":
      return "opus"
    default:
      return "PCMA"
    }
  }

  private func resolveAudioEnabled(_ media: [String: Any]?) -> Bool {
    if let enabled = (media?["Audio"] as? [String: Any])?["Enabled"] as? Bool {
      return enabled
    }
    return options["audio"] as? Bool ?? true
  }

  private func setCodecPreference(
    transceiver: RTCRtpTransceiver?,
    mediaKind: String,
    preferredCodec: String,
    preferredOnly: Bool = false
  ) throws {
    guard let transceiver else { return }
    let codecs = ensurePeerConnectionFactory()
      .rtpReceiverCapabilities(forKind: mediaKind)
      .codecs
    let preferred = codecs.filter { codec in
      codec.name.caseInsensitiveCompare(preferredCodec) == .orderedSame ||
        codec.mimeType.caseInsensitiveCompare("\(mediaKind)/\(preferredCodec)") == .orderedSame ||
        codec.mimeType.lowercased().hasSuffix("/\(preferredCodec.lowercased())")
    }
    guard !preferred.isEmpty else {
      throw makeSdpError("\(preferredCodec) codec not found in WebRTC capabilities.")
    }
    let preferredPayloads = Set(preferred.map { $0.preferredPayloadType })
    let ordered = preferredOnly
      ? preferred
      : preferred + codecs.filter { !preferredPayloads.contains($0.preferredPayloadType) }
    transceiver.setCodecPreferences(ordered)
  }

  private func applyPlaybackMute() {
    remoteAudioTrack?.isEnabled = !muted
  }

  /// 对讲开关：启用/禁用本地音轨（禁用即停止 RTP 上行，麦克风采集与直播
  /// 下行都不受影响），并在开启时确保音频会话处于激活状态。
  private func applyTalkEnabled() {
    localAudioTrack?.isEnabled = talkEnabled
    guard talkEnabled else { return }
    let session = RTCAudioSession.sharedInstance()
    session.lockForConfiguration()
    defer { session.unlockForConfiguration() }
    if !session.isActive {
      try? session.setActive(true)
    }
  }

  /// 把对讲发送编码对齐到设备 `AudioDecoder` 声明的编码（G711A/G711U/OPUS）。
  ///
  /// 只重排已协商的 sender codec 顺序（与 Android `alignTalkSendCodec` 同法）；
  /// 声明编码不在本次协商列表里时返回 false，由会话按 `TALK_CODEC_UNSUPPORTED` 处理。
  func alignTalkSendCodec(_ codec: String) -> Bool {
    guard let sender = audioTransceiver?.sender else { return false }
    let desired: String
    switch codec.uppercased() {
    case "G711A", "PCMA":
      desired = "PCMA"
    case "G711U", "PCMU":
      desired = "PCMU"
    case "OPUS":
      desired = "opus"
    default:
      return false
    }
    let parameters = sender.parameters
    guard
      let match = parameters.codecs.first(where: {
        $0.name.caseInsensitiveCompare(desired) == .orderedSame
      })
    else {
      return false
    }
    if parameters.codecs.first?.payloadType == match.payloadType {
      return true
    }
    parameters.codecs = [match]
      + parameters.codecs.filter { $0.payloadType != match.payloadType }
    sender.parameters = parameters
    return true
  }

  private func applyAudioRoute() {
    let session = AVAudioSession.sharedInstance()
    do {
      var options: AVAudioSession.CategoryOptions = [.allowBluetooth]
      if speakerEnabled {
        options.insert(.defaultToSpeaker)
      }
      try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
      try session.setActive(true)
      try session.overrideOutputAudioPort(speakerEnabled ? .speaker : .none)
    } catch {
      emit([
        "event": "error",
        "playerId": playerId,
        "code": "AUDIO_ROUTE_FAILED",
        "message": error.localizedDescription,
      ])
    }
  }

  private func emitIceCandidate(_ candidate: RTCIceCandidate) {
    emit([
      "event": "iceCandidate",
      "playerId": playerId,
      "candidate": [
        "candidate": candidate.sdp,
        "sdpMid": candidate.sdpMid,
        "sdpMLineIndex": Int(candidate.sdpMLineIndex),
      ],
    ])
  }

  private func makeSdpError(_ message: String) -> NSError {
    NSError(
      domain: "webrtc_live_player",
      code: -1,
      userInfo: [NSLocalizedDescriptionKey: message]
    )
  }
}

struct RTCIceServerConfig {
  let urls: [String]
  let credential: String?

  func toRTC() -> [RTCIceServer] {
    urls.map { url in
      let isTurn =
        url.lowercased().hasPrefix("turn:") || url.lowercased().hasPrefix("turns:")
      // 平台 TURN 临时凭据约定：username 与 credential 同为 TurnToken；
      // username 为空会导致 native CreatePeerConnection 校验失败。
      return RTCIceServer(
        urlStrings: [url],
        username: isTurn ? credential : nil,
        credential: isTurn ? credential : nil
      )
    }
  }
}

// MARK: - 录像点播（StartRecord）信令与数据模型

/// 建链成功后保存的会话参数（App 侧）。
struct NativeRecordSessionInfo {
  let userId: String
  let sessionId: String
  let accessToken: String
  let mqttUrl: String
  let publishTopic: String
  let subscribeTopic: String
  let mode: String?
  let publishSessionId: String?
  let iceServers: [RTCIceServerConfig]
  let media: [String: Any]?
}

/// 设备回放状态消息（`WebRTCPlaybackState`）。
struct NativePlaybackStateMessage {
  let state: String
  let sessionId: String
  let positionUtcMs: Int64?
  let reason: String?
}

/// 设备对讲开启回复中的音频解码能力（`Body.AudioDecoder`），App 按此编码发送。
struct NativeTalkAudioDecoder {
  let codec: String
  let sampleRate: Int
  let channels: Int
  let bitsPerSample: Int
}

/// 统一 WebRTC 信令（`WebRTCSignal`）的轻量结构。
struct NativeSignalMessage {
  let type: String
  let messageId: String
  let sessionId: String
  let sdp: String?
  let candidate: [String: Any]?
  /// 信封 `Code`：0 为成功；`nil` 视为失败（与 Android 判定一致）。
  var code: Int? = nil
  var errMsg: String? = nil
  /// `Body.Enabled`：对讲开关回显。
  var enabled: Bool? = nil
  var audioDecoder: NativeTalkAudioDecoder? = nil
}

/// 解析 `WebRTCPlaybackState`；非该 FuncName 或结构不合法返回 nil。
func parsePlaybackStateMessage(_ payload: String) -> NativePlaybackStateMessage? {
  guard
    let data = payload.data(using: .utf8),
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
    json["FuncName"] as? String == "WebRTCPlaybackState",
    let body = json["Body"] as? [String: Any],
    body["Type"] as? String == "state",
    let state = body["State"] as? String,
    !state.isEmpty,
    let sessionId = body["SessionID"] as? String,
    !sessionId.isEmpty
  else {
    return nil
  }
  let positionUtcMs: Int64?
  if let number = body["PositionUtcMs"] as? NSNumber {
    positionUtcMs = number.int64Value
  } else if let string = body["PositionUtcMs"] as? String {
    positionUtcMs = Int64(string)
  } else {
    positionUtcMs = nil
  }
  let reason = (body["Reason"] as? String).flatMap { $0.isEmpty ? nil : $0 }
  return NativePlaybackStateMessage(
    state: state,
    sessionId: sessionId,
    positionUtcMs: positionUtcMs,
    reason: reason
  )
}

/// 解析 `WebRTCSignal` 消息（join/joined/peer_joined/offer/answer/candidate/ping/pong）。
func parseSignalMessage(_ payload: String) -> NativeSignalMessage? {
  guard
    let data = payload.data(using: .utf8),
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
    let body = json["Body"] as? [String: Any],
    let type = body["Type"] as? String,
    let messageId = body["MessageID"] as? String,
    let sessionId = body["SessionID"] as? String
  else {
    return nil
  }
  let sdp = (body["SDP"] as? String).flatMap { $0.isEmpty ? nil : $0 }
  let candidate = body["Candidate"] as? [String: Any]
  let code: Int?
  if let value = json["Code"] as? NSNumber {
    code = value.intValue
  } else if let value = json["Code"] as? String {
    code = Int(value)
  } else {
    code = nil
  }
  let errMsg = (json["ErrMsg"] as? String).flatMap { $0.isEmpty ? nil : $0 }
  let enabled: Bool?
  switch body["Enabled"] {
  case let value as Bool:
    enabled = value
  case let value as NSNumber:
    enabled = value.intValue != 0
  case let value as String:
    enabled = value.caseInsensitiveCompare("true") == .orderedSame
  default:
    enabled = nil
  }
  var audioDecoder: NativeTalkAudioDecoder?
  if let raw = body["AudioDecoder"] as? [String: Any],
     let codec = (raw["Codec"] as? String).flatMap({ $0.isEmpty ? nil : $0 }) {
    audioDecoder = NativeTalkAudioDecoder(
      codec: codec,
      sampleRate: (raw["SampleRate"] as? NSNumber)?.intValue ?? 0,
      channels: (raw["Channels"] as? NSNumber)?.intValue ?? 0,
      bitsPerSample: (raw["BitsPerSample"] as? NSNumber)?.intValue ?? 0
    )
  }
  return NativeSignalMessage(
    type: type,
    messageId: messageId,
    sessionId: sessionId,
    sdp: sdp,
    candidate: candidate,
    code: code,
    errMsg: errMsg,
    enabled: enabled,
    audioDecoder: audioDecoder
  )
}

/// 组装 `WebRTCSignal` 信封（App 上行）。
func buildSignalEnvelope(
  type: String,
  messageId: String,
  sessionId: String,
  accessToken: String? = nil,
  userId: String? = nil,
  sdp: String? = nil,
  candidate: [String: Any]? = nil,
  enabled: Bool? = nil
) -> String {
  var body: [String: Any] = [
    "Type": type,
    "MessageID": messageId,
    "SessionID": sessionId,
    "Role": "app",
  ]
  accessToken.flatMap { body["AccessToken"] = $0 }
  userId.flatMap { body["UserID"] = $0 }
  sdp.flatMap { body["SDP"] = $0 }
  candidate.flatMap { body["Candidate"] = $0 }
  enabled.flatMap { body["Enabled"] = $0 }
  return jsonString(
    [
      "SeqID": "\(Int(Date().timeIntervalSince1970 * 1000))",
      "Code": 0,
      "ErrMsg": "",
      "FuncName": "WebRTCSignal",
      "Body": body,
    ]
  )
}

/// 组装录像点播控制命令信封（`ControlWebRTCPlayback`，App → 设备）。
func buildPlaybackControlEnvelope(
  action: String,
  messageId: String,
  commandId: String,
  sessionId: String,
  startUtcMs: Int64 = 0,
  endUtcMs: Int64 = 0,
  positionUtcMs: Int64 = 0
) -> String {
  let body: [String: Any] = [
    "Type": "command",
    "SessionID": sessionId,
    "Role": "app",
    "MessageID": messageId,
    "CommandID": commandId,
    "Action": action,
  ]
  let bodyWithParams: [String: Any]
  switch action {
  case "start":
    bodyWithParams = body.merging(
      [
        "StartUtcMs": startUtcMs,
        "EndUtcMs": endUtcMs,
        "Audio": false,
      ]
    ) { _, new in new }
  case "seek":
    bodyWithParams = body.merging(["PositionUtcMs": positionUtcMs]) { _, new in new }
  default:
    bodyWithParams = body
  }
  return jsonString(
    [
      "SeqID": "\(Int(Date().timeIntervalSince1970 * 1000))",
      "Code": 0,
      "ErrMsg": "",
      "FuncName": "ControlWebRTCPlayback",
      "Body": bodyWithParams,
    ]
  )
}

func jsonString(_ value: [String: Any]) -> String {
  guard
    let data = try? JSONSerialization.data(withJSONObject: value),
    let string = String(data: data, encoding: .utf8)
  else {
    return "{}"
  }
  return string
}

func maskSecretForLog(_ value: String) -> String {
  guard !value.isEmpty else { return "<empty>" }
  if value.count <= 8 { return "***\(value.suffix(1))" }
  return "\(value.prefix(4))***\(value.suffix(4))"
}

func newWebRtcMessageId(prefix: String) -> String {
  return "\(prefix)-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(8))"
}

// MARK: - MQTT over WebSocket 客户端

/// 手写 MQTT 客户端：连接/订阅/发布/信令等待，供直播与点播会话共用。
///
/// 传输层按后端下发地址自动选择（与 Android `WebrtcMqttClient` 同口径）：
/// - `mqtts://` / `ssl://`：MQTT over TLS 原始 TCP（生产环境就是这种，端口 8883）；
/// - `mqtt://` / `tcp://`：MQTT over 明文 TCP；
/// - `ws://` / `wss://`：MQTT over WebSocket（仅在该环境明确下发 ws/wss 时使用）。
///
/// 注意：`URLSessionWebSocketTask` 遇到非 ws/wss scheme 会直接抛 ObjC 异常，
/// Swift 无法 catch（会导致 SIGABRT），所以必须在校验 scheme 后分流。
final class NativeMqttClient {
  private let mqttUrl: String
  private let clientId: String?
  private let username: String
  private let password: String
  private let connectTimeoutMs: Int
  private let onMessage: (String, String) -> Void
  private let onError: (Error) -> Void

  private let latchLock = NSLock()
  private let stoppedLock = NSLock()
  private let bufferLock = NSLock()
  private var latches: [String: DispatchSemaphore] = [:]
  /// 已到达但还没被消费的信令类型。信号到达时只标记、不删除 latch，
  /// 否则「先到达、后 await」会误报 No pending wait。
  private var signaledTypes: Set<String> = []
  private var socketTask: URLSessionWebSocketTask?
  private var urlSession: URLSession?
  private var tcpConnection: NWConnection?
  private let ioQueue = DispatchQueue(label: "webrtc-mqtt-io")
  private var receiveBuffer = Data()
  private var stopped = false
  private var nextPacketId = 1
  /// CONNACK 等待状态：ioQueue 写、sessionQueue 读，必须加锁，避免跨线程可见性问题
  /// 导致「CONNACK 其实到了但等待方没被唤醒」。
  private let connAckLock = NSLock()
  private var connAckWaiter: DispatchSemaphore?
  private var connAckPacket: MqttPacket?
  private var connAckFailure: String?

  /// 连接/发送回调里跨线程写一个结果，避免并发写裸变量。
  private final class CallbackState {
    private let lock = NSLock()
    private var value: Error?
    private var waiting: Error?
    private var ready = false

    func set(_ error: Error?) {
      lock.lock()
      value = error
      lock.unlock()
    }

    func get() -> Error? {
      lock.lock()
      defer { lock.unlock() }
      return value
    }

    func setWaiting(_ error: Error?) {
      lock.lock()
      waiting = error
      lock.unlock()
    }

    func waitingDescription() -> String? {
      lock.lock()
      defer { lock.unlock() }
      return waiting?.localizedDescription
    }

    func markReady() {
      lock.lock()
      ready = true
      lock.unlock()
    }

    func isReady() -> Bool {
      lock.lock()
      defer { lock.unlock() }
      return ready
    }
  }

  init(
    mqttUrl: String,
    clientId: String?,
    username: String,
    password: String,
    connectTimeoutMs: Int,
    onMessage: @escaping (String, String) -> Void,
    onError: @escaping (Error) -> Void
  ) {
    self.mqttUrl = mqttUrl
    self.clientId = clientId
    self.username = username
    self.password = password
    self.connectTimeoutMs = connectTimeoutMs
    self.onMessage = onMessage
    self.onError = onError
  }

  func connect() throws {
    guard let url = URL(string: mqttUrl), let host = url.host, !host.isEmpty else {
      throw MqttError.message("MQTT URL is invalid: \(mqttUrl)")
    }
    let scheme = (url.scheme ?? "").lowercased()
    let port = url.port ?? (scheme == "wss" || scheme == "mqtts" || scheme == "ssl" ? 8883 : 1883)
    let target = "\(scheme)://\(host):\(port)"
    let startedAtMs = Int(Date().timeIntervalSince1970 * 1000)
    var stage = "transportOpen"
    NSLog("[WebRtcMqtt] connect begin target=%@ user=%@", target, username)
    do {
      switch scheme {
      case "ws", "wss":
        try openWebSocket(url)
      case "mqtts", "ssl":
        try openTcp(host: host, port: port, secure: true)
      case "mqtt", "tcp":
        try openTcp(host: host, port: port, secure: false)
      default:
        throw MqttError.message("Unsupported MQTT URL scheme: \(scheme).")
      }
      stage = "connackSend"
      connAckLock.lock()
      connAckPacket = nil
      connAckFailure = nil
      connAckLock.unlock()
      try sendBinary(buildConnectPacket())
      stage = "connackWait"
      let packet = try waitForConnAck(timeoutMs: connectTimeoutMs, target: target)
      stage = "connackCheck"
      guard
        packet.type == 2,
        packet.body.count >= 2,
        packet.body[1] == 0
      else {
        var code = -1
        if packet.body.count >= 2 {
          code = Int(packet.body[1])
        }
        close()
        throw MqttError.message("MQTT connect rejected target=\(target) rc=\(code)")
      }
      NSLog(
        "[WebRtcMqtt] connect success target=%@ elapsedMs=%d",
        target,
        Int(Date().timeIntervalSince1970 * 1000) - startedAtMs
      )
    } catch {
      NSLog(
        "[WebRtcMqtt] connect failed stage=%@ target=%@ error=%@",
        stage,
        target,
        error.localizedDescription
      )
      if !(error is MqttError) {
        close()
      }
      throw error
    }
  }

  func subscribe(topic: String) throws {
    try sendBinary(buildSubscribePacket(topic: topic))
  }

  func publish(topic: String, payload: String) throws {
    try sendBinary(buildPublishPacket(topic: topic, payload: payload))
  }

  func awaitMessage(type: String, timeoutMs: Int) throws {
    try awaitExpectedMessage(type, timeoutMs: timeoutMs)
  }

  /// 先挂等待再发布：避免 `joined` 等回包抢在 publish 返回前到达而丢信号。
  func expectMessage(_ type: String) {
    let semaphore = DispatchSemaphore(value: 0)
    latchLock.lock()
    latches[type] = semaphore
    // 不清理 signaledTypes：万一信号在本客户端注册前就到了（同一会话内），
    // 保留「已到达」标记，await 时能立刻消费掉，不会白等到超时。
    latchLock.unlock()
  }

  /// 等待 [expectMessage] 挂好的信号。
  ///
  /// 三种情况都要正确处理：
  /// - 还没到达：正常阻塞等待，超时报错；
  /// - 已经到达（设备回包比 await 快，或没先调 expectMessage）：直接消费，不再等；
  /// - 没注册过 latch：现挂一个再等，避免误报 "No pending wait"。
  func awaitExpectedMessage(_ type: String, timeoutMs: Int) throws {
    latchLock.lock()
    let semaphore: DispatchSemaphore
    if let existing = latches[type] {
      semaphore = existing
    } else {
      let created = DispatchSemaphore(value: 0)
      latches[type] = created
      semaphore = created
    }
    let alreadyArrived = signaledTypes.contains(type)
    latchLock.unlock()

    if !alreadyArrived {
      let result = semaphore.wait(timeout: .now() + .milliseconds(timeoutMs))
      if result == .timedOut {
        latchLock.lock()
        latches.removeValue(forKey: type)
        signaledTypes.remove(type)
        latchLock.unlock()
        throw MqttError.message("Timed out waiting for \(type).")
      }
    }
    latchLock.lock()
    latches.removeValue(forKey: type)
    signaledTypes.remove(type)
    latchLock.unlock()
  }

  func markSignalType(_ type: String) {
    latchLock.lock()
    signaledTypes.insert(type)
    let semaphore = latches[type]
    latchLock.unlock()
    semaphore?.signal()
  }

  func close() {
    stoppedLock.lock()
    stopped = true
    stoppedLock.unlock()
    failConnAckWaiter("MQTT connection closed.")
    socketTask?.cancel(with: .goingAway, reason: nil)
    socketTask = nil
    urlSession?.invalidateAndCancel()
    urlSession = nil
    tcpConnection?.cancel()
    tcpConnection = nil
  }

  private var isStopped: Bool {
    stoppedLock.lock()
    defer { stoppedLock.unlock() }
    return stopped
  }

  // MARK: - 传输层

  private func openWebSocket(_ url: URL) throws {
    let configuration = URLSessionConfiguration.default
    configuration.timeoutIntervalForRequest = Double(connectTimeoutMs) / 1000.0
    let session = URLSession(configuration: configuration)
    urlSession = session
    let task = session.webSocketTask(with: url)
    socketTask = task
    task.resume()
    receiveWebSocket()
  }

  /// 构造 TLS 参数。
  ///
  /// - 域名主机：显式 SNI + 系统默认校验（含主机名），最严格。
  /// - **IP 主机**：平台在测试/私有化环境会把 `MqttURL` 下发成 IP
  ///   （如 `mqtts://1.116.113.108:8883`），而证书只签了 `*.zhushiai.com`。
  ///   Android 的 `SSLSocket` 不做主机名校验，所以那边能连；iOS 默认校验会
  ///   因「IP address mismatch」一直卡在 waiting。这里保留证书链校验、只跳过
  ///   主机名匹配（IP 本来也无法做主机名匹配），行为与 Android 对齐。
  private func makeTlsOptions(host: String) -> NWProtocolTLS.Options {
    let tls = NWProtocolTLS.Options()
    if isIpLiteral(host) {
      sec_protocol_options_set_verify_block(
        tls.securityProtocolOptions,
        { _, trust, complete in
          let secTrust = sec_trust_copy_ref(trust).takeRetainedValue()
          // hostname 传 nil：只校验证书链与有效期，不校验主机名。
          SecTrustSetPolicies(secTrust, SecPolicyCreateSSL(true, nil))
          var error: CFError?
          let trusted = SecTrustEvaluateWithError(secTrust, &error)
          if !trusted {
            NSLog(
              "[WebRtcMqtt] tls chain verification failed host=%@ error=%@",
              host,
              error?.localizedDescription ?? "unknown"
            )
          }
          complete(trusted)
        },
        ioQueue
      )
    } else {
      sec_protocol_options_set_tls_server_name(tls.securityProtocolOptions, host)
    }
    return tls
  }

  private func isIpLiteral(_ host: String) -> Bool {
    if IPv4Address(host) != nil { return true }
    if IPv6Address(host) != nil { return true }
    return false
  }

  private func openTcp(host: String, port: Int, secure: Bool) throws {
    guard let nwPort = NWEndpoint.Port(rawValue: UInt16(truncatingIfNeeded: port)) else {
      throw MqttError.message("MQTT port is invalid: \(port).")
    }
    var tlsOptions: NWProtocolTLS.Options?
    if secure {
      tlsOptions = makeTlsOptions(host: host)
    }
    let parameters = NWParameters(tls: tlsOptions, tcp: NWProtocolTCP.Options())
    let connection = NWConnection(
      host: NWEndpoint.Host(host),
      port: nwPort,
      using: parameters
    )
    tcpConnection = connection

    let readySemaphore = DispatchSemaphore(value: 0)
    let state = CallbackState()
    connection.stateUpdateHandler = { [weak self] nwState in
      switch nwState {
      case .ready:
        state.markReady()
        readySemaphore.signal()
      case .failed(let error):
        if state.isReady() {
          // 已建连后的断线：交给会话按 MQTT_ERROR 处理（可能触发自动重连）。
          if let self, !self.isStopped {
            self.onError(error)
          }
        } else {
          state.set(error)
          readySemaphore.signal()
        }
      case .cancelled:
        if state.isReady() {
          if let self, !self.isStopped {
            self.onError(MqttError.message("MQTT connection was cancelled."))
          }
        } else {
          state.set(MqttError.message("MQTT connection was cancelled."))
          readySemaphore.signal()
        }
      case .waiting(let error):
        // NWConnection 会自己重试；但把原因留下来，超时/失败时才能解释清楚
        // （典型：证书校验不过会一直停在 waiting）。
        state.setWaiting(error)
      case .preparing, .setup:
        break
      @unknown default:
        break
      }
    }
    connection.start(queue: ioQueue)
    if readySemaphore.wait(timeout: .now() + .milliseconds(connectTimeoutMs)) == .timedOut {
      connection.cancel()
      let waiting = state.waitingDescription()
      throw MqttError.message(
        "MQTT TCP connect timed out. target=\(host):\(port)"
          + (waiting.map { " waiting=\($0)" } ?? "")
      )
    }
    if let error = state.get() {
      connection.cancel()
      throw error
    }
    receiveTcp()
  }

  private func receiveWebSocket() {
    guard let task = socketTask, !isStopped else { return }
    task.receive { [weak self] result in
      guard let self else { return }
      switch result {
      case .success(let message):
        let data: Data?
        switch message {
        case .data(let binary):
          data = binary
        case .string(let string):
          data = string.data(using: .utf8)
        @unknown default:
          data = nil
        }
        if let data {
          self.appendAndDispatch(data)
        }
        self.receiveWebSocket()
      case .failure(let error):
        self.failConnAckWaiter("MQTT transport error: \(error.localizedDescription)")
        if !self.isStopped {
          self.onError(error)
        }
      }
    }
  }

  private func receiveTcp() {
    guard let connection = tcpConnection, !isStopped else { return }
    connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) {
      [weak self] data, _, isComplete, error in
      guard let self else { return }
      if let data, !data.isEmpty {
        self.appendAndDispatch(data)
      }
      if let error {
        self.failConnAckWaiter("MQTT transport error: \(error.localizedDescription)")
        if !self.isStopped {
          self.onError(error)
        }
        return
      }
      if isComplete {
        self.failConnAckWaiter("MQTT connection closed by peer before CONNACK.")
        if !self.isStopped {
          self.onError(MqttError.message("MQTT connection closed by peer."))
        }
        return
      }
      self.receiveTcp()
    }
  }

  /// 把收到的字节追加进缓冲，并按 MQTT 帧格式切出所有完整报文。
  /// 原始 TCP 会粘包/拆包，必须按 `remaining length` 自己分帧。
  private func appendAndDispatch(_ data: Data) {
    var packets: [MqttPacket] = []
    bufferLock.lock()
    receiveBuffer.append(data)
    while let packet = takeMqttPacket(from: &receiveBuffer) {
      packets.append(packet)
    }
    bufferLock.unlock()
    for packet in packets {
      handleMqttPacket(packet)
    }
  }

  /// 等待 CONNACK：超时 / 传输层报错 / 对端关闭都会立刻返回，不再干等满超时。
  private func waitForConnAck(timeoutMs: Int, target: String) throws -> MqttPacket {
    let semaphore = DispatchSemaphore(value: 0)
    connAckLock.lock()
    connAckWaiter = semaphore
    let immediatePacket = connAckPacket
    let immediateFailure = connAckFailure
    connAckLock.unlock()
    if let immediatePacket { return immediatePacket }
    if let immediateFailure { throw MqttError.message(immediateFailure) }
    if semaphore.wait(timeout: .now() + .milliseconds(timeoutMs)) == .timedOut {
      connAckLock.lock()
      connAckWaiter = nil
      connAckLock.unlock()
      throw MqttError.message("MQTT CONNACK timeout target=\(target)")
    }
    connAckLock.lock()
    let packet = connAckPacket
    let failure = connAckFailure
    connAckWaiter = nil
    connAckLock.unlock()
    if let packet { return packet }
    throw MqttError.message(failure ?? "MQTT CONNACK lost target=\(target)")
  }

  private func failConnAckWaiter(_ reason: String) {
    connAckLock.lock()
    if connAckFailure == nil {
      connAckFailure = reason
    }
    let waiter = connAckWaiter
    connAckLock.unlock()
    waiter?.signal()
  }

  private func handleMqttPacket(_ packet: MqttPacket) {
    if packet.type == 3 {
      let parsed = parsePublishPacket(packet.body)
      onMessage(parsed.topic, parsed.payload)
    } else if packet.type == 2 {
      connAckLock.lock()
      connAckPacket = packet
      let waiter = connAckWaiter
      connAckLock.unlock()
      waiter?.signal()
    }
  }

  private func sendBinary(_ packet: Data) throws {
    if let task = socketTask {
      let semaphore = DispatchSemaphore(value: 0)
      let state = CallbackState()
      task.send(.data(packet)) { error in
        state.set(error)
        semaphore.signal()
      }
      _ = semaphore.wait(timeout: .now() + .seconds(10))
      if let error = state.get() {
        throw error
      }
      return
    }
    guard let connection = tcpConnection else {
      throw MqttError.message("MQTT socket is closed.")
    }
    let semaphore = DispatchSemaphore(value: 0)
    let state = CallbackState()
    connection.send(content: packet, completion: .contentProcessed { error in
      state.set(error)
      semaphore.signal()
    })
    if semaphore.wait(timeout: .now() + .seconds(10)) == .timedOut {
      throw MqttError.message("MQTT send timed out.")
    }
    if let error = state.get() {
      throw error
    }
  }

  private func buildConnectPacket() -> Data {
    let client = clientId ?? "ios_webrtc_\(UUID().uuidString)"
    var payload = Data()
    appendMqttString(&payload, client)
    appendMqttString(&payload, username)
    appendMqttString(&payload, password)
    var variableHeader = Data()
    appendMqttString(&variableHeader, "MQTT")
    variableHeader.append(4)
    variableHeader.append(0xC2)
    variableHeader.append(0)
    variableHeader.append(30)
    return buildMqttPacket(0x10, variableHeader + payload)
  }

  private func buildSubscribePacket(topic: String) -> Data {
    let packetId = nextPacketId
    nextPacketId = nextPacketId == 65535 ? 1 : nextPacketId + 1
    var body = Data()
    body.append(UInt8((packetId >> 8) & 0xFF))
    body.append(UInt8(packetId & 0xFF))
    appendMqttString(&body, topic)
    body.append(0)
    return buildMqttPacket(0x82, body)
  }

  private func buildPublishPacket(topic: String, payload: String) -> Data {
    var body = Data()
    appendMqttString(&body, topic)
    body.append(payload.data(using: .utf8) ?? Data())
    return buildMqttPacket(0x30, body)
  }
}

/// 从缓冲区切出一个完整 MQTT 报文（不够完整时返回 nil，缓冲保持不变）。
private func takeMqttPacket(from buffer: inout Data) -> MqttPacket? {
  guard let first = buffer.first else { return nil }
  var offset = 1
  var multiplier = 1
  var length = 0
  var encoded = 0
  repeat {
    guard offset < buffer.count else { return nil }
    encoded = Int(buffer[buffer.startIndex + offset])
    offset += 1
    length += (encoded & 0x7F) * multiplier
    multiplier *= 128
    if multiplier > 128 * 128 * 128 {
      buffer.removeAll()
      return nil
    }
  } while (encoded & 0x80) != 0
  let total = offset + length
  guard buffer.count >= total else { return nil }
  let body = buffer.subdata(in: offset..<total)
  buffer.removeSubrange(0..<total)
  return MqttPacket(type: Int(first) >> 4, body: body)
}

private struct MqttPacket {
  let type: Int
  let body: Data
}

enum MqttError: LocalizedError {
  case message(String)

  /// 必须实现：否则 Swift 枚举错误的 `localizedDescription` 只会输出
  /// 「Runner.MqttError error 0.」，Dart 侧和真机日志里完全看不出失败阶段。
  var errorDescription: String? {
    switch self {
    case .message(let text):
      return text
    }
  }
}

private func buildMqttPacket(_ header: UInt8, _ body: Data) -> Data {
  var packet = Data([header])
  packet.append(encodeMqttRemainingLength(body.count))
  packet.append(body)
  return packet
}

private func encodeMqttRemainingLength(_ value: Int) -> Data {
  var remaining = value
  var bytes = Data()
  repeat {
    var encodedByte = remaining % 128
    remaining /= 128
    if remaining > 0 {
      encodedByte |= 0x80
    }
    bytes.append(UInt8(encodedByte))
  } while remaining > 0
  return bytes
}

private func parseMqttPacket(_ data: Data) -> MqttPacket? {
  guard let first = data.first else { return nil }
  var offset = 1
  var multiplier = 1
  var value = 0
  var encoded = 0
  repeat {
    guard offset < data.count else { return nil }
    encoded = Int(data[data.index(data.startIndex, offsetBy: offset)])
    offset += 1
    value += (encoded & 0x7F) * multiplier
    multiplier *= 128
    if multiplier > 128 * 128 * 128 {
      return nil
    }
  } while (encoded & 0x80) != 0
  guard data.count >= offset + value else { return nil }
  let body = data.subdata(in: offset..<(offset + value))
  return MqttPacket(type: Int(first) >> 4, body: body)
}

private func parsePublishPacket(_ body: Data) -> (topic: String, payload: String) {
  guard body.count >= 2 else { return ("", "") }
  let topicLength = (Int(body[0]) << 8) | Int(body[1])
  let topicStart = 2
  let topicEnd = topicStart + topicLength
  guard body.count >= topicEnd else { return ("", "") }
  let topicData = body.subdata(in: topicStart..<topicEnd)
  let payloadData = body.subdata(in: topicEnd..<body.count)
  return (
    String(data: topicData, encoding: .utf8) ?? "",
    String(data: payloadData, encoding: .utf8) ?? ""
  )
}

private func appendMqttString(_ data: inout Data, _ value: String) {
  let bytes = value.data(using: .utf8) ?? Data()
  data.append(UInt8((bytes.count >> 8) & 0xFF))
  data.append(UInt8(bytes.count & 0xFF))
  data.append(bytes)
}

// MARK: - 录像点播会话

/// 录像点播会话（StartRecord）：建链 → MQTT over WebSocket → join/offer/answer/ICE
/// → 控制命令（ControlWebRTCPlayback）与设备状态（WebRTCPlaybackState）。
/// 退出时先发 Action=stop，再调 `playback/stop` 回收会话。
final class NativeRecordPlaybackSession {
  private weak var player: NativeWebRtcPlayer?
  private let playerId: Int
  private let emit: ([String: Any?]) -> Void
  private let config: [String: Any]
  private let request: [String: Any]
  private let baseUrl: String

  private let sessionQueue = DispatchQueue(label: "webrtc-record-session")
  private let heartbeatQueue = DispatchQueue(label: "webrtc-record-heartbeat")
  private var heartbeatWorkItem: DispatchWorkItem?
  private let stoppedLock = NSLock()
  private var stopped = false
  private var mqttClient: NativeMqttClient?
  private var sessionInfo: NativeRecordSessionInfo?
  private var stage = "idle"
  private var controlSequence = 1
  private var statsReportScheduled = false

  init(
    player: NativeWebRtcPlayer,
    config: [String: Any],
    request: [String: Any],
    baseUrl: String
  ) {
    self.player = player
    self.playerId = player.playerId
    self.emit = player.emit
    self.config = config
    self.request = request
    self.baseUrl = baseUrl
  }

  func start() {
    sessionQueue.async { [weak self] in
      guard let self else { return }
      do {
        try self.runPlayback()
      } catch {
        if !self.isStopped {
          self.emit([
            "event": "error",
            "playerId": self.playerId,
            "code": signalingFailureCode(error, fallback: "RECORD_PLAYBACK_FAILED"),
            "message": error.localizedDescription,
            "stage": self.stage,
          ])
        }
      }
    }
  }

  /// 退出会话：先发 Action=stop（不回 ack），再调 `playback/stop` 让平台回收
  /// Session，最后关闭 MQTT。异常退出时平台会在 TTL 到期后自动下发 StopWebRTC。
  func stop() {
    stoppedLock.lock()
    if stopped {
      stoppedLock.unlock()
      return
    }
    playbackNativeLog("session stop playerId=\(playerId)")
    stopped = true
    stoppedLock.unlock()
    stopHeartbeat()
    // 必须强引用 self：store.remove() 随后会把这个 session 从字典里摘掉，
    // weak 捕获会让对象在 stop 协议执行前就释放 —— 表现为 playback/stop 从未
    // 发出、平台会话一直占着设备，直播再开流被拒 WEBRTC_SESSION_USER_BUSY。
    let queue = DispatchQueue(label: "webrtc-record-stop")
    queue.async { [self] in
      runStopProtocol()
    }
  }

  func sendControl(
    action: String,
    startUtcMs: Int64,
    endUtcMs: Int64,
    positionUtcMs: Int64
  ) {
    guard !isStopped, let session = sessionInfo, let client = mqttClient else { return }
    let commandId = "cmd-\(Int(Date().timeIntervalSince1970 * 1000))-\(controlSequence)"
    controlSequence += 1
    let envelope = buildPlaybackControlEnvelope(
      action: action,
      messageId: newWebRtcMessageId(prefix: "sig-playback"),
      commandId: commandId,
      sessionId: session.sessionId,
      startUtcMs: startUtcMs,
      endUtcMs: endUtcMs,
      positionUtcMs: positionUtcMs
    )
    do {
      try client.publish(topic: session.publishTopic, payload: envelope)
      playbackNativeLog(
        "control published action=\(action) commandId=\(commandId) start=\(startUtcMs) "
          + "end=\(endUtcMs) position=\(positionUtcMs)"
      )
    } catch {
      playbackNativeLog("control publish FAILED action=\(action) error=\(error.localizedDescription)")
    }
  }

  func publishLocalIceCandidate(_ candidate: [String: Any]) {
    guard !isStopped, let session = sessionInfo, let client = mqttClient else { return }
    let envelope = buildSignalEnvelope(
      type: "candidate",
      messageId: newWebRtcMessageId(prefix: "sig-candidate"),
      sessionId: session.sessionId,
      userId: session.userId,
      candidate: candidate
    )
    do {
      try client.publish(topic: session.publishTopic, payload: envelope)
      emitDiagnostic("localCandidate=\(mqttCandidateType(candidate["candidate"] as? String)) published")
    } catch {
      emitDiagnostic("localCandidate publish failed: \(error.localizedDescription)")
    }
  }

  private func runPlayback() throws {
    // 没有 App 下发的用户级信令账号就不建流：与 Android 同一口径，不再回退
    // 任何写死账号（历史 `app_user_1` 账号已删除）。
    stage = "mqttCredentials"
    let mqttCredentials = try requireSignalingMqttCredentials(config)
    emitState("creatingSession")
    stage = "startRecordSession"
    let session = try startRecordSession()
    sessionInfo = session
    emitSessionReady(session)

    emitState("connectingMqtt")
    stage = "mqttConnect"
    let client = NativeMqttClient(
      mqttUrl: session.mqttUrl,
      clientId: config["mqttClientId"] as? String,
      username: mqttCredentials.username,
      password: mqttCredentials.password,
      connectTimeoutMs: config["connectTimeoutMs"] as? Int ?? 10000,
      onMessage: { [weak self] _, payload in
        self?.handleSignalMessage(session, payload)
      },
      onError: { [weak self] error in
        guard let self, !self.isStopped else { return }
        self.emit([
          "event": "error",
          "playerId": self.playerId,
          "code": "MQTT_ERROR",
          "message": error.localizedDescription,
        ])
      }
    )
    mqttClient = client
    try client.connect()
    stage = "mqttSubscribe"
    try client.subscribe(topic: session.subscribeTopic)

    emitState("joining")
    stage = "mqttJoin"
    // 先把两个 latch 都挂好再发 join：设备回包很快，`joined`/`peer_joined`
    // 可能在 publish 返回前就到达，晚注册会丢信号（真机表现为 peerJoined 事件
    // 已经到了、紧接着却报 waiting for peer_joined 超时）。
    client.expectMessage("joined")
    client.expectMessage("peer_joined")
    try client.publish(
      topic: session.publishTopic,
      payload: buildSignalEnvelope(
        type: "join",
        messageId: newWebRtcMessageId(prefix: "sig-join-app"),
        sessionId: session.sessionId,
        accessToken: session.accessToken,
        userId: session.userId
      )
    )
    try client.awaitExpectedMessage(
      "joined",
      timeoutMs: config["signalingTimeoutMs"] as? Int ?? 10000
    )
    startHeartbeat()
    emitState("waitingPeer")
    stage = "waitPeerJoined"
    try client.awaitExpectedMessage(
      "peer_joined",
      timeoutMs: config["signalingTimeoutMs"] as? Int ?? 10000
    )
    guard !isStopped else { return }

    stage = "attachRenderer"
    // UIKit 渲染视图必须在主线程创建（会话运行在后台队列）。
    let startOptions: [String: Any] = [
      "audio": request["audio"] as? Bool ?? true,
      "streamId": request["streamId"] as? Int ?? 0,
      "enableLog": config["enableLog"] as? Bool ?? false,
      "record": true,
    ]
    DispatchQueue.main.sync {
      player?.start(
        iceServers: session.iceServers.isEmpty ? configIceServers() : session.iceServers,
        options: startOptions,
        media: session.media
      )
    }
    emitState("creatingOffer")
    stage = "createOffer"
    guard let player else {
      throw NSError(
        domain: "webrtc_live_player",
        code: -1,
        userInfo: [NSLocalizedDescriptionKey: "Player is unavailable."]
      )
    }
    let offer = try player.createOffer()
    guard !offer.isEmpty else {
      throw NSError(
        domain: "webrtc_live_player",
        code: -1,
        userInfo: [NSLocalizedDescriptionKey: "Create offer failed."]
      )
    }
    stage = "publishOffer"
    try client.publish(
      topic: session.publishTopic,
      payload: buildSignalEnvelope(
        type: "offer",
        messageId: newWebRtcMessageId(prefix: "sig-offer"),
        sessionId: session.sessionId,
        userId: session.userId,
        sdp: offer
      )
    )
    emitDiagnostic(
      "offer codecs=\(sdpCodecList(offer)) dirs=\(sdpMediaDirections(offer))"
    )
    emitState("connectingWebRtc")
    stage = "awaitAnswer"
  }

  private func startRecordSession() throws -> NativeRecordSessionInfo {
    let accessToken = try fetchDeviceAccessToken()
    guard
      let url = coalballpetApiURL(
        baseUrl: baseUrl,
        path: "/device/media/webrtc/playback/start"
      )
    else {
      throw MqttError.message("Playback start URL is invalid.")
    }
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
    let body: [String: Any] = [
      "CompanyId": request["companyId"] as? String ?? "",
      "ProductId": request["productId"] as? String ?? "",
      "License": request["license"] as? String ?? "",
      "UserID": request["userId"] as? String ?? "",
      "CamID": request["camId"] as? Int ?? 0,
      "StreamID": request["streamId"] as? Int ?? 0,
      "Audio": request["audio"] as? Bool ?? true,
      "Talk": false,
      "TimeoutMs": request["timeoutMs"] as? Int ?? 10000,
    ]
    // 老版本不传 Mode：仅分享/多观众场景走平台汇聚 relay。
    var startRecordBody = body
    if let mode = request["mode"] as? String, !mode.isEmpty {
      startRecordBody["Mode"] = mode
    }
    urlRequest.httpBody = try JSONSerialization.data(withJSONObject: startRecordBody)
    let timeoutMs = request["timeoutMs"] as? Int ?? 10000
    urlRequest.timeoutInterval = Double(timeoutMs + 5000) / 1000.0

    let (data, response) = try synchronousData(for: urlRequest)
    guard
      let http = response as? HTTPURLResponse,
      (200..<300).contains(http.statusCode)
    else {
      let status = (response as? HTTPURLResponse)?.statusCode ?? -1
      throw MqttError.message("StartRecord HTTP \(status).")
    }
    guard
      let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      let code = json["Code"] as? Int,
      code == 0,
      let bodyJson = json["Body"] as? [String: Any]
    else {
      throw MqttError.message("StartRecord response is invalid.")
    }
    guard
      let userId = bodyJson["UserID"] as? String,
      let sessionId = bodyJson["SessionID"] as? String,
      let sessionAccessToken = bodyJson["AccessToken"] as? String,
      let mqttUrl = bodyJson["MqttURL"] as? String,
      let publishTopic = bodyJson["PublishTopic"] as? String,
      let subscribeTopic = bodyJson["SubscribeTopic"] as? String
    else {
      throw MqttError.message("StartRecord session fields are missing.")
    }
    let stunIp = (bodyJson["StunIP"] as? String) ?? (bodyJson["StunIp"] as? String)
    let stunPort = (bodyJson["StunPort"] as? NSNumber)?.intValue
    let turnUrl = (bodyJson["TurnURL"] as? String) ?? (bodyJson["TurnUrl"] as? String) ?? ""
    let turnToken = (bodyJson["TurnToken"] as? String) ?? ""
    var iceServers: [RTCIceServerConfig] = []
    if let stunIp, let stunPort, stunPort > 0 {
      iceServers.append(RTCIceServerConfig(urls: ["stun:\(stunIp):\(stunPort)"], credential: nil))
    }
    if !turnUrl.isEmpty {
      iceServers.append(
        RTCIceServerConfig(urls: [turnUrl], credential: turnToken.isEmpty ? nil : turnToken)
      )
    }
    return NativeRecordSessionInfo(
      userId: userId,
      sessionId: sessionId,
      accessToken: sessionAccessToken,
      mqttUrl: mqttUrl,
      publishTopic: publishTopic,
      subscribeTopic: subscribeTopic,
      mode: (bodyJson["Mode"] as? String)?.isEmpty == false
        ? bodyJson["Mode"] as? String
        : nil,
      publishSessionId: (bodyJson["PublishSessionID"] as? String)?.isEmpty == false
        ? bodyJson["PublishSessionID"] as? String
        : nil,
      iceServers: iceServers,
      media: bodyJson["Media"] as? [String: Any]
    )
  }

  private func configIceServers() -> [RTCIceServerConfig] {
    guard let raw = config["iceServers"] as? [[String: Any]] else { return [] }
    return raw.compactMap { entry in
      let urls: [String]
      if let list = entry["urls"] as? [String] {
        urls = list
      } else if let single = entry["urls"] as? String {
        urls = [single]
      } else {
        return nil
      }
      guard !urls.isEmpty else { return nil }
      let credential = (entry["credential"] as? String).flatMap {
        $0.isEmpty ? nil : $0
      }
      return RTCIceServerConfig(urls: urls, credential: credential)
    }
  }

  /// 设备 AccessToken：与直播共用 `fetchDeviceAccessTokenHttp`
  /// （`POST /coalballpet/auth/device-access-token`，Bearer 类型）。
  private func fetchDeviceAccessToken() throws -> String {
    try fetchDeviceAccessTokenHttp(baseUrl: baseUrl, request: request)
  }

  /// 请求平台回收 Session：`POST /coalballpet/device/media/webrtc/playback/stop`，
  /// 请求体仅 SessionID。
  private func stopSessionHttp(_ session: NativeRecordSessionInfo) throws {
    guard
      let url = coalballpetApiURL(
        baseUrl: baseUrl,
        path: "/device/media/webrtc/playback/stop"
      )
    else {
      return
    }
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    // 与建链一致，回收会话同样需要设备 AccessToken 鉴权（Bearer）；
    // 注意不是 StartRecord 响应里的信令会话 AccessToken。
    guard let accessToken = try? fetchDeviceAccessToken() else {
      playbackNativeLog("playback/stop skipped: device access token unavailable")
      return
    }
    urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
    urlRequest.httpBody = try JSONSerialization.data(
      withJSONObject: ["SessionID": session.sessionId]
    )
    urlRequest.timeoutInterval = 8
    do {
      let (_, response) = try synchronousData(for: urlRequest)
      let status = (response as? HTTPURLResponse)?.statusCode ?? -1
      playbackNativeLog("playback/stop HTTP \(status)")
    } catch {
      playbackNativeLog("playback/stop HTTP error=\(error.localizedDescription)")
    }
  }

  private func runStopProtocol() {
    let session = sessionInfo
    let client = mqttClient
    if let session, let client {
      do {
        try client.publish(
          topic: session.publishTopic,
          payload: buildPlaybackControlEnvelope(
            action: "stop",
            messageId: newWebRtcMessageId(prefix: "sig-playback-stop"),
            commandId: "cmd-\(Int(Date().timeIntervalSince1970 * 1000))",
            sessionId: session.sessionId
          )
        )
        playbackNativeLog("stop signal published")
      } catch {
        playbackNativeLog("stop signal publish FAILED error=\(error.localizedDescription)")
      }
    }
    if let session {
      try? stopSessionHttp(session)
    }
    client?.close()
    mqttClient = nil
  }

  private func startHeartbeat() {
    scheduleHeartbeat(after: 30)
  }

  private func scheduleHeartbeat(after seconds: Double) {
    guard !isStopped else { return }
    stopHeartbeat()
    let workItem = DispatchWorkItem { [weak self] in
      guard let self, !self.isStopped,
            let session = self.sessionInfo,
            let client = self.mqttClient
      else {
        return
      }
      let envelope = buildSignalEnvelope(
        type: "ping",
        messageId: newWebRtcMessageId(prefix: "sig-ping"),
        sessionId: session.sessionId,
        userId: session.userId
      )
      try? client.publish(topic: session.publishTopic, payload: envelope)
      self.scheduleHeartbeat(after: 30)
    }
    heartbeatWorkItem = workItem
    heartbeatQueue.asyncAfter(deadline: .now() + seconds, execute: workItem)
  }

  private func stopHeartbeat() {
    heartbeatWorkItem?.cancel()
    heartbeatWorkItem = nil
  }

  private func handleSignalMessage(_ session: NativeRecordSessionInfo, _ payload: String) {
    guard !isStopped else { return }
    if let playbackState = parsePlaybackStateMessage(payload) {
      guard playbackState.sessionId == session.sessionId else { return }
      mqttClient?.markSignalType("playbackState")
      playbackNativeLog(
        "playbackState state=\(playbackState.state) position=\(playbackState.positionUtcMs ?? 0)"
      )
      emit([
        "event": "playbackStateChanged",
        "playerId": playerId,
        "state": playbackState.state,
        "positionUtcMs": playbackState.positionUtcMs ?? 0,
        "reason": playbackState.reason ?? "",
      ])
      return
    }
    guard let message = parseSignalMessage(payload) else {
      playbackNativeLog("unparsed signal payload=\(payload.prefix(120))")
      return
    }
    guard message.sessionId == session.sessionId else { return }
    mqttClient?.markSignalType(message.type)
    playbackNativeLog("signal type=\(message.type)")
    switch message.type {
    case "joined":
      emitState("joining")
    case "peer_joined":
      emit(["event": "peerJoined", "playerId": playerId])
    case "answer":
      if let sdp = message.sdp {
        emitDiagnostic(
          "answer codecs=\(sdpCodecList(sdp)) dirs=\(sdpMediaDirections(sdp))"
        )
        if let error = player?.setRemoteAnswer(sdp: sdp) {
          // SDP 被拒绝时必须让失败可见：此时不会再有 ICE 事件，会话会一直
          // 停在 connecting（用户看到的「回看一直连不上」），只能靠这里上报。
          emit([
            "event": "error",
            "playerId": playerId,
            "code": "SDP_ANSWER_REJECTED",
            "message": error.localizedDescription,
            "stage": "setRemoteDescription",
          ])
          return
        }
        // 与直播同口径：setRemoteDescription 后 receivers 才就绪，立刻挂渲染器。
        player?.attachRemoteVideoRendererIfNeeded()
      }
    case "candidate":
      if let candidate = message.candidate {
        emitDiagnostic("remoteCandidate=\(mqttCandidateType(candidate["candidate"] as? String))")
        player?.addIceCandidate(candidate)
      }
    case "pong":
      // 心跳续期成功确认；无需处理，下一条心跳继续续期。
      mqttClient?.markSignalType("pong")
    default:
      break
    }
  }

  /// 原生调试诊断：只进日志，不参与状态机。
  private func emitDiagnostic(_ message: String) {
    emit([
      "event": "diagnostic",
      "playerId": playerId,
      "message": message,
    ])
  }

  /// ICE 状态变化（由播放器回调）：连上后取入站统计，判断「有没有收到 RTP」。
  func notifyDiagnostic(_ message: String) {
    emitDiagnostic(message)
  }

  func notifyIceState(_ state: String) {
    if state.caseInsensitiveCompare("CONNECTED") == .orderedSame
      || state.caseInsensitiveCompare("COMPLETED") == .orderedSame
    {
      scheduleStatsReport()
    }
  }

  private func scheduleStatsReport() {
    if statsReportScheduled { return }
    statsReportScheduled = true
    for delay in [6.0, 14.0] {
      DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
        guard let self, !self.isStopped else { return }
        self.player?.reportInboundStats()
      }
    }
  }

  private func emitState(_ state: String) {
    emit([
      "event": "stateChanged",
      "playerId": playerId,
      "state": state,
    ])
  }

  private func emitSessionReady(_ session: NativeRecordSessionInfo) {
    emit([
      "event": "sessionReady",
      "playerId": playerId,
      "session": [
        "userId": session.userId,
        "sessionId": session.sessionId,
        "accessToken": session.accessToken,
        "mqttUrl": session.mqttUrl,
        "publishTopic": session.publishTopic,
        "subscribeTopic": session.subscribeTopic,
        "mode": session.mode ?? "",
        "publishSessionId": session.publishSessionId ?? "",
        "iceServers": session.iceServers.map {
          ["urls": $0.urls, "credential": $0.credential ?? ""]
        },
        "media": session.media ?? [:],
      ],
    ])
  }

  private var isStopped: Bool {
    stoppedLock.lock()
    defer { stoppedLock.unlock() }
    return stopped
  }
}

// MARK: - 录像点播专用桥（与实时直播完全独立）

/// 录像点播（卡回看）原生桥：独立的 MethodChannel / EventChannel / 平台视图
/// （`webrtc_playback_player/*`）与独立的播放器存储，直播链路不受影响。
final class WebrtcPlaybackBridge: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let store = NativeRecordPlaybackStore()
  private var eventSink: FlutterEventSink?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = WebrtcPlaybackBridge()
    let methodChannel = FlutterMethodChannel(
      name: "webrtc_playback_player/method",
      binaryMessenger: registrar.messenger()
    )
    let eventChannel = FlutterEventChannel(
      name: "webrtc_playback_player/events",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(instance, channel: methodChannel)
    eventChannel.setStreamHandler(instance)
    registrar.register(
      WebRtcLiveViewFactory(store: instance.store.players),
      withId: "webrtc_playback_player/view"
    )
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "createPlayer":
      result(store.createPlayer { [weak self] event in
        if Thread.isMainThread {
          self?.eventSink?(event)
        } else {
          DispatchQueue.main.async {
            self?.eventSink?(event)
          }
        }
      })
    case "startRecordPlayback":
      guard
        let playerId = call.playerId,
        let player = store.player(playerId),
        let arguments = call.arguments as? [String: Any],
        let config = arguments["config"] as? [String: Any],
        let request = arguments["request"] as? [String: Any],
        let rawBaseUrl = config["baseUrl"] as? String,
        let baseUrl = URL(string: rawBaseUrl)?.absoluteString
      else {
        result(
          FlutterError(
            code: "INVALID_ARGUMENT",
            message: "playerId/config/request are required for record playback.",
            details: nil
          )
        )
        return
      }
      let session = NativeRecordPlaybackSession(
        player: player,
        config: config,
        request: request,
        baseUrl: baseUrl
      )
      player.onLocalIceCandidate = { [weak session] candidate in
        session?.publishLocalIceCandidate(candidate)
      }
      player.onIceConnectionStateChanged = { [weak session] state in
        session?.notifyIceState(state)
      }
      player.onDiagnostic = { [weak session] message in
        session?.notifyDiagnostic(message)
      }
      store.attach(session: session, playerId: playerId)
      session.start()
      result(nil)
    case "playbackControl":
      guard
        let playerId = call.playerId,
        let session = store.session(playerId),
        let arguments = call.arguments as? [String: Any]
      else {
        result(
          FlutterError(
            code: "PLAYER_NOT_FOUND",
            message: "Playback player was not found.",
            details: nil
          )
        )
        return
      }
      session.sendControl(
        action: arguments["action"] as? String ?? "",
        startUtcMs: (arguments["startUtcMs"] as? NSNumber)?.int64Value ?? 0,
        endUtcMs: (arguments["endUtcMs"] as? NSNumber)?.int64Value ?? 0,
        positionUtcMs: (arguments["positionUtcMs"] as? NSNumber)?.int64Value ?? 0
      )
      result(nil)
    case "stop":
      guard let playerId = call.playerId else {
        result(
          FlutterError(
            code: "INVALID_ARGUMENT",
            message: "playerId is required.",
            details: nil
          )
        )
        return
      }
      store.session(playerId)?.stop()
      store.player(playerId)?.stop()
      result(nil)
    case "dispose":
      if let playerId = call.playerId {
        playbackNativeLog(
          "dispose playerId=\(playerId) hasSession=\(store.session(playerId) != nil)"
        )
        store.remove(playerId)
      }
      result(nil)
    case "setMuted":
      guard let playerId = call.playerId, let player = store.player(playerId) else {
        result(
          FlutterError(
            code: "PLAYER_NOT_FOUND",
            message: "Playback player was not found.",
            details: nil
          )
        )
        return
      }
      player.muted = call.boolArgument("muted") ?? false
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }
}

/// 录像点播播放器存储（与直播 store 相互独立）。
final class NativeRecordPlaybackStore {
  let players = NativeWebRtcPlayerStore()
  private var sessions: [Int: NativeRecordPlaybackSession] = [:]

  func createPlayer(emit: @escaping ([String: Any?]) -> Void) -> Int {
    players.createPlayer(emit: emit)
  }

  func player(_ playerId: Int) -> NativeWebRtcPlayer? {
    players.player(playerId)
  }

  func attach(session: NativeRecordPlaybackSession, playerId: Int) {
    sessions[playerId]?.stop()
    sessions[playerId] = session
  }

  func session(_ playerId: Int) -> NativeRecordPlaybackSession? {
    sessions[playerId]
  }

  func remove(_ playerId: Int) {
    sessions.removeValue(forKey: playerId)?.stop()
    players.remove(playerId)
  }
}

private final class VideoRendererBridge: NSObject, RTCVideoRenderer {
  private weak var target: RTCVideoRenderer?
  private let onFirstFrame: () -> Void
  private let onSizeChanged: (_ width: Int, _ height: Int) -> Void
  private let onFrame: (RTCVideoFrame?) -> Void
  private var didRenderFirstFrame = false
  private var lastSize = CGSize.zero

  init(
    target: RTCVideoRenderer,
    onFirstFrame: @escaping () -> Void,
    onSizeChanged: @escaping (_ width: Int, _ height: Int) -> Void,
    onFrame: @escaping (RTCVideoFrame?) -> Void
  ) {
    self.target = target
    self.onFirstFrame = onFirstFrame
    self.onSizeChanged = onSizeChanged
    self.onFrame = onFrame
  }

  func detach() {
    target = nil
  }

  func setSize(_ size: CGSize) {
    target?.setSize(size)
    if size != lastSize {
      lastSize = size
      onSizeChanged(Int(size.width), Int(size.height))
    }
  }

  func renderFrame(_ frame: RTCVideoFrame?) {
    target?.renderFrame(frame)
    onFrame(frame)
    if !didRenderFirstFrame, frame != nil {
      didRenderFirstFrame = true
      onFirstFrame()
    }
  }
}

extension NativeWebRtcPlayer: RTCPeerConnectionDelegate {
  func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {
    emit([
      "event": "signalingStateChanged",
      "playerId": playerId,
      "value": stateChanged.rawValue,
    ])
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
    // 与 Android 事件口径一致：给大写枚举名（Dart 侧按 'FAILED'/'DISCONNECTED' 判定），
    // 同时驱动直播会话的「对讲能否下发」判断。
    let name = NativeWebRtcPlayer.iceStateName(newState)
    emit([
      "event": "iceConnectionChanged",
      "playerId": playerId,
      "value": name,
    ])
    onIceConnectionStateChanged?(name)
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {
    let name: String
    switch newState {
    case .new: name = "NEW"
    case .gathering: name = "GATHERING"
    case .complete: name = "COMPLETE"
    @unknown default: name = "UNKNOWN"
    }
    onDiagnostic?("iceGathering=\(name)")
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
    emitIceCandidate(candidate)
    onLocalIceCandidate?([
      "candidate": candidate.sdp,
      "sdpMid": candidate.sdpMid ?? "",
      "sdpMLineIndex": candidate.sdpMLineIndex,
    ])
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}

  func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}

  func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

  func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCPeerConnectionState) {
    emit([
      "event": "peerConnectionStateChanged",
      "playerId": playerId,
      "value": newState.rawValue,
    ])
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}

  func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}

  func peerConnection(
    _ peerConnection: RTCPeerConnection,
    didAdd rtpReceiver: RTCRtpReceiver,
    streams: [RTCMediaStream]
  ) {
    onDiagnostic?("didAddReceiver track=\(type(of: rtpReceiver.track))")
    if let audioTrack = rtpReceiver.track as? RTCAudioTrack {
      remoteAudioTrack = audioTrack
      applyPlaybackMute()
    }
    attachRemoteVideoRendererIfNeeded()
  }

  func peerConnection(
    _ peerConnection: RTCPeerConnection,
    didStartReceivingOn transceiver: RTCRtpTransceiver
  ) {
    onDiagnostic?("didStartReceiving media=\(transceiver.mediaType.rawValue)")
    attachRemoteVideoRendererIfNeeded()
  }
}

func awaitResult<T>(
  timeoutMs: Int = 10000,
  _ body: (@escaping (Result<T, Error>) -> Void) -> Void
) throws -> T {
  let semaphore = DispatchSemaphore(value: 0)
  var result: Result<T, Error>?
  body { value in
    result = value
    semaphore.signal()
  }
  // 必须带超时：WebRTC 的 SDP 回调在某些异常状态下不会回来，
  // 无超时会让会话线程永久挂起——表现就是「不出流且没有任何日志」。
  if semaphore.wait(timeout: .now() + .milliseconds(timeoutMs)) == .timedOut {
    throw NSError(
      domain: "webrtc_live_player",
      code: -2,
      userInfo: [NSLocalizedDescriptionKey: "WebRTC operation timed out after \(timeoutMs)ms."]
    )
  }
  switch result {
  case .success(let value):
    return value
  case .failure(let error):
    throw error
  case .none:
    throw NSError(
      domain: "webrtc_live_player",
      code: -1,
      userInfo: [NSLocalizedDescriptionKey: "No result received."]
    )
  }
}

func synchronousData(for request: URLRequest) throws -> (Data, URLResponse) {
  // 给 URLSession 自己留足时间：不要用 awaitResult 的默认 10s，
  // 否则 StartWebRTC/StartRecord 这类 15s 读超时的请求会被提前判失败。
  let requestTimeoutMs = request.timeoutInterval > 0
    ? Int(request.timeoutInterval * 1000) + 5000
    : 20000
  return try awaitResult(timeoutMs: requestTimeoutMs) { callback in
    URLSession.shared.dataTask(with: request) { data, response, error in
      if let error {
        callback(.failure(error))
        return
      }
      guard let data, let response else {
        callback(.failure(MqttError.message("HTTP response was empty.")))
        return
      }
      callback(.success((data, response)))
    }.resume()
  }
}

func awaitResultVoid(
  timeoutMs: Int = 10000,
  _ body: (@escaping (Result<Void, Error>) -> Void) -> Void
) throws {
  let semaphore = DispatchSemaphore(value: 0)
  var result: Result<Void, Error>?
  body { value in
    result = value
    semaphore.signal()
  }
  if semaphore.wait(timeout: .now() + .milliseconds(timeoutMs)) == .timedOut {
    throw NSError(
      domain: "webrtc_live_player",
      code: -2,
      userInfo: [NSLocalizedDescriptionKey: "WebRTC operation timed out after \(timeoutMs)ms."]
    )
  }
  switch result {
  case .success:
    return
  case .failure(let error):
    throw error
  case .none:
    throw NSError(
      domain: "webrtc_live_player",
      code: -1,
      userInfo: [NSLocalizedDescriptionKey: "No result received."]
    )
  }
}

private extension UIImage {
  /// 按 WebRTC 帧旋转角（0/90/180/270 度）旋转图片。
  func rotated(byDegrees degrees: Int) -> UIImage {
    let normalized = ((degrees % 360) + 360) % 360
    guard normalized != 0 else { return self }
    let radians = CGFloat(normalized) * .pi / 180
    let transformedSize = CGRect(origin: .zero, size: size)
      .applying(CGAffineTransform(rotationAngle: radians))
      .integral.size
    let renderer = UIGraphicsImageRenderer(size: transformedSize)
    return renderer.image { _ in
      let context = UIGraphicsGetCurrentContext()!
      context.translateBy(x: transformedSize.width / 2, y: transformedSize.height / 2)
      context.rotate(by: radians)
      draw(in: CGRect(
        x: -size.width / 2,
        y: -size.height / 2,
        width: size.width,
        height: size.height
      ))
    }
  }

  /// 限制最大宽度，保持宽高比缩放（用于控制快照体积）。
  func downscaled(toMaxWidth maxWidth: CGFloat) -> UIImage {
    guard size.width > maxWidth else { return self }
    let ratio = maxWidth / size.width
    let newSize = CGSize(width: maxWidth, height: size.height * ratio)
    let renderer = UIGraphicsImageRenderer(size: newSize)
    return renderer.image { _ in
      draw(in: CGRect(origin: .zero, size: newSize))
    }
  }
}

// MARK: - 远端 answer 方向纠正（直播与回看共用）

/// 一个 SDP m-section 的方向信息：m-line 行号、方向值、方向行行号。
private struct SdpMediaSectionDirection {
  var mediaLineIndex: Int
  var direction: String? = nil
  var directionLineIndex: Int? = nil
}

/// 按 m-line 顺序收集每个 section 的方向；未写方向属性时 `direction` 为 nil
/// （按 RFC 3264 缺省即 `sendrecv`）。
private func sdpMediaSectionDirections(_ lines: [String]) -> [SdpMediaSectionDirection] {
  var result: [SdpMediaSectionDirection] = []
  var current: SdpMediaSectionDirection?
  for (index, rawLine) in lines.enumerated() {
    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.hasPrefix("m=") {
      if let current { result.append(current) }
      current = SdpMediaSectionDirection(mediaLineIndex: index)
      continue
    }
    guard current != nil, current?.directionLineIndex == nil else { continue }
    switch line {
    case "a=sendrecv", "a=sendonly", "a=recvonly", "a=inactive":
      current?.direction = String(line.dropFirst(2))
      current?.directionLineIndex = index
    default:
      break
    }
  }
  if let current { result.append(current) }
  return result
}

/// 按 offer 的实际方向纠正远端 answer 里不合法的 m-line 方向。
///
/// 背景（2026-11-25 iOS 真机）：设备点播 answer 把音频 m-line 回成
/// `a=sendrecv`，而 App 点播 offer 是 `a=recvonly`（回看不做对讲、不上行音频）。
/// RFC 3264 规定 answer 不能把 offer 的 `recvonly` 反转为 `sendrecv`，iOS 侧
/// 较新的 libwebrtc 会直接拒绝该 answer（`Incompatible send direction`），
/// 表现为 setRemoteDescription 失败、ICE 不启动、回看一直停在连接中。
///
/// 这里只处理这一种不合法组合：offer 为 `recvonly` 而 answer 为 `sendrecv`
/// （或未写方向 = 缺省 sendrecv）时，把 answer 改成 `sendonly`——设备本来也
/// 只发不收。其它 m-line 与所有字段原样保留；offer 音频为 `sendrecv` 的直播
/// 不会被改动。
func normalizedAnswerSdp(answer: String, offer: String?) -> String {
  guard let offer, !offer.isEmpty else { return answer }
  let answerUsesCrlf = answer.contains("\r\n")
  let answerSeparator = answerUsesCrlf ? "\r\n" : "\n"
  var answerLines = answer.components(separatedBy: answerSeparator)
  let offerLines = offer.components(separatedBy: offer.contains("\r\n") ? "\r\n" : "\n")
  let offerSections = sdpMediaSectionDirections(offerLines)
  let answerSections = sdpMediaSectionDirections(answerLines)
  guard !offerSections.isEmpty, offerSections.count == answerSections.count else {
    return answer
  }
  var changed = false
  // 倒序遍历：补方向行会插入新行，倒序可保证尚未处理的 section 行号不漂移。
  for index in offerSections.indices.reversed() {
    guard offerSections[index].direction == "recvonly" else { continue }
    let answerDirection = answerSections[index].direction ?? "sendrecv"
    guard answerDirection == "sendrecv" else { continue }
    if let directionLineIndex = answerSections[index].directionLineIndex {
      answerLines[directionLineIndex] = "a=sendonly"
    } else {
      // answer 省略方向 = 缺省 sendrecv：直接在 m-line 之后补一条 sendonly。
      answerLines.insert("a=sendonly", at: answerSections[index].mediaLineIndex + 1)
    }
    changed = true
  }
  guard changed else { return answer }
  return answerLines.joined(separator: answerSeparator)
}
