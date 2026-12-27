import AVFoundation
import Flutter
import Network
import UIKit

/// 原生 WebRTC 播放器桥：注册通道、创建播放器、透传控制指令。
///
/// 播放逻辑（HTTP StartWebRTC、MQTT 信令、WebRTC 连接、渲染）由原生实现，
/// 这里只负责 Flutter <-> 原生之间的调用与事件转发。
final class WebrtcLiveBridge: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let store = NativeWebRtcPlayerStore()
  private var eventSink: FlutterEventSink?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = WebrtcLiveBridge()
    let methodChannel = FlutterMethodChannel(
      name: "webrtc_live_player/method",
      binaryMessenger: registrar.messenger()
    )
    let eventChannel = FlutterEventChannel(
      name: "webrtc_live_player/events",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(instance, channel: methodChannel)
    eventChannel.setStreamHandler(instance)
    registrar.register(
      WebRtcLiveViewFactory(store: instance.store),
      withId: "webrtc_live_player/view"
    )
    // 系统网络变化（Wi‑Fi ↔ 蜂窝、断网/恢复）推给 Dart：直播/回看据此重建
    // 播放器（旧 PeerConnection/MQTT 都绑在旧网卡上，重试救不回来）。
    // Android 侧同名通道为 NetworkChangeChannel.kt。
    let networkEventChannel = FlutterEventChannel(
      name: "com.haimingsun.meiqiu/network_change",
      binaryMessenger: registrar.messenger()
    )
    networkEventChannel.setStreamHandler(NetworkChangePublisher())
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "initialize":
      result(nil)
    case "createPlayer":
      result(store.createPlayer { [weak self] event in
        // 事件可能来自信令队列/渲染线程，统一回主线程再交给 Flutter。
        if Thread.isMainThread {
          self?.eventSink?(event)
        } else {
          DispatchQueue.main.async {
            self?.eventSink?(event)
          }
        }
      })
    case "startPlayback":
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
            message: "playerId/config/request are required for live playback.",
            details: nil
          )
        )
        return
      }
      let session = NativeLiveSession(
        player: player,
        config: config,
        request: request,
        baseUrl: baseUrl
      )
      player.onLocalIceCandidate = { [weak session] candidate in
        session?.publishLocalIceCandidate(candidate)
      }
      player.onFirstFrameRendered = { [weak session] in
        session?.notifyFirstFrameRendered()
      }
      player.onIceConnectionStateChanged = { [weak session] state in
        session?.notifyIceConnectionState(state)
      }
      player.onDiagnostic = { [weak session] message in
        session?.notifyDiagnostic(message)
      }
      store.attach(session: session, playerId: playerId)
      ensureMicrophoneBeforeStart(session: session, result: result)
    case "stop":
      if let playerId = call.playerId {
        store.liveSession(playerId)?.stop()
      }
      playerCall(call, result: result) { player in
        player.stop()
        result(nil)
      }
    case "captureSnapshot":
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
      guard let player = store.player(playerId) else {
        result(
          FlutterError(
            code: "PLAYER_NOT_FOUND",
            message: "Player \(playerId) was not created.",
            details: nil
          )
        )
        return
      }
      if let data = player.captureSnapshot() {
        result(FlutterStandardTypedData(bytes: data))
      } else {
        result(
          FlutterError(
            code: "NO_FRAME",
            message: "No renderable camera frame available.",
            details: nil
          )
        )
      }
    case "dispose":
      if let playerId = call.playerId {
        store.remove(playerId)
      }
      result(nil)
    case "setMuted":
      playerCall(call, result: result) { player in
        player.muted = call.boolArgument("muted") ?? false
        result(nil)
      }
    case "setSpeakerEnabled":
      playerCall(call, result: result) { player in
        player.speakerEnabled = call.boolArgument("enabled") ?? true
        result(nil)
      }
    case "setTalkEnabled":
      playerCall(call, result: result) { player in
        let enabled = call.boolArgument("enabled") ?? false
        setTalkEnabled(player: player, enabled: enabled, result: result)
      }
    case "switchStream":
      playerCall(call, result: result) { player in
        player.streamId = call.intArgument("streamId") ?? player.streamId
        result(nil)
      }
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

  private func playerCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult,
    block: (NativeWebRtcPlayer) -> Void
  ) {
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
    guard let player = store.player(playerId) else {
      result(
        FlutterError(
          code: "PLAYER_NOT_FOUND",
          message: "Player \(playerId) was not created.",
          details: nil
        )
      )
      return
    }
    block(player)
  }

  /// 起流前先确保麦克风权限：WebRTC 建链时会自动初始化录音通路（即使对讲尚未
  /// 开启），无权限时录音初始化失败，之后再开对讲就收不到声音。
  /// 与 Android `ensureMicrophoneBeforeStart` 同口径：**权限被拒绝不阻塞直播起流**。
  private func ensureMicrophoneBeforeStart(
    session: NativeLiveSession,
    result: @escaping FlutterResult
  ) {
    switch AVAudioSession.sharedInstance().recordPermission {
    case .undetermined:
      AVAudioSession.sharedInstance().requestRecordPermission { _ in
        DispatchQueue.main.async {
          session.start()
          result(nil)
        }
      }
    case .granted, .denied:
      session.start()
      result(nil)
    @unknown default:
      session.start()
      result(nil)
    }
  }

  /// 对讲开关：与设备走 `talk(Enabled=…)` 信令，设备确认后才真正收/发音频。
  ///
  /// 开启前先确保麦克风权限（Android 走 RECORD_AUDIO 运行时权限，iOS 走
  /// AVAudioSession.requestRecordPermission）；关闭不需要权限。
  private func setTalkEnabled(
    player: NativeWebRtcPlayer,
    enabled: Bool,
    result: @escaping FlutterResult
  ) {
    guard enabled else {
      sendTalk(player: player, enabled: false, result: result)
      return
    }
    let audioSession = AVAudioSession.sharedInstance()
    switch audioSession.recordPermission {
    case .granted:
      sendTalk(player: player, enabled: true, result: result)
    case .denied:
      result(
        FlutterError(
          code: "MIC_PERMISSION_DENIED",
          message: "Microphone permission is required for talkback.",
          details: nil
        )
      )
    case .undetermined:
      audioSession.requestRecordPermission { [weak self] granted in
        DispatchQueue.main.async {
          guard let self else { return }
          guard granted else {
            result(
              FlutterError(
                code: "MIC_PERMISSION_DENIED",
                message: "Microphone permission is required for talkback.",
                details: nil
              )
            )
            return
          }
          self.sendTalk(player: player, enabled: true, result: result)
        }
      }
    @unknown default:
      result(
        FlutterError(
          code: "MIC_PERMISSION_DENIED",
          message: "Microphone permission is required for talkback.",
          details: nil
        )
      )
    }
  }

  private func sendTalk(
    player: NativeWebRtcPlayer,
    enabled: Bool,
    result: @escaping FlutterResult
  ) {
    guard let session = store.liveSession(player.playerId) else {
      result(
        FlutterError(
          code: "TALK_UNAVAILABLE",
          message: "直播会话尚未建立。",
          details: nil
        )
      )
      return
    }
    session.setTalk(enabled: enabled) { error in
      DispatchQueue.main.async {
        if let error {
          result(
            FlutterError(
              code: error.code,
              message: error.message,
              details: nil
            )
          )
        } else {
          result(nil)
        }
      }
    }
  }
}

