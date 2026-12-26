import Flutter
import UIKit

/// 平台视图工厂：把原生视频画面挂到 Flutter 的 UiKitView 上。
final class WebRtcLiveViewFactory: NSObject, FlutterPlatformViewFactory {
  private let store: NativeWebRtcPlayerStore

  init(store: NativeWebRtcPlayerStore) {
    self.store = store
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let playerId = (args as? [String: Any])?["playerId"] as? Int
    return WebRtcLivePlatformView(
      frame: frame,
      player: playerId.flatMap { store.player($0) }
    )
  }
}

final class WebRtcLivePlatformView: NSObject, FlutterPlatformView {
  private let rootView: UIView
  private weak var player: NativeWebRtcPlayer?

  init(frame: CGRect, player: NativeWebRtcPlayer?) {
    rootView = UIView(frame: frame)
    rootView.backgroundColor = .black
    self.player = player
    super.init()
    player?.containerView = rootView
  }

  func view() -> UIView {
    rootView
  }

  deinit {
    if player?.containerView === rootView {
      player?.containerView = nil
    }
  }
}
