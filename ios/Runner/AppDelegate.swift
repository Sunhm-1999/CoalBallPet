import AVFoundation
import AudioToolbox
import CoreBluetooth
import CoreLocation
import Flutter
import Security
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// 蓝牙 / 定位权限查询用的常驻实例（授权弹窗与后续查询需要保持引用）。
  static var bleCentral: CBCentralManager?
  static var bleLocation: CLLocationManager?

  /// 底部导航切换音的原生播放器；由本对象持有一份，进程存活期间复用预加载的音效。
  private var navFeedbackChannel: NavFeedbackChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // 全新安装（且仅全新安装）时先清空遗留的会话 Keychain，必须早于
    // secure_session 通道注册、也早于 Dart 侧第一次 read。
    SecureSessionInstallPurge.purgeIfFreshInstall()
    // 照护日历的本地提醒依赖通知中心代理把点击与前台展示转交给插件；
    // 这里只设置 delegate，不注册远程推送。
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "SecureSessionChannel"
    ) {
      // 再兜一次（幂等）：不论 implicit engine 与 didFinishLaunching 谁先跑，
      // 清理都必须发生在 Dart 侧第一次 read 之前。
      SecureSessionInstallPurge.purgeIfFreshInstall()
      let channel = FlutterMethodChannel(
        name: "furball_home/secure_session",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler(handleSecureSessionCall)
      PaymentBridge.shared.register(with: registrar.messenger())
      IapBridge.shared.register(with: registrar.messenger())
      // 相机权限预检 + 主动申请：扫码页进入前先查一次，未授权时不挂相机
      // （避免反复闪）。
      //
      // iOS 的权限行是**按需生成**的：从未 requestAccess 过的 App，系统设置里
      // 根本不会出现「相机」开关，用户点「去开启」只会看到一页没有相机项的设置，
      // 形成死循环（2026-11-24 用户口径：「跳转系统设置后没有相机」）。所以除了
      // 布尔 `check`，这里再给 `status`（多态）与 `request`（弹一次系统框）。
      let cameraPermissionChannel = FlutterMethodChannel(
        name: "furball_home/camera_permission",
        binaryMessenger: registrar.messenger()
      )
      cameraPermissionChannel.setMethodCallHandler { call, result in
        switch call.method {
        case "check":
          // 老口径（布尔）：保留给同一通道的既有调用方与回退路径。
          switch AVCaptureDevice.authorizationStatus(for: .video) {
          case .authorized:
            result(true)
          default:
            result(false)
          }
        case "status":
          result(AppDelegate.cameraPermissionStatus())
        case "request":
          // 2026-12-03：与 Android 对齐成 `{state, dialogShown}`——`dialogShown`
          // 告诉 Dart 这次是否真的弹了系统框，没弹（iOS 拒绝过 / 正在限制）时
          // 「去开启」才跳系统设置。
          let before = AppDelegate.cameraPermissionStatus()
          AppDelegate.requestCameraPermission { status in
            result([
              "state": status,
              "dialogShown": before == "notDetermined",
            ])
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      // 蓝牙权限状态：附近设备页的失败卡按「缺附近设备 / 缺位置」给不同文案
      // （2026-11-20 用户口径）。
      let blePermissionChannel = FlutterMethodChannel(
        name: "furball_home/ble_permission",
        binaryMessenger: registrar.messenger()
      )
      blePermissionChannel.setMethodCallHandler { call, result in
        guard call.method == "check" || call.method == "request" else {
          result(FlutterMethodNotImplemented)
          return
        }
        if call.method == "request" {
          // 进入附近设备页主动要权限（2026-11-20 用户口径：「为啥现在进入发现附近
          // 设备页面没有获取权限呢」）：蓝牙授权由系统在首次使用 CoreBluetooth 时
          // 弹窗。iOS 的 CoreBluetooth **不需要定位权限**，2026-12-03 起这里不再
          // 连带申请 `requestWhenInUseAuthorization()`（地图要定位时由 geolocator
          // 在用户动作里单独申请）。
          AppDelegate.bleCentral = CBCentralManager(delegate: nil, queue: nil)
        }
        var bluetooth = true
        if #available(iOS 13.0, *) {
          bluetooth = CBCentralManager.authorization == .allowedAlways
        }
        let manager = AppDelegate.bleLocation ?? CLLocationManager()
        let location: Bool
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
          location = true
        default:
          location = false
        }
        // `location` 只用于展示已有授权状态；扫描是否需要定位由这个字段决定，
        // iOS 固定 false（与 Android 12+ 一致）。
        result([
          "bluetooth": bluetooth,
          "location": location,
          "locationRequired": false
        ])
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "WebrtcLiveBridge"
    ) {
      WebrtcLiveBridge.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "WebrtcPlaybackBridge"
    ) {
      WebrtcPlaybackBridge.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "InviteLinkRouter"
    ) {
      let channel = FlutterMethodChannel(
        name: "furball_home/invite_link",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler(handleInviteLinkCall)
      InviteLinkRouter.shared.attach(channel: channel)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "NavFeedbackChannel"
    ) {
      navFeedbackChannel = NavFeedbackChannel(messenger: registrar.messenger())
    }
  }

  /// 相机权限多态（Dart 侧 `CameraPermissionState` 的字符串口径）。
  ///
  /// 必须把 `notDetermined` 单独暴露出去：它代表「这台设备从未问过系统相机」，
  /// 此时设置里没有相机开关，只有 [requestCameraPermission] 能让系统生成该行。
  ///
  /// iOS 一旦拒绝就**不会再弹系统框**，所以 `.denied` 直接映射成
  /// `deniedForever`（与 Android「禁止后不再询问」同一语义）。
  private static func cameraPermissionStatus() -> String {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      return "granted"
    case .notDetermined:
      return "notDetermined"
    case .restricted:
      return "restricted"
    default:
      return "deniedForever"
    }
  }

  /// 主动申请相机权限：仅 `.notDetermined` 会弹系统框，其余状态直接回当前值。
  ///
  /// 一旦走到 `requestAccess`，设置里就会生成「相机」这一行——即使用户当场点
  /// 「不允许」，之后也能去设置里打开；这是 iOS 唯一能补出该开关的入口。
  private static func requestCameraPermission(
    completion: @escaping (String) -> Void
  ) {
    guard AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
    else {
      completion(cameraPermissionStatus())
      return
    }
    AVCaptureDevice.requestAccess(for: .video) { _ in
      DispatchQueue.main.async {
        completion(cameraPermissionStatus())
      }
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if PaymentBridge.shared.application(
      app,
      open: url,
      options: options
    ) {
      return true
    }
    InviteLinkRouter.shared.route(url: url)
    return super.application(app, open: url, options: options)
  }

  override func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
  ) -> Bool {
    if PaymentBridge.shared.application(
      application,
      continue: userActivity,
      restorationHandler: restorationHandler
    ) {
      return true
    }
    return super.application(
      application,
      continue: userActivity,
      restorationHandler: restorationHandler
    )
  }

  private func handleInviteLinkCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    guard call.method == "getInitialLink" else {
      result(FlutterMethodNotImplemented)
      return
    }
    result(InviteLinkRouter.shared.initialLink())
  }

  private func handleSecureSessionCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    guard
      let arguments = call.arguments as? [String: Any],
      let namespace = arguments["namespace"] as? String,
      !namespace.isEmpty
    else {
      result(
        FlutterError(
          code: "INVALID_ARGUMENT",
          message: "namespace is required",
          details: nil
        )
      )
      return
    }

    switch call.method {
    case "write":
      guard let value = arguments["value"] as? String,
        let data = value.data(using: .utf8)
      else {
        result(
          FlutterError(
            code: "INVALID_ARGUMENT",
            message: "value is required",
            details: nil
          )
        )
        return
      }
      let status = writeSecureSession(namespace: namespace, data: data)
      complete(status: status, result: result)
    case "read":
      readSecureSession(namespace: namespace, result: result)
    case "clear":
      let status = SecItemDelete(baseQuery(namespace: namespace) as CFDictionary)
      if status == errSecSuccess || status == errSecItemNotFound {
        result(nil)
      } else {
        complete(status: status, result: result)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func baseQuery(namespace: String) -> [String: Any] {
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: SecureSessionInstallPurge.service,
      kSecAttrAccount as String: namespace,
    ]
  }

  private func writeSecureSession(namespace: String, data: Data) -> OSStatus {
    let query = baseQuery(namespace: namespace)
    let deleteStatus = SecItemDelete(query as CFDictionary)
    if deleteStatus != errSecSuccess && deleteStatus != errSecItemNotFound {
      return deleteStatus
    }
    var attributes = query
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessible as String] =
      kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(attributes as CFDictionary, nil)
  }

  private func readSecureSession(namespace: String, result: @escaping FlutterResult) {
    var query = baseQuery(namespace: namespace)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound {
      result(nil)
      return
    }
    guard status == errSecSuccess else {
      complete(status: status, result: result)
      return
    }
    guard
      let data = item as? Data,
      let value = String(data: data, encoding: .utf8)
    else {
      result(
        FlutterError(
          code: "SECURE_STORAGE_FAILED",
          message: "Stored session data is invalid",
          details: nil
        )
      )
      return
    }
    result(value)
  }

  private func complete(status: OSStatus, result: @escaping FlutterResult) {
    if status == errSecSuccess {
      result(nil)
      return
    }
    result(
      FlutterError(
        code: "SECURE_STORAGE_FAILED",
        message: "Keychain operation failed",
        details: status
      )
    )
  }
}