/// 播放器实例表（直播播放器 + 各自的起流会话）。
final class NativeWebRtcPlayerStore {
  private var nextPlayerId = 1
  private var players: [Int: NativeWebRtcPlayer] = [:]
  private var sessions: [Int: NativeLiveSession] = [:]

  func createPlayer(emit: @escaping ([String: Any?]) -> Void) -> Int {
    let playerId = nextPlayerId
    nextPlayerId += 1
    players[playerId] = NativeWebRtcPlayer(playerId: playerId, emit: emit)
    return playerId
  }

  func player(_ playerId: Int) -> NativeWebRtcPlayer? {
    players[playerId]
  }

  /// 同一播放器重复起流时先停掉旧会话，避免两条信令会话并存。
  func attach(session: NativeLiveSession, playerId: Int) {
    sessions[playerId]?.stop()
    sessions[playerId] = session
  }

  func liveSession(_ playerId: Int) -> NativeLiveSession? {
    sessions[playerId]
  }

  func remove(_ playerId: Int) {
    sessions.removeValue(forKey: playerId)?.stop()
    players.removeValue(forKey: playerId)?.dispose()
  }
}

extension FlutterMethodCall {
  var argumentMap: [String: Any] {
    arguments as? [String: Any] ?? [:]
  }

  var playerId: Int? {
    intArgument("playerId")
  }

  func intArgument(_ name: String) -> Int? {
    if let value = argumentMap[name] as? Int {
      return value
    }
    if let value = argumentMap[name] as? NSNumber {
      return value.intValue
    }
    return nil
  }

  func boolArgument(_ name: String) -> Bool? {
    if let value = argumentMap[name] as? Bool {
      return value
    }
    if let value = argumentMap[name] as? NSNumber {
      return value.boolValue
    }
    return nil
  }

  func stringArgument(_ name: String) -> String? {
    argumentMap[name] as? String
  }
}

// MARK: - 信令 MQTT 凭据（直播 / 回看共用）

/// App 未下发用户级信令 MQTT 账号：单独成类型，失败事件据此上报专用错误码。
struct SignalingMqttCredentialsMissingError: LocalizedError {
  let message: String

  var errorDescription: String? { message }
}

/// 失败事件的 code：账号缺失用专用码，其余沿用调用方的业务失败码。
func signalingFailureCode(_ error: Error, fallback: String) -> String {
  if error is SignalingMqttCredentialsMissingError {
    return "MQTT_CREDENTIALS_MISSING"
  }
  return fallback
}

/// 校验 App 下发的用户级信令凭据，缺一即失败。
///
/// 与 Android 同一口径：**不再有兜底账号**，拿不到凭据就直接中止本次建流，
/// 避免用一个不可用账号静默重试、最后只在信令超时里表现成「不起流」。
func requireSignalingMqttCredentials(
  _ config: [String: Any]
) throws -> (username: String, password: String) {
  let username = ((config["mqttUsername"] as? String) ?? "")
    .trimmingCharacters(in: .whitespacesAndNewlines)
  let password = (config["mqttPassword"] as? String) ?? ""
  if !username.isEmpty && !password.isEmpty {
    return (username, password)
  }
  var missing: [String] = []
  if username.isEmpty { missing.append("mqttUsername") }
  if password.isEmpty { missing.append("mqttPassword") }
  let fields = missing.joined(separator: ",")
  NSLog(
    "[WebRtcLiveNative] signaling MQTT credentials missing fields=%@: "
      + "app did not provide realtime mqtt_config credentials, session aborted",
    fields
  )
  throw SignalingMqttCredentialsMissingError(
    message: "Signaling MQTT credentials are missing (\(fields)): "
      + "app did not provide realtime mqtt_config credentials."
  )
}

// MARK: - 设备 AccessToken（直播 / 回看共用）

private let coalballpetApiPathPrefix = "/coalballpet"

/// 给设备网关 HTTP 接口补上 `/coalballpet` 前缀。
///
/// `baseUrl` 只含网关域名（与 Dart `gatewayBaseUrl` 同源），不要在这里写死 host；
/// 已带前缀时保持幂等，避免拼出 `/coalballpet/coalballpet/...`。
func coalballpetApiURL(baseUrl: String, path: String) -> URL? {
  let normalizedBase =
    baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl
  let normalizedPath = path.hasPrefix("/") ? path : "/" + path
  let prefixedPath: String
  if normalizedPath == coalballpetApiPathPrefix {
    prefixedPath = normalizedPath
  } else if normalizedPath.hasPrefix(coalballpetApiPathPrefix + "/") {
    prefixedPath = normalizedPath
  } else {
    prefixedPath = coalballpetApiPathPrefix + normalizedPath
  }
  return URL(string: normalizedBase + prefixedPath)
}

/// `POST /coalballpet/auth/device-access-token`：按 UserID/CompanyID/ProductID/License
/// 换取设备侧 Bearer token（不是 StartWebRTC/StartRecord 响应里的信令 token）。
func fetchDeviceAccessTokenHttp(
  baseUrl: String,
  request: [String: Any]
) throws -> String {
  guard
    let url = coalballpetApiURL(
      baseUrl: baseUrl,
      path: "/auth/device-access-token"
    )
  else {
    throw LiveSessionError.message("Device access token URL is invalid.")
  }
  var urlRequest = URLRequest(url: url)
  urlRequest.httpMethod = "POST"
  urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
  urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
  urlRequest.httpBody = try JSONSerialization.data(
    withJSONObject: [
      "UserID": request["userId"] as? String ?? "",
      "CompanyID": request["companyId"] as? String ?? "",
      "ProductID": request["productId"] as? String ?? "",
      "License": request["license"] as? String ?? "",
      "Scope": "device/all",
    ]
  )
  urlRequest.timeoutInterval = 10
  let (data, response) = try synchronousData(for: urlRequest)
  guard
    let http = response as? HTTPURLResponse,
    (200..<300).contains(http.statusCode),
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
    let token = json["AccessToken"] as? String,
    !token.isEmpty,
    (json["TokenType"] as? String) == "Bearer"
  else {
    throw LiveSessionError.message("Device access token failed.")
  }
  return token
}

