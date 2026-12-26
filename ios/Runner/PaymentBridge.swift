import AlipaySDK
import Flutter
import UIKit
import WechatOpenSDK

final class PaymentBridge: NSObject, WXApiDelegate {
  static let shared = PaymentBridge()

  private var methodChannel: FlutterMethodChannel?
  private var pendingWechatResult: FlutterResult?
  private var pendingWechatOrderId: String?
  private var pendingAlipayResult: FlutterResult?
  private var pendingAlipayOrderId: String?
  private var pendingAlipayHandledKey: String?

  private override init() {
    super.init()
  }

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "furball_home/payments",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler(handle)
    methodChannel = channel
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(isAvailable(call.arguments as? [String: Any] ?? [:]))
    case "pay":
      pay(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func application(
    _ application: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if WXApi.handleOpen(url, delegate: self) {
      return true
    }
    if url.scheme == "furballpay" || url.absoluteString.contains("alipay") {
      AlipaySDK.defaultService().processOrder(withPaymentResult: url) { [weak self] resultDic in
        self?.handleAlipayResult(resultDic)
      }
      return true
    }
    return false
  }

  func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
  ) -> Bool {
    return WXApi.handleOpenUniversalLink(userActivity, delegate: self)
  }

  func onResp(_ resp: BaseResp!) {
    guard let payResp = resp as? PayResp else { return }
    handleWechatResult(payResp.errCode)
  }

  private func isAvailable(_ args: [String: Any]) -> Bool {
    switch paymentChannel(args) {
    case .wechat:
      return WXApi.isWXAppInstalled()
    case .alipay:
      return UIApplication.shared.canOpenURL(
        URL(string: "alipays://platformapi/startapp")!
      )
    case .unknown:
      return false
    }
  }

  private func pay(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let request = args["request"] as? [String: Any] ?? args
    let config = args["config"] as? [String: Any] ?? [:]
    switch paymentChannel(request) {
    case .wechat:
      payWechat(request: request, config: config, result: result)
    case .alipay:
      payAlipay(request: request, result: result)
    case .unknown:
      result(
        paymentResult(
          status: "unsupported",
          orderId: stringValue(request, "orderId"),
          message: "Unsupported payment channel."
        )
      )
    }
  }

  private func payWechat(
    request: [String: Any],
    config: [String: Any],
    result: @escaping FlutterResult
  ) {
    let orderId = stringValue(request, "orderId", "OrderID")
    let appId = stringValue(config, "wechatAppId").isEmpty
      ? stringValue(request, "appId")
      : stringValue(config, "wechatAppId")
    let partnerId = stringValue(config, "wechatPartnerId").isEmpty
      ? stringValue(request, "partnerId")
      : stringValue(config, "wechatPartnerId")
    let prepayId = stringValue(request, "prepayId", "PrepayID")
    let nonceStr = stringValue(request, "nonceStr", "NonceStr")
    let timeStamp = UInt32(stringValue(request, "timestamp", "timeStamp", "Timestamp")) ?? 0
    let sign = stringValue(request, "sign", "signStr", "Sign")
    let packageValue = stringValue(config, "wechatPackageValue").isEmpty
      ? (
        stringValue(request, "packageValue").isEmpty
          ? "Sign=WXPay"
          : stringValue(request, "packageValue")
      )
      : stringValue(config, "wechatPackageValue")
    guard
      !orderId.isEmpty, !appId.isEmpty, !partnerId.isEmpty,
      !prepayId.isEmpty, !nonceStr.isEmpty, timeStamp != 0, !sign.isEmpty
    else {
      result(
        paymentResult(
          status: "failed",
          orderId: orderId,
          message: "WeChat payment parameters are incomplete."
        )
      )
      return
    }
    guard WXApi.isWXAppInstalled() else {
      result(
        paymentResult(
          status: "unsupported",
          orderId: orderId,
          message: "WeChat is not installed."
        )
      )
      return
    }
    let universalLink = stringValue(config, "wechatUniversalLink").isEmpty
      ? stringValue(request, "universalLink")
      : stringValue(config, "wechatUniversalLink")
    _ = WXApi.registerApp(appId, universalLink: universalLink)
    pendingWechatOrderId = orderId
    pendingWechatResult = result
    let req = PayReq()
    req.partnerId = partnerId
    req.prepayId = prepayId
    req.nonceStr = nonceStr
    req.timeStamp = timeStamp
    req.package = packageValue
    req.sign = sign
    WXApi.send(req) { [weak self] success in
      guard let self else { return }
      if !success {
        self.clearPendingWechat()
        DispatchQueue.main.async {
          result(
            self.paymentResult(
              status: "failed",
              orderId: orderId,
              message: "Failed to start WeChat payment."
            )
          )
        }
      }
    }
  }

