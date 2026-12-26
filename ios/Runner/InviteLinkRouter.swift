import Flutter
import Foundation

/// 外部深链路由：邀请（`furball-home://invite?code=`）与分享。
///
/// AppDelegate / SceneDelegate 把收到的链接交给 [route]，
/// Flutter 侧通过 `furball_home/invite_link` 通道的 `getInitialLink`
/// 读取最近一次链接，运行期新链接以 `onLink` 事件推送。
final class InviteLinkRouter {
  static let shared = InviteLinkRouter()

  /// 同一条链接的重复投递压制窗口（秒）。
  private static let duplicateDeliveryWindow: TimeInterval = 1

  private var channel: FlutterMethodChannel?
  private var lastLink: String?
  private var lastDeliveredLink: String?
  private var lastDeliveredAt: Date?

  /// 实际投递（或留存为初始链接）的次数；去重窗口内被压制的重复请求不计入。
  private(set) var deliveredCount = 0

  private init() {}

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func route(url: URL) {
    guard url.scheme?.lowercased() == "furball-home" else {
      NSLog("[LinkRouter] ignored non-furball-home url scheme=%@", url.scheme ?? "-")
      return
    }
    let link = url.absoluteString
    let now = Date()
    if link == lastDeliveredLink,
      let deliveredAt = lastDeliveredAt,
      now.timeIntervalSince(deliveredAt) < Self.duplicateDeliveryWindow
    {
      NSLog("[LinkRouter] duplicate delivery suppressed")
      return
    }
    lastDeliveredLink = link
    lastDeliveredAt = now
    lastLink = link
    deliveredCount += 1
    // 冷启动时通道还没 attach：只留 lastLink，由 Dart 的 `getInitialLink` 补读。
    NSLog(
      "[LinkRouter] deliver (channel=%@)",
      channel == nil ? "pending-initial" : "live"
    )
    channel?.invokeMethod("onLink", arguments: link)
  }

  func initialLink() -> String? {
    return lastLink
  }
}