enum LiveSessionError: LocalizedError {
  case message(String)

  var errorDescription: String? {
    switch self {
    case .message(let message):
      return message
    }
  }
}

func intValue(_ value: Any?) -> Int? {
  switch value {
  case let number as NSNumber:
    return number.intValue
  case let string as String:
    return Int(string)
  default:
    return nil
  }
}

func nonEmptyString(_ value: Any?) -> String? {
  guard let text = value as? String else { return nil }
  let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
  return trimmed.isEmpty ? nil : trimmed
}

/// 对讲信令失败：`code` 与 Android 的 `TALK_*` 口径一致，Dart 侧按 code 提示文案。
struct LiveTalkError: Error {
  let code: String
  let message: String
}

/// 一次未完成的 talk 开关请求；同一时间只允许一个在途请求。
private struct PendingLiveTalk {
  let enabled: Bool
  let messageId: String
  let complete: (LiveTalkError?) -> Void
}

// MARK: - 实时直播会话（StartWebRTC）

/// 建链成功后保存的直播会话参数（与 StartWebRTC 响应 Body 对应）。
struct NativeLiveSessionInfo {
  let userId: String
  let sessionId: String
  let accessToken: String
  let mqttUrl: String
  let publishTopic: String
  let subscribeTopic: String
  let stunUrl: String?
  let turnUrl: String
  let turnToken: String
  let turnRealm: String?
  let mode: String?
  let publishSessionId: String?
  let iceServers: [RTCIceServerConfig]
  let media: [String: Any]?
}

/// 实时直播会话：HTTP StartWebRTC → MQTT over WebSocket → join/offer/answer/ICE
/// → 心跳续期；退出时先发 stop/disconnect 信令，再调 `webrtc/stop` 回收会话。
///
/// 移植自 Android `WebrtcLiveBridge.kt` 的 `NativePlaybackSession`（直播分支）：
/// 参数体、信令信封、超时与回收策略保持一致，便于两端排查同一份后台日志。
final class NativeLiveSession {
  /// 首帧看门狗：收到 answer 后仍无任何画面则上报 `MEDIA_STALL`，
  /// Dart 侧按「静默断流」自动重开一路（与 Android 看门狗同语义）。
  private static let firstFrameTimeoutMs = 20000

  private weak var player: NativeWebRtcPlayer?
  private let playerId: Int
  private let emitEvent: ([String: Any?]) -> Void
  private let config: [String: Any]
  private let request: [String: Any]
  private let baseUrl: String

  private let sessionQueue = DispatchQueue(label: "webrtc-live-session")
  private let timerQueue = DispatchQueue(label: "webrtc-live-timer")
  /// 对讲状态机专用串行队列（不被起流/信令等待阻塞）。
  private let talkQueue = DispatchQueue(label: "webrtc-live-talk")
  private var heartbeatWorkItem: DispatchWorkItem?
  private var answerTimeoutWorkItem: DispatchWorkItem?
  private var firstFrameTimeoutWorkItem: DispatchWorkItem?

  private let stoppedLock = NSLock()
  private var stopped = false
  private var answerReceived = false
  private var firstFrameRendered = false
  private var mqttClient: NativeMqttClient?
  private var sessionInfo: NativeLiveSessionInfo?
  /// 远端 candidate 可能先于 answer 到达，先缓存、setRemoteAnswer 后补加。
  private var pendingRemoteCandidates: [[String: Any]] = []
  private var stage = "idle"

  /// 对讲状态机：在途请求、ICE 未就绪时的暂存请求、超时任务、最近 ICE 状态。
  private var pendingTalk: PendingLiveTalk?
  private var talkTimeoutWorkItem: DispatchWorkItem?
  private var pendingTalkWhenReady: (
    enabled: Bool, complete: (LiveTalkError?) -> Void
  )?
  private var talkReadyTimeoutWorkItem: DispatchWorkItem?
  private var iceState: String?
  private var statsReportScheduled = false

  init(
    player: NativeWebRtcPlayer,
    config: [String: Any],
    request: [String: Any],
    baseUrl: String
  ) {
    self.player = player
    self.playerId = player.playerId
    self.emitEvent = player.emit
    self.config = config
    self.request = request
    self.baseUrl = baseUrl
  }

  func start() {
    sessionQueue.async { [weak self] in
      guard let self else { return }
      do {
        try self.run()
      } catch {
        NSLog(
          "[WebRtcLiveNative] playerId=%d session failed stage=%@ error=%@",
          self.playerId,
          self.stage,
          error.localizedDescription
        )
        if !self.isStopped {
          self.emit([
            "event": "error",
            "playerId": self.playerId,
            "code": signalingFailureCode(error, fallback: "LIVE_PLAYBACK_FAILED"),
            "message": error.localizedDescription,
            "stage": self.stage,
          ])
        }
      }
    }
  }

  /// 退出会话：先告诉设备立即释放会话（ControlWebRTCPlayback stop + disconnect），
  /// 再关本地 MQTT，最后调 `webrtc/stop` 让平台回收 Session。
  /// 只调服务端 stop 时设备收不到通知，要等「替换最老会话」或 ICE 超时，
  /// 回看/直播反复切换就会把设备会话槽占满。
  func stop() {
    stoppedLock.lock()
    if stopped {
      stoppedLock.unlock()
      return
    }
    stopped = true
    stoppedLock.unlock()
    stopHeartbeat()
    cancelAnswerTimeout()
    cancelFirstFrameWatchdog()
    failPendingTalk("直播会话已结束，对讲未生效。")

    let session = sessionInfo
    let client = mqttClient
    mqttClient = nil
    let base = baseUrl
    let req = request
    let connectTimeoutMs = intValue(config["connectTimeoutMs"]) ?? 10000
    // MQTT publish 是阻塞网络 I/O（最多等 10s），不能在调用方线程
    // （通常是主线程）上发，否则退出页面会卡 UI。
    DispatchQueue.global(qos: .utility).async { [playerId] in
      if let session, let client {
        let stopMessageId = "stop-\(playerId)-\(Int(Date().timeIntervalSince1970 * 1000))"
        try? client.publish(
          topic: session.publishTopic,
          payload: buildPlaybackControlEnvelope(
            action: "stop",
            messageId: stopMessageId,
            commandId: stopMessageId,
            sessionId: session.sessionId
          )
        )
        try? client.publish(
          topic: session.publishTopic,
          payload: buildSignalEnvelope(
            type: "disconnect",
            messageId: "disconnect-\(Int(Date().timeIntervalSince1970 * 1000))",
            sessionId: session.sessionId,
            userId: session.userId
          )
        )
      }
      client?.close()
      if let session {
        postWebRtcLiveStop(
          baseUrl: base,
          request: req,
          sessionId: session.sessionId,
          connectTimeoutMs: connectTimeoutMs
        )
      }
    }
  }