/// 「卸载重装必须重新登录」的安装判定与清理。
///
/// iOS 的 Keychain 属于系统级存储，**删除 App 不会清空**（Apple 的既有行为，也没有
/// 「卸载即清除」的属性开关），而沙盒里的 UserDefaults 会随删除 App 一起清空。用这个
/// 差异判定安装状态：没有安装标记 = 全新安装，此时必须清掉 Keychain 里遗留的旧会话，
/// 否则重装后 `SecureSessionRestorer.restore()` 会直接读到上次的 token 并自动登录。
///
/// 要强制全体老用户重新登录（例如安全事件后）时，改 `markerKey` 的名字（如加 `_v2`
/// 后缀）即可：老标记读不到，所有用户都会走一次清理。
enum SecureSessionInstallPurge {
  /// 会话 Keychain 的 service，必须与 Dart 侧 `furball_home/secure_session` 通道、
  /// 以及下方 `baseQuery` 用的口径完全一致。
  static let service = "com.haimingsun.meiqiu.auth"
  /// 安装标记的 UserDefaults key（沙盒内，随卸载清除）。
  static let markerKey = "furball_home.install_marker"
  /// shared_preferences 在 iOS 上落在 UserDefaults，键统一带这个前缀。
  private static let sharedPreferencesKeyPrefix = "flutter."

