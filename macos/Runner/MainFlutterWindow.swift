import Cocoa
import FlutterMacOS
import Security

class MainFlutterWindow: NSWindow {
  private var previewContentSize: NSSize?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    applyPreviewContentSizeIfRequested()

    RegisterGeneratedPlugins(registry: flutterViewController)
    SecureSessionChannel.register(
      messenger: flutterViewController.engine.binaryMessenger
    )

    super.awakeFromNib()
  }

  /// 开发期在 mac 上按手机机型尺寸预览版式：设置环境变量
  /// `FURBALL_MACOS_WINDOW_SIZE=375x812`（宽 x 高，逻辑 pt，指窗口内容区尺寸；
  /// iPhone X 即 375x812）后启动，窗口会按该尺寸显示并居中对齐屏幕顶部。
  /// 未设置（含正式发版）时完全保持 MainMenu.xib 里的默认窗口尺寸不变。
  private func applyPreviewContentSizeIfRequested() {
    guard
      let raw = ProcessInfo.processInfo.environment["FURBALL_MACOS_WINDOW_SIZE"],
      let contentSize = MainFlutterWindow.previewContentSize(from: raw)
    else {
      return
    }

    previewContentSize = contentSize
    applyPreviewSize(contentSize)

    // 启动约 1 秒后引擎/插件侧会把窗口尺寸改写回它自己的初始值（实测 375x812 会被改成
    // 389x848），这里在启动阶段再断言两次：只有尺寸真的被改掉时才纠回目标尺寸，之后不再干预，
    // 不影响用户手动缩放窗口。
    for delay in [1.5, 3.0] {
      DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
        guard let self, let target = self.previewContentSize else { return }
        guard self.isContentSizeOffTarget(target) else { return }
        self.applyPreviewSize(target)
      }
    }
  }

  private func applyPreviewSize(_ contentSize: NSSize) {
    setContentSize(contentSize)

    guard let visibleFrame = (screen ?? NSScreen.main)?.visibleFrame else {
      return
    }
    var frame = self.frame
    frame.origin.x = visibleFrame.minX + max(0, (visibleFrame.width - frame.width) / 2)
    frame.origin.y = max(visibleFrame.minY, visibleFrame.maxY - frame.height - 24)
    setFrame(frame, display: true)
  }

  private func isContentSizeOffTarget(_ target: NSSize) -> Bool {
    let current = contentRect(forFrameRect: frame).size
    return abs(current.width - target.width) > 0.5 || abs(current.height - target.height) > 0.5
  }

  private static func previewContentSize(from raw: String) -> NSSize? {
    let parts = raw.lowercased().split(separator: "x")
    guard
      parts.count == 2,
      let width = Double(parts[0]),
      let height = Double(parts[1]),
      width > 0,
      height > 0
    else {
      return nil
    }
    return NSSize(width: width, height: height)
  }
}

private final class SecureSessionChannel {
  private static let channelName = "furball_home/secure_session"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler(handle)
  }

  private static func handle(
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
      guard
        let value = arguments["value"] as? String,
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

  private static func baseQuery(namespace: String) -> [String: Any] {
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.haimingsun.meiqiu.auth",
      kSecAttrAccount as String: namespace,
    ]
  }

  private static func writeSecureSession(
    namespace: String,
    data: Data
  ) -> OSStatus {
    let query = baseQuery(namespace: namespace)
    let deleteStatus = SecItemDelete(query as CFDictionary)
    if deleteStatus != errSecSuccess && deleteStatus != errSecItemNotFound {
      return deleteStatus
    }
    var attributes = query
    attributes[kSecValueData as String] = data
    return SecItemAdd(attributes as CFDictionary, nil)
  }

  private static func readSecureSession(
    namespace: String,
    result: @escaping FlutterResult
  ) {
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

  private static func complete(
    status: OSStatus,
    result: @escaping FlutterResult
  ) {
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