  /// 上行本地 ICE candidate。
  ///
  /// 该方法由 WebRTC 信令线程回调，而 MQTT publish 是阻塞网络 I/O：
  /// 直接在信令线程上发会与「delegate 队列里等 SDP 回调」互相卡住，
  /// 因此统一转投会话队列再发。
  func publishLocalIceCandidate(_ candidate: [String: Any]) {
    guard !isStopped else { return }
    sessionQueue.async { [weak self] in
      guard
        let self,
        !self.isStopped,
        let session = self.sessionInfo,
        let client = self.mqttClient
      else {
        return
      }
      let envelope = buildSignalEnvelope(
        type: "candidate",
        messageId: newWebRtcMessageId(prefix: "sig-candidate"),
        sessionId: session.sessionId,
        userId: session.userId,
        candidate: candidate
      )
      do {
        try client.publish(topic: session.publishTopic, payload: envelope)
        self.emitDiagnostic(
          "localCandidate=\(mqttCandidateType(candidate["candidate"] as? String)) published"
        )
      } catch {
        self.emitDiagnostic("localCandidate publish failed: \(error.localizedDescription)")
      }
    }
  }

  /// 首帧已渲染：取消看门狗（由播放器渲染回调驱动）。
  func notifyFirstFrameRendered() {
    stoppedLock.lock()
    firstFrameRendered = true
    stoppedLock.unlock()
    cancelFirstFrameWatchdog()
  }

  // MARK: - 对讲

  /// 对讲开关：向设备下发 `talk(Enabled=…)`，以设备回复为准回调。
  ///
  /// 与 Android 一致：信令早于 ICE 建连会被设备拒绝，所以未建连时先暂存
  /// （限时 10s）；`code` 沿用 `TALK_*` 口径供 Dart 侧给本地化文案。
  ///
  /// 对讲状态机全部跑在 [talkQueue] 上：MQTT 回包、超时、开关请求都串行处理，
  /// 避免同一时刻出现两个在途请求、或重复回调 FlutterResult。
  func setTalk(enabled: Bool, complete: @escaping (LiveTalkError?) -> Void) {
    talkQueue.async { [weak self] in
      guard let self else {
        complete(LiveTalkError(code: "TALK_UNAVAILABLE", message: "直播会话尚未建立。"))
        return
      }
      guard !self.isStopped else {
        complete(LiveTalkError(code: "TALK_UNAVAILABLE", message: "直播会话已结束。"))
        return
      }
      if self.isIceReadyForTalk {
        self.sendTalkSignal(enabled: enabled, complete: complete)
        return
      }
      if self.pendingTalkWhenReady != nil || self.pendingTalk != nil {
        complete(
          LiveTalkError(
            code: "TALK_PENDING",
            message: "上一次对讲切换尚未完成，请稍候再试。"
          )
        )
        return
      }
      self.pendingTalkWhenReady = (enabled, complete)
      self.scheduleTalkReadyTimeout()
    }
  }

  /// 播放器侧诊断（ICE gathering 等）转发到 Dart 日志。
  func notifyDiagnostic(_ message: String) {
    emitDiagnostic(message)
  }

  /// 原生调试诊断（只进日志，不参与状态机）。
  private func emitDiagnostic(_ message: String) {
    emit([
      "event": "diagnostic",
      "playerId": playerId,
      "message": message,
    ])
  }

  /// ICE 状态变化：建连后补发暂存的对讲请求。
  func notifyIceConnectionState(_ state: String) {
    stoppedLock.lock()
    iceState = state
    stoppedLock.unlock()
    emitDiagnostic("ice=\(state)")
    if state.caseInsensitiveCompare("CONNECTED") == .orderedSame
      || state.caseInsensitiveCompare("COMPLETED") == .orderedSame
    {
      scheduleStatsReport()
    }
    talkQueue.async { [weak self] in
      guard let self, !self.isStopped, self.isIceReadyForTalk else { return }
      guard let pending = self.pendingTalkWhenReady else { return }
      self.pendingTalkWhenReady = nil
      self.cancelTalkReadyTimeout()
      self.sendTalkSignal(enabled: pending.enabled, complete: pending.complete)
    }
  }

  private var isIceReadyForTalk: Bool {
    stoppedLock.lock()
    let state = iceState
    stoppedLock.unlock()
    guard let state else { return false }
    // connected / completed 都视为可发送 talk 信令的稳态。
    return state.caseInsensitiveCompare("CONNECTED") == .orderedSame
      || state.caseInsensitiveCompare("COMPLETED") == .orderedSame
  }

  /// 结束会话时失败掉在途/暂存的对讲请求（由 `stop()` 调用）。
  private func failPendingTalk(_ message: String) {
    talkQueue.async { [weak self] in
      guard let self else { return }
      self.cancelTalkTimeout()
      self.cancelTalkReadyTimeout()
      if let pending = self.pendingTalk {
        self.pendingTalk = nil
        pending.complete(LiveTalkError(code: "TALK_UNAVAILABLE", message: message))
      }
      if let pending = self.pendingTalkWhenReady {
        self.pendingTalkWhenReady = nil
        pending.complete(
          LiveTalkError(code: "TALK_UNAVAILABLE", message: "直播会话尚未建立。")
        )
      }
    }
  }

  private func sendTalkSignal(
    enabled: Bool,
    complete: @escaping (LiveTalkError?) -> Void
  ) {
    guard !isStopped else {
      complete(LiveTalkError(code: "TALK_UNAVAILABLE", message: "直播会话已结束。"))
      return
    }
    if pendingTalk != nil {
      complete(
        LiveTalkError(
          code: "TALK_PENDING",
          message: "上一次对讲切换尚未完成，请稍候再试。"
        )
      )
      return
    }
    guard let session = sessionInfo, let client = mqttClient else {
      complete(LiveTalkError(code: "TALK_UNAVAILABLE", message: "直播会话尚未建立。"))
      return
    }
    let messageId = newWebRtcMessageId(prefix: "sig-talk")
    pendingTalk = PendingLiveTalk(enabled: enabled, messageId: messageId, complete: complete)
    do {
      try client.publish(
        topic: session.publishTopic,
        payload: buildSignalEnvelope(
          type: "talk",
          messageId: messageId,
          sessionId: session.sessionId,
          userId: session.userId,
          enabled: enabled
        )
      )
    } catch {
      pendingTalk = nil
      complete(LiveTalkError(code: "TALK_FAILED", message: error.localizedDescription))
      return
    }
    scheduleTalkTimeout(messageId)
  }