  private func payAlipay(
    request: [String: Any],
    result: @escaping FlutterResult
  ) {
    let orderId = stringValue(request, "orderId", "OrderID")
    let orderInfo = stringValue(request, "orderInfo", "PaymentParam")
    guard !orderId.isEmpty, !orderInfo.isEmpty else {
      result(
        paymentResult(
          status: "failed",
          orderId: orderId,
          message: "Alipay orderInfo is required."
        )
      )
      return
    }
    guard
      UIApplication.shared.canOpenURL(
        URL(string: "alipays://platformapi/startapp")!
      )
    else {
      result(
        paymentResult(
          status: "unsupported",
          orderId: orderId,
          message: "Alipay is not installed."
        )
      )
      return
    }
    pendingAlipayOrderId = orderId
    pendingAlipayHandledKey = nil
    pendingAlipayResult = result
    AlipaySDK.defaultService().payOrder(
      orderInfo,
      fromScheme: "furballpay"
    ) { [weak self] resultDic in
      self?.handleAlipayResult(resultDic)
    }
  }

  private func handleWechatResult(_ errorCode: Int32) {
    let result = pendingWechatResult
    let orderId = pendingWechatOrderId
    pendingWechatResult = nil
    pendingWechatOrderId = nil
    let status: String
    let message: String
    switch errorCode {
    case 0:
      status = "success"
      message = "WeChat payment succeeded."
    case -2:
      status = "cancelled"
      message = "WeChat payment was cancelled."
    default:
      status = "failed"
      message = "WeChat payment failed: \(errorCode)"
    }
    DispatchQueue.main.async {
      result?(self.paymentResult(status: status, orderId: orderId, message: message))
    }
  }

  private func handleAlipayResult(_ resultDic: [AnyHashable: Any]?) {
    let result = pendingAlipayResult
    let orderId = pendingAlipayOrderId
    let statusKey = resultDic?["resultStatus"] as? String ?? ""
    let key = "\(orderId ?? ""):\(statusKey)"
    if pendingAlipayHandledKey == key {
      return
    }
    pendingAlipayHandledKey = key
    let status: String
    let message: String
    switch statusKey {
    case "9000":
      status = "success"
      message = "支付宝支付成功。"
    case "8000":
      status = "waitingCheck"
      message = "支付宝支付处理中，请稍后查看订单状态。"
    case "6001":
      status = "cancelled"
      message = "支付宝支付已取消。"
    default:
      status = "failed"
      message = "支付宝支付失败：\(statusKey)"
    }
    pendingAlipayResult = nil
    pendingAlipayOrderId = nil
    DispatchQueue.main.async {
      result?(self.paymentResult(status: status, orderId: orderId, message: message))
    }
  }

  private func clearPendingWechat() {
    pendingWechatResult = nil
    pendingWechatOrderId = nil
  }

  private func paymentResult(
    status: String,
    orderId: String?,
    message: String
  ) -> [String: Any] {
    return [
      "status": status,
      "orderId": orderId ?? "",
      "message": message,
      "extra": [:]
    ]
  }

  private func paymentChannel(_ args: [String: Any]) -> PaymentChannel {
    switch stringValue(args, "payChannel", "channel").lowercased() {
    case "wechat", "1":
      return .wechat
    case "alipay", "2":
      return .alipay
    default:
      return .unknown
    }
  }

  private func stringValue(_ map: [String: Any], _ keys: String...) -> String {
    for key in keys {
      if let value = map[key] {
        return "\(value)"
      }
    }
    return ""
  }

  private enum PaymentChannel {
    case wechat
    case alipay
    case unknown
  }
}