  /// 仅在「全新安装」时清空该 service 下遗留的全部会话条目。
  /// - Parameters:
  ///   - defaults: 安装标记的读写容器，测试可注入独立 suite。
  ///   - service: 要清理的 Keychain service，测试可注入测试专用 service。
  ///   - markerKey: 安装标记 key。
  /// - Returns: `nil` 表示本次无需清理（已有标记，或判定为老版本升级）；否则返回本次清理的
  ///   `OSStatus`（清掉过条目 = `errSecSuccess`，本来就没有 = `errSecItemNotFound`）。
  @discardableResult
  static func purgeIfFreshInstall(
    defaults: UserDefaults = .standard,
    service: String = SecureSessionInstallPurge.service,
    markerKey: String = SecureSessionInstallPurge.markerKey
  ) -> OSStatus? {
    if defaults.object(forKey: markerKey) != nil {
      return nil
    }
    // 本次改动之前的老版本从未写过安装标记：只有「沙盒里已有 App 自己写过的
    // shared_preferences 数据」能证明它是升级而不是全新安装（Dart 侧在本清理之后才启动，
    // 所以真正全新安装的首次启动这里一定是空的；而卸载会把沙盒连同这些键一起清掉）。
    // 少了这一步，所有老用户升级到本版本后首次启动都会被当成重装、被迫重新登录一次。
    if defaults.dictionaryRepresentation().keys.contains(where: {
      $0.hasPrefix(sharedPreferencesKeyPrefix)
    }) {
      defaults.set(true, forKey: markerKey)
      return nil
    }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
    ]
    // 反复删到 `errSecItemNotFound` 为止：一次 `SecItemDelete` 不保证删光该 service 下的
    // 全部条目（macOS 实测一次只删一条；同一 service 下历史版本可能留下多个 namespace 的
    // 条目）。留一条就等于没修——Dart 侧读到旧 token 照样自动登录。上限只为防御性兜底，
    // 正常情况一两次就结束。
    var cleared = false
    var status = SecItemDelete(query as CFDictionary)
    if status == errSecSuccess {
      cleared = true
    }
    var attempts = 0
    while status == errSecSuccess && attempts < maxDeleteAttempts {
      attempts += 1
      status = SecItemDelete(query as CFDictionary)
      if status == errSecSuccess {
        cleared = true
      }
    }
    // 仅「确实没有了」才算清理完成并写标记；真错误（如 keychain 不可用）不写标记，
    // 下次启动再试——启动流程不因此中断，最坏情况只是回到改动前行为，不会卡住登录。
    guard status == errSecItemNotFound else {
      return status
    }
    defaults.set(true, forKey: markerKey)
    return cleared ? errSecSuccess : errSecItemNotFound
  }

  /// 删除循环的防御性上限（每轮都返回 `errSecSuccess` 时避免死循环）。
  private static let maxDeleteAttempts = 64
}

/// 底部导航切换的短促点击音。
///
/// 与 Android 的 SoundPool 对应，这里用 System Sound 预创建音效；55ms 的 WAV
/// 只承担 UI 点击反馈，不创建 AVAudioPlayer，也不占用 App 的音频会话。
private final class NavFeedbackChannel {
  private let channel: FlutterMethodChannel
  private var soundID: SystemSoundID = 0

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "furball_home/nav_feedback",
      binaryMessenger: messenger
    )
    let assetKey = FlutterDartProject.lookupKey(
      forAsset: "assets/audio/nav_tab_switch.wav"
    )
    if let path = Bundle.main.path(forResource: assetKey, ofType: nil) {
      _ = AudioServicesCreateSystemSoundID(
        URL(fileURLWithPath: path) as CFURL,
        &soundID
      )
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "playSwitchSound" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self, self.soundID != 0 else {
        result(false)
        return
      }
      AudioServicesPlaySystemSound(self.soundID)
      result(true)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
    if soundID != 0 {
      AudioServicesDisposeSystemSoundID(soundID)
    }
  }
}