  /// 校验设备 talk 回复：MessageID 必须回显、Code 必须为 0、Enabled 必须与请求
  /// 一致；开启时还要求设备声明受支持的对讲编码。规则与 Android `evaluateTalkReply` 相同。
  /// 只会从 [talkQueue] 调用。
  private func handleTalkReply(_ message: NativeSignalMessage) {
    guard let pending = pendingTalk, message.messageId == pending.messageId else {
      return
    }
    pendingTalk = nil
    cancelTalkTimeout()
    let code = message.code ?? -1
    if code != 0 {
      pending.complete(
        LiveTalkError(
          code: "TALK_NOT_SUPPORTED",
          message: message.errMsg ?? "设备不支持语音对讲。"
        )
      )
      return
    }
    if message.enabled != pending.enabled {
      pending.complete(
        LiveTalkError(
          code: "TALK_STATE_MISMATCH",
          message: "设备对讲状态与请求不一致，已回滚。"
        )
      )
      return
    }
    if pending.enabled {
      guard let decoder = message.audioDecoder else {
        pending.complete(
          LiveTalkError(
            code: "TALK_NOT_SUPPORTED",
            message: "设备未声明对讲音频编码，不支持对讲。"
          )
        )
        return
      }
      let codec = decoder.codec.uppercased()
      guard codec == "G711A" || codec == "G711U" || codec == "OPUS" else {
        let reason = codec == "AAC"
          ? "AAC 对讲编码当前版本暂不支持，无法开启对讲。"
          : "设备对讲编码 \(codec) 当前版本暂不支持，无法开启对讲。"
        pending.complete(
          LiveTalkError(code: "TALK_CODEC_UNSUPPORTED", message: reason)
        )
        return
      }
      var aligned = false
      if Thread.isMainThread {
        aligned = player?.alignTalkSendCodec(codec) ?? false
      } else {
        DispatchQueue.main.sync {
          aligned = player?.alignTalkSendCodec(codec) ?? false
        }
      }
      guard aligned else {
        // 设备声明的编码不在本次协商里：补发 talk(false) 保持设备开关一致。
        closeTalkSilently()
        pending.complete(
          LiveTalkError(
            code: "TALK_CODEC_UNSUPPORTED",
            message: "设备对讲编码与本次直播协商不一致，无法开启对讲。"
          )
        )
        return
      }
    }
    DispatchQueue.main.async { [weak self] in
      guard let self else {
        pending.complete(nil)
        return
      }
      self.player?.talkEnabled = pending.enabled
      self.emit([
        "event": "talkStateChanged",
        "playerId": self.playerId,
        "value": pending.enabled ? "enabled" : "disabled",
      ])
      pending.complete(nil)
    }
  }

  /// 编码对齐失败等场景下向设备补发 `talk(Enabled=false)`，保持设备侧开关与 App 一致。
  /// 不等待回复：设备收到即关闭上行接收，直播不受影响。
  ///
  /// 注意：调用点来自 MQTT 收包回调（URLSession delegate 队列），而 publish 会阻塞
  /// 等发送完成（同一条 delegate 队列投递），因此必须转投会话队列再发。
  private func closeTalkSilently() {
    sessionQueue.async { [weak self] in
      guard
        let self,
        !self.isStopped,
        let session = self.sessionInfo,
        let client = self.mqttClient
      else {
        return
      }
      try? client.publish(
        topic: session.publishTopic,
        payload: buildSignalEnvelope(
          type: "talk",
          messageId: newWebRtcMessageId(prefix: "sig-talk"),
          sessionId: session.sessionId,
          userId: session.userId,
          enabled: false
        )
      )
    }
  }

  private func scheduleTalkTimeout(_ messageId: String) {
    cancelTalkTimeout()
    let timeoutMs = intValue(config["signalingTimeoutMs"]) ?? 10000
    let workItem = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.talkQueue.async {
        guard
          let pending = self.pendingTalk,
          pending.messageId == messageId
        else {
          return
        }
        self.pendingTalk = nil
        self.talkTimeoutWorkItem = nil
        pending.complete(
          LiveTalkError(
            code: "TALK_TIMEOUT",
            message: "设备对讲响应超时，请确认直播正常后重试。"
          )
        )
      }
    }
    talkTimeoutWorkItem = workItem
    timerQueue.asyncAfter(
      deadline: .now() + .milliseconds(max(timeoutMs, 1000)),
      execute: workItem
    )
  }

  private func cancelTalkTimeout() {
    talkTimeoutWorkItem?.cancel()
    talkTimeoutWorkItem = nil
  }

  /// ICE 未建连时对讲暂存超时：按未就绪失败返回，避免用户无响应等待。
  private func scheduleTalkReadyTimeout() {
    cancelTalkReadyTimeout()
    let workItem = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.talkQueue.async {
        guard let pending = self.pendingTalkWhenReady else { return }
        self.pendingTalkWhenReady = nil
        self.talkReadyTimeoutWorkItem = nil
        pending.complete(
          LiveTalkError(
            code: "TALK_ICE_NOT_READY",
            message: "WebRTC 连接尚未建立，暂时无法对讲。"
          )
        )
      }
    }
    talkReadyTimeoutWorkItem = workItem
    timerQueue.asyncAfter(deadline: .now() + .seconds(10), execute: workItem)
  }

  private func cancelTalkReadyTimeout() {
    talkReadyTimeoutWorkItem?.cancel()
    talkReadyTimeoutWorkItem = nil
  }

  private func run() throws {
    // 没有 App 下发的用户级信令账号就不建流（与 Android 一致，无兜底账号）。
    stage = "mqttCredentials"
    let mqttCredentials = try requireSignalingMqttCredentials(config)
    emitState("creatingSession")
    stage = "startWebRtcSession"
    let session = try startWebRtcSession()
    sessionInfo = session
    emitSessionReady(session)
    emitDiagnostic("media=\(mediaSummary(session.media))")

    emitState("connectingMqtt")
    stage = "mqttConnect"
    let signalingTimeoutMs = intValue(config["signalingTimeoutMs"]) ?? 10000
    let client = try connectMqtt(
      session: session,
      credentials: mqttCredentials
    )
    stage = "mqttSubscribe"
    try client.subscribe(topic: session.subscribeTopic)

    emitState("joining")
    stage = "mqttJoin"
    // 先挂 latch 再 publish：joined / peer_joined 都可能抢在 publish 返回前到达。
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
    try client.awaitExpectedMessage("joined", timeoutMs: signalingTimeoutMs)
    startHeartbeat()

    emitState("waitingPeer")
    stage = "waitPeerJoined"
    try client.awaitExpectedMessage("peer_joined", timeoutMs: signalingTimeoutMs)
    guard !isStopped else { return }

    stage = "attachRenderer"
    guard let player else {
      throw LiveSessionError.message("Player is unavailable.")
    }
    let startOptions: [String: Any] = [
      "audio": request["audio"] as? Bool ?? true,
      "streamId": intValue(request["streamId"]) ?? 0,
      "enableLog": config["enableLog"] as? Bool ?? false,
      // 直播支持对讲：音频 m-line 建 sendrecv（回看不传，保持 recvOnly）。
      "talk": true,
    ]
    // UIKit 渲染视图必须在主线程创建（会话运行在后台队列）。
    DispatchQueue.main.sync {
      player.start(
        iceServers: session.iceServers,
        options: startOptions,
        media: session.media
      )
    }

    emitState("creatingOffer")
    stage = "createOffer"
    let offer = try player.createOffer()
    guard !offer.isEmpty else {
      throw LiveSessionError.message("Create offer failed.")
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
      "offer codecs=\(sdpCodecList(offer)) videoDir=\(sdpVideoDirection(offer))"
    )
    emitState("connectingWebRtc")
    stage = "awaitAnswer"
    scheduleAnswerTimeout(signalingTimeoutMs)
  }

  /// 建 MQTT 连接（失败重试一次）：切网/网络收敛窗口内的 TLS、TCP 抖动很常见，
  /// 一次失败就整路报错会让用户看到「画面播放失败」，而 Android 是靠 Dart 侧重试
  /// 兜的；这里先做一次快速重连，仍失败再把原文交给上层。
  private func connectMqtt(
    session: NativeLiveSessionInfo,
    credentials: (username: String, password: String)
  ) throws -> NativeMqttClient {
    let clientId = nonEmptyString(config["mqttClientId"])
    let connectTimeoutMs = intValue(config["connectTimeoutMs"]) ?? 10000
    var lastError: Error?
    for attempt in 1...2 {
      if isStopped {
        throw MqttError.message("MQTT connect aborted: live session is stopped.")
      }
      let client = NativeMqttClient(
        mqttUrl: session.mqttUrl,
        clientId: clientId,
        username: credentials.username,
        password: credentials.password,
        connectTimeoutMs: connectTimeoutMs,
        onMessage: { [weak self] _, payload in
          guard let self else { return }
          self.handleSignalMessage(session, payload: payload)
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
      do {
        try client.connect()
        mqttClient = client
        return client
      } catch {
        lastError = error
        client.close()
        mqttClient = nil
        NSLog(
          "[WebRtcLiveNative] playerId=%d mqtt connect attempt=%d/%d failed: %@",
          playerId,
          attempt,
          2,
          error.localizedDescription
        )
        if attempt < 2 {
          Thread.sleep(forTimeInterval: 0.6)
        }
      }
    }
    throw lastError ?? MqttError.message("MQTT connect failed.")
  }

  private func startWebRtcSession() throws -> NativeLiveSessionInfo {
    let accessToken = try fetchDeviceAccessTokenHttp(baseUrl: baseUrl, request: request)
    guard
      let url = coalballpetApiURL(
        baseUrl: baseUrl,
        path: "/device/media/webrtc/start"
      )
    else {
      throw LiveSessionError.message("StartWebRTC URL is invalid.")
    }
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
    var body: [String: Any] = [
      "CompanyId": request["companyId"] as? String ?? "",
      "ProductId": request["productId"] as? String ?? "",
      "License": request["license"] as? String ?? "",
      "UserID": request["userId"] as? String ?? "",
      "CamID": intValue(request["camId"]) ?? 0,
      "StreamID": intValue(request["streamId"]) ?? 0,
      "Audio": request["audio"] as? Bool ?? true,
      "TimeoutMs": intValue(request["timeoutMs"]) ?? 10000,
    ]
    // 老版本不传 Mode：仅分享/多观众场景走平台汇聚 relay。
    if let mode = nonEmptyString(request["mode"]) {
      body["Mode"] = mode
    }
    urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
    let timeoutMs = intValue(request["timeoutMs"]) ?? 10000
    let signalingTimeoutMs = intValue(config["signalingTimeoutMs"]) ?? 10000
    let readTimeoutMs = max(timeoutMs, signalingTimeoutMs) + 5000
    urlRequest.timeoutInterval = Double(readTimeoutMs) / 1000.0

    let (data, response) = try synchronousData(for: urlRequest)
    guard let http = response as? HTTPURLResponse else {
      throw LiveSessionError.message("StartWebRTC response is invalid.")
    }
    guard (200..<300).contains(http.statusCode) else {
      let bodyText = String(data: data, encoding: .utf8) ?? ""
      throw LiveSessionError.message(
        "StartWebRTC HTTP \(http.statusCode): \(String(bodyText.prefix(300)))"
      )
    }
    guard
      let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    else {
      throw LiveSessionError.message("StartWebRTC response is invalid.")
    }
    let code = intValue(json["Code"]) ?? -1
    if code != 0 {
      let errMsg = nonEmptyString(json["ErrMsg"])
      throw LiveSessionError.message(errMsg ?? "StartWebRTC returned Code \(code).")
    }
    guard let bodyJson = json["Body"] as? [String: Any] else {
      throw LiveSessionError.message("StartWebRTC response Body must be a JSON object.")
    }
    func requireString(_ key: String) throws -> String {
      guard let value = nonEmptyString(bodyJson[key]) else {
        throw LiveSessionError.message("StartWebRTC response Body.\(key) is required.")
      }
      return value
    }
    let userId = try requireString("UserID")
    let sessionId = try requireString("SessionID")
    let sessionAccessToken = try requireString("AccessToken")
    let mqttUrl = try requireString("MqttURL")
    let publishTopic = try requireString("PublishTopic")
    let subscribeTopic = try requireString("SubscribeTopic")
    let turnUrl = try requireString("TurnURL")
    let turnToken = try requireString("TurnToken")
    let stunIp =
      nonEmptyString(bodyJson["StunIP"]) ?? nonEmptyString(bodyJson["StunIp"])
    let stunPort = intValue(bodyJson["StunPort"])
    let turnRealm =
      nonEmptyString(bodyJson["TurnRealm"]) ?? nonEmptyString(bodyJson["Turnrealm"])

    let media: [String: Any]?
    if let rawMedia = bodyJson["Media"], !(rawMedia is NSNull) {
      guard let parsed = rawMedia as? [String: Any] else {
        throw LiveSessionError.message("StartWebRTC response Body.Media must be a JSON object.")
      }
      media = parsed
    } else {
      media = nil
    }

    var iceServers: [RTCIceServerConfig] = []
    if let stunIp, let stunPort, stunPort > 0 {
      iceServers.append(
        RTCIceServerConfig(urls: ["stun:\(stunIp):\(stunPort)"], credential: nil)
      )
    }
    iceServers.append(RTCIceServerConfig(urls: [turnUrl], credential: turnToken))

    return NativeLiveSessionInfo(
      userId: userId,
      sessionId: sessionId,
      accessToken: sessionAccessToken,
      mqttUrl: mqttUrl,
      publishTopic: publishTopic,
      subscribeTopic: subscribeTopic,
      stunUrl: (stunIp != nil && (stunPort ?? 0) > 0)
        ? "stun:\(stunIp ?? ""):\(stunPort ?? 0)"
        : nil,
      turnUrl: turnUrl,
      turnToken: turnToken,
      turnRealm: turnRealm,
      mode: nonEmptyString(bodyJson["Mode"]),
      publishSessionId: nonEmptyString(bodyJson["PublishSessionID"]),
      iceServers: iceServers,
      media: media
    )
  }

  private func handleSignalMessage(_ session: NativeLiveSessionInfo, payload: String) {
    guard !isStopped else { return }
    guard let message = parseSignalMessage(payload) else { return }
    guard message.sessionId == session.sessionId else { return }
    mqttClient?.markSignalType(message.type)
    switch message.type {
    case "joined":
      emitState("joining")
    case "peer_joined":
      emit(["event": "peerJoined", "playerId": playerId])
    case "answer":
      guard let sdp = message.sdp else { return }
      guard !isAnswered else { return }
      stoppedLock.lock()
      answerReceived = true
      stoppedLock.unlock()
      cancelAnswerTimeout()
      emitDiagnostic(
        "answer codecs=\(sdpCodecList(sdp)) videoDir=\(sdpVideoDirection(sdp))"
      )
      player?.setRemoteAnswer(sdp: sdp)
      // setRemoteDescription 之后 receivers 才就绪：立刻把远端视频轨挂到渲染器，
      // 不依赖 didAddReceiver 回调是否被触发。
      player?.attachRemoteVideoRendererIfNeeded()
      let buffered = pendingRemoteCandidates
      pendingRemoteCandidates.removeAll()
      for candidate in buffered {
        player?.addIceCandidate(candidate)
      }
      scheduleFirstFrameWatchdogIfNeeded()
    case "candidate":
      if let candidate = message.candidate {
        emitDiagnostic(
          "remoteCandidate=\(mqttCandidateType(candidate["candidate"] as? String)) "
            + (isAnswered ? "added" : "buffered")
        )
        if isAnswered {
          player?.addIceCandidate(candidate)
        } else {
          pendingRemoteCandidates.append(candidate)
        }
      }
    case "talk":
      talkQueue.async { [weak self] in
        self?.handleTalkReply(message)
      }
    case "error":
      // 服务端错误回复（如未 join 等）；若正在等对讲回复则按失败处理。
      talkQueue.async { [weak self] in
        guard let self, self.pendingTalk != nil else { return }
        self.handleTalkReply(message)
      }
    case "pong":
      // 心跳续期成功确认；无需处理，下一条心跳继续续期。
      mqttClient?.markSignalType("pong")
    default:
      break
    }
  }

  /// ICE 建连后 6s/14s 各取一次入站统计（媒体真正到达会在这两个点体现）。
  private func scheduleStatsReport() {
    if statsReportScheduled { return }
    statsReportScheduled = true
    for delay in [6.0, 14.0] {
      timerQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
        guard let self, !self.isStopped else { return }
        self.player?.reportInboundStats()
      }
    }
  }

  private func scheduleAnswerTimeout(_ timeoutMs: Int) {
    cancelAnswerTimeout()
    let workItem = DispatchWorkItem { [weak self] in
      guard let self, !self.isStopped, !self.isAnswered else { return }
      self.emit([
        "event": "error",
        "playerId": self.playerId,
        "code": "ANSWER_TIMEOUT",
        "message": "Timed out waiting for answer.",
        "stage": self.stage,
      ])
    }
    answerTimeoutWorkItem = workItem
    timerQueue.asyncAfter(
      deadline: .now() + .milliseconds(max(timeoutMs, 1000)),
      execute: workItem
    )
  }

  private func cancelAnswerTimeout() {
    answerTimeoutWorkItem?.cancel()
    answerTimeoutWorkItem = nil
  }

  private func scheduleFirstFrameWatchdogIfNeeded() {
    cancelFirstFrameWatchdog()
    stoppedLock.lock()
    let alreadyRendered = firstFrameRendered
    stoppedLock.unlock()
    guard !alreadyRendered else { return }
    let workItem = DispatchWorkItem { [weak self] in
      guard let self, !self.isStopped else { return }
      self.player?.reportInboundStats()
      self.emit([
        "event": "error",
        "playerId": self.playerId,
        "code": "MEDIA_STALL",
        "message": "no media frame in \(Self.firstFrameTimeoutMs)ms",
        "stage": self.stage,
      ])
    }
    firstFrameTimeoutWorkItem = workItem
    timerQueue.asyncAfter(
      deadline: .now() + .milliseconds(Self.firstFrameTimeoutMs),
      execute: workItem
    )
  }

  private func cancelFirstFrameWatchdog() {
    firstFrameTimeoutWorkItem?.cancel()
    firstFrameTimeoutWorkItem = nil
  }

  private func startHeartbeat() {
    stopHeartbeat()
    scheduleHeartbeat(after: 30)
  }

  private func scheduleHeartbeat(after seconds: Double) {
    guard !isStopped else { return }
    stopHeartbeat()
    let workItem = DispatchWorkItem { [weak self] in
      guard
        let self,
        !self.isStopped,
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
    timerQueue.asyncAfter(deadline: .now() + seconds, execute: workItem)
  }

  private func stopHeartbeat() {
    heartbeatWorkItem?.cancel()
    heartbeatWorkItem = nil
  }

  private func emit(_ payload: [String: Any?]) {
    if Thread.isMainThread {
      emitEvent(payload)
    } else {
      DispatchQueue.main.async { [weak self] in
        self?.emitEvent(payload)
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

  private func emitSessionReady(_ session: NativeLiveSessionInfo) {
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
        "stunUrl": session.stunUrl ?? "",
        "turnUrl": session.turnUrl,
        "turnRealm": session.turnRealm ?? "",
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

  private var isAnswered: Bool {
    stoppedLock.lock()
    defer { stoppedLock.unlock() }
    return answerReceived
  }
}

/// 直播退出时通知服务端立即回收 WebRTC 会话（`POST /coalballpet/device/media/webrtc/stop`）。
///
/// 鉴权与建链一致：Bearer 设备 AccessToken；best-effort，失败只打日志。
func postWebRtcLiveStop(
  baseUrl: String,
  request: [String: Any],
  sessionId: String,
  connectTimeoutMs: Int
) {
  guard
    let url = coalballpetApiURL(
      baseUrl: baseUrl,
      path: "/device/media/webrtc/stop"
    )
  else { return }
  let accessToken: String
  do {
    accessToken = try fetchDeviceAccessTokenHttp(baseUrl: baseUrl, request: request)
  } catch {
    NSLog(
      "[WebRtcLiveNative] HTTP webrtc/stop skip accessTokenUnavailable "
        + "sessionId=%@ error=%@",
      maskSecretForLog(sessionId),
      error.localizedDescription
    )
    return
  }
  var urlRequest = URLRequest(url: url)
  urlRequest.httpMethod = "POST"
  urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
  urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
  urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
  urlRequest.httpBody = try? JSONSerialization.data(
    withJSONObject: ["SessionID": sessionId, "Reason": "app_exit"]
  )
  urlRequest.timeoutInterval = max(Double(connectTimeoutMs) / 1000.0, 8)
  do {
    let (_, response) = try synchronousData(for: urlRequest)
    let status = (response as? HTTPURLResponse)?.statusCode ?? -1
    NSLog(
      "[WebRtcLiveNative] HTTP webrtc/stop statusCode=%d sessionId=%@",
      status,
      maskSecretForLog(sessionId)
    )
  } catch {
    NSLog(
      "[WebRtcLiveNative] HTTP webrtc/stop failed sessionId=%@ error=%@",
      maskSecretForLog(sessionId),
      error.localizedDescription
    )
  }
}

// MARK: - 系统网络变化（与 Android NetworkChangeChannel 同协议）

/// 把系统网络变化推给 Dart 层。
///
/// 事件载荷：`{"reason": "available|lost|wifi|cellular|ethernet|other"}`。
/// 先用 NWPathMonitor 监听，再按当前默认路由类型给出 reason；同一 reason
/// 连续出现只推一次，避免切网过程中的抖动把 Dart 侧重建次数放大。
final class NetworkChangePublisher: NSObject, FlutterStreamHandler {
  private var eventSink: FlutterEventSink?
  private let monitor = NWPathMonitor()
  private let monitorQueue = DispatchQueue(label: "furball-network-change")
  private let lock = NSLock()
  private var lastReason: String?
  private var started = false

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    startIfNeeded()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func startIfNeeded() {
    lock.lock()
    if started {
      lock.unlock()
      return
    }
    started = true
    lock.unlock()
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      let reason: String
      if path.status != .satisfied {
        reason = "lost"
      } else if path.usesInterfaceType(.wifi) {
        reason = "wifi"
      } else if path.usesInterfaceType(.cellular) {
        reason = "cellular"
      } else if path.usesInterfaceType(.wiredEthernet) {
        reason = "ethernet"
      } else {
        reason = "available"
      }
      self.lock.lock()
      // NWPathMonitor 注册后会立刻回调一次「当前」网络：这一条只能当基线，
      // 否则页面刚打开就会被当成「网络变化」，白白重启一次直播会话。
      let isBaseline = self.lastReason == nil
      let duplicated = self.lastReason == reason
      self.lastReason = reason
      self.lock.unlock()
      guard !isBaseline, !duplicated else { return }
      DispatchQueue.main.async {
        self.eventSink?(["reason": reason])
      }
    }
    monitor.start(queue: monitorQueue)
  }
}

// MARK: - 信令/媒体诊断辅助（直播与回看共用）

/// 从 candidate 串里取 typ（host/srflx/relay/prflx）。
func mqttCandidateType(_ sdp: String?) -> String {
    guard let sdp else { return "unknown" }
    let parts = sdp.split(separator: " ").map(String.init)
    guard let index = parts.firstIndex(of: "typ"), index + 1 < parts.count else {
      return "unknown"
    }
    return parts[index + 1]
  }

/// 汇总 SDP 里每个 m-line 的方向（`audio=recvonly;video=recvonly`），
/// 用于定位 "Incompatible send direction" 这类方向不兼容问题。
func sdpMediaDirections(_ sdp: String) -> String {
  var result: [String] = []
  var current: String?
  for rawLine in sdp.components(separatedBy: .newlines) {
    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.hasPrefix("m=") {
      current = line.dropFirst(2).split(separator: " ").first.map(String.init)
    }
    guard let media = current else { continue }
    let direction: String?
    switch line {
    case "a=sendrecv": direction = "sendrecv"
    case "a=sendonly": direction = "sendonly"
    case "a=recvonly": direction = "recvonly"
    case "a=inactive": direction = "inactive"
    default: direction = nil
    }
    if let direction, !result.contains(where: { $0.hasPrefix(media + "=") }) {
      result.append("\(media)=\(direction)")
    }
  }
  return result.joined(separator: ";")
}

/// 把 StartWebRTC 下发的 Media 压成一行（codec/分辨率/帧率）。
func mediaSummary(_ media: [String: Any]?) -> String {
    guard let media else { return "nil" }
    let video = media["Video"] as? [String: Any] ?? [:]
    let audio = media["Audio"] as? [String: Any] ?? [:]
    let videoCodec = video["Codec"] as? String ?? "?"
    let width = (video["Width"] as? NSNumber)?.intValue ?? 0
    let height = (video["Height"] as? NSNumber)?.intValue ?? 0
    let fps = (video["FPS"] as? NSNumber)?.intValue ?? 0
    let audioCodec = audio["Codec"] as? String ?? "?"
    return "video=\(videoCodec) \(width)x\(height)@\(fps) audio=\(audioCodec)"
  }

/// 取 m=video 段的方向（sendrecv/sendonly/recvonly/inactive）。
func sdpVideoDirection(_ sdp: String) -> String {
    var inVideo = false
    for rawLine in sdp.components(separatedBy: .newlines) {
      let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      if line.hasPrefix("m=video") {
        inVideo = true
        continue
      }
      if line.hasPrefix("m=") { inVideo = false }
      if inVideo && line.hasPrefix("a=sendrecv") { return "sendrecv" }
      if inVideo && line.hasPrefix("a=sendonly") { return "sendonly" }
      if inVideo && line.hasPrefix("a=recvonly") { return "recvonly" }
      if inVideo && line.hasPrefix("a=inactive") { return "inactive" }
    }
    return "unknown"
  }

/// 从 SDP 里提取协商到的编解码名（去重），用于排查「握手成功但不出帧」。
func sdpCodecList(_ sdp: String) -> String {
    var names: [String] = []
    // 注意：SDP 用 CRLF，"\r\n" 在 Swift 里是单个 Character，必须按 .newlines 切。
    for rawLine in sdp.components(separatedBy: .newlines) {
      let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      guard line.hasPrefix("a=rtpmap:") else { continue }
      guard let space = line.firstIndex(of: " ") else { continue }
      let codec = line[line.index(after: space)...]
      let name = codec.split(separator: "/").first.map(String.init) ?? String(codec)
      if !names.contains(name) { names.append(name) }
    }
    return names.joined(separator: ",")
  }
