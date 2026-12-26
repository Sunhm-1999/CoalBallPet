import Flutter
import Foundation
import StoreKit
import UIKit

/// App Store 内购桥（StoreKit 2，iOS 15+）。
///
/// 镜像 `PaymentBridge` 的注册方式：在 AppDelegate 的
/// `didInitializeImplicitFlutterEngine` 里与 `PaymentBridge.shared` 一起注册。
///
/// 方法通道 `furball_home/apple_iap`：
/// - `isSupported` → Bool（当前设备/账号是否可发起 App Store 支付）
/// - `products({productIds})` → [{productId, priceMinor, currency, displayPrice, title}]
/// - `purchase({productId, appAccountToken})` →
///   {status: success|cancelled|failed|pending|unsupported|unknown,
///    transactionId?, signedTransaction?, message, extra:{code?}}
/// - `finish({transactionId})` → Bool
/// - `pendingTransactions()` → [{transactionId, signedTransaction, productId}]
/// - `restore()` → [{transactionId, signedTransaction, productId}]（currentEntitlements）
/// - `startObserving()` / `stopObserving()`：控制事件监听 Task。
///
/// 事件通道 `furball_home/apple_iap/events`：StoreKit 收到新交易时推送
/// [{transactionId, signedTransaction, productId}]，**不自动 finish**；
/// `Transaction.finish` 时机严格由 Dart 侧控制。
final class IapBridge: NSObject {
  static let shared = IapBridge()

  private static let methodChannelName = "furball_home/apple_iap"
  private static let eventChannelName = "furball_home/apple_iap/events"
  private static let finishedKey = "furball_home.apple_iap.finished_transactions"

  private var eventHandler = IapEventStreamHandler()

  /// 已由 Dart 侧确认终态（verify 成功、业务丢弃或退款撤销）的交易 ID 集合；
  /// 持久化到 UserDefaults，避免重启后把历史已完结交易再次当 pending 上送。
  private var finishedTransactionIds = Set<UInt64>()
  private var stateLock = NSLock()

  /// 最近观察到的 Product/Transaction 缓存（finish 时按 id 反查）。
  private var productCache = [String: Product]()
  private var transactionCache = [UInt64: Transaction]()
  private var transactionJwsCache = [UInt64: String]()

  /// Transaction.updates 监听 Task（startObserving 启动，stopObserving 取消）。
  private var updatesTask: Task<Void, Never>?

  private override init() {
    super.init()
    if let stored = UserDefaults.standard.array(forKey: IapBridge.finishedKey)
      as? [NSNumber] {
      finishedTransactionIds = Set(stored.map { $0.uint64Value })
    }
  }

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: IapBridge.methodChannelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler(handle)
    let events = FlutterEventChannel(
      name: IapBridge.eventChannelName,
      binaryMessenger: messenger
    )
    events.setStreamHandler(eventHandler)
  }

  // MARK: - 方法分发

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      result(isSupported())
    case "products":
      products(call, result: result)
    case "purchase":
      purchase(call, result: result)
    case "finish":
      finish(call, result: result)
    case "pendingTransactions":
      Task { await pendingTransactions(result: result) }
    case "restore":
      Task { await restore(result: result) }
    case "startObserving":
      startObserving()
      result(nil)
    case "stopObserving":
      stopObserving()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func isSupported() -> Bool {
    guard #available(iOS 15.0, *) else { return false }
    return SKPaymentQueue.canMakePayments()
  }

  private func products(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let ids = (args["productIds"] as? [String]) ?? []
    guard !ids.isEmpty else {
      result([])
      return
    }
    Task {
      do {
        let products = try await Product.products(for: ids)
        stateLock.lock()
        for product in products {
          productCache[product.id] = product
        }
        stateLock.unlock()
        let payload = products.map(productPayload)
        DispatchQueue.main.async { result(payload) }
      } catch {
        DispatchQueue.main.async {
          result(
            FlutterError(
              code: "PRODUCTS_FETCH_FAILED",
              message: "Failed to load products: \(error.localizedDescription)",
              details: nil
            )
          )
        }
      }
    }
  }

  private func purchase(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let productId = stringValue(args, "productId")
    guard !productId.isEmpty else {
      result(
        purchasePayload(
          status: "failed",
          message: "productId is required.",
          extraCode: "STOREKIT_INVALID_ARGUMENT"
        )
      )
      return
    }
    let appAccountToken = UUID(uuidString: stringValue(args, "appAccountToken"))
    Task {
      let outcome = await performPurchase(
        productId: productId,
        appAccountToken: appAccountToken
      )
      DispatchQueue.main.async { result(outcome) }
    }
  }

  private func finish(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    guard let raw = UInt64(stringValue(args, "transactionId")) else {
      result(false)
      return
    }
    Task {
      let finished = await finishTransaction(raw)
      DispatchQueue.main.async { result(finished) }
    }
  }

  private func pendingTransactions(result: @escaping FlutterResult) async {
    var entries = [[String: Any]]()
    for await verification in Transaction.all {
      guard case .verified(let transaction) = verification else { continue }
      let signedTransaction = verification.jwsRepresentation
      remember(transaction, signedTransaction: signedTransaction)
      // 退款/撤销交易不属于待补单范围，直接记终态；未撤销时 revocationDate
      // 为 nil（部分场景 Apple 用 distantPast 表示未撤销），两种空值都放行。
      if let revocationDate = transaction.revocationDate,
        revocationDate != .distantPast {
        markFinished(transaction.id)
        continue
      }
      if transaction.isUpgraded {
        continue
      }
      stateLock.lock()
      let alreadyFinished = finishedTransactionIds.contains(transaction.id)
      stateLock.unlock()
      if alreadyFinished {
        continue
      }
      entries.append(transactionEntry(transaction, signedTransaction: signedTransaction))
    }
    DispatchQueue.main.async { result(entries) }
  }

  private func restore(result: @escaping FlutterResult) async {
    var entries = [[String: Any]]()
    // currentEntitlements 只包含当前有效权益：消耗型与非续期订阅
    // 不在其中，返回空列表属正常（由 pendingTransactions 兜底补单）。
    for await verification in Transaction.currentEntitlements {
      guard case .verified(let transaction) = verification else { continue }
      let signedTransaction = verification.jwsRepresentation
      remember(transaction, signedTransaction: signedTransaction)
      entries.append(transactionEntry(transaction, signedTransaction: signedTransaction))
    }
    DispatchQueue.main.async { result(entries) }
  }

  // MARK: - StoreKit 2 执行

  private func performPurchase(
    productId: String,
    appAccountToken: UUID?
  ) async -> [String: Any] {
    guard isSupported() else {
      return purchasePayload(
        status: "unsupported",
        message: "App Store payment is not available.",
        extraCode: "STOREKIT_NOT_AVAILABLE"
      )
    }
    stateLock.lock()
    let cached = productCache[productId]
    stateLock.unlock()
    do {
      let selected: Product
      if let cached {
        selected = cached
      } else {
        let fetched = try await Product.products(for: [productId])
        guard let first = fetched.first else {
          NSLog("apple_iap purchase failed: product not found for %@", productId)
          return purchasePayload(
            status: "failed",
            message: "Product not found: \(productId)",
            extraCode: "STOREKIT_PRODUCT_NOT_FOUND"
          )
        }
        selected = first
        stateLock.lock()
        productCache[first.id] = first
        stateLock.unlock()
      }
      var options = Set<Product.PurchaseOption>()
      if let appAccountToken {
        options.insert(.appAccountToken(appAccountToken))
      }
      let purchaseResult = try await selected.purchase(options: options)
      switch purchaseResult {
      case .success(let verification):
        switch verification {
        case .verified(let transaction):
          let signedTransaction = verification.jwsRepresentation
          remember(transaction, signedTransaction: signedTransaction)
          return purchasePayload(
            status: "success",
            transaction: transaction,
            signedTransaction: signedTransaction,
            message: "App Store purchase succeeded.",
            extraCode: nil
          )
        case .unverified(_, let error):
          NSLog("apple_iap purchase failed: transaction verification error: %@", error.localizedDescription)
          return purchasePayload(
            status: "failed",
            message: "App Store transaction verification failed: \(error.localizedDescription)",
            extraCode: "STOREKIT_VERIFICATION_FAILED"
          )
        }
      case .userCancelled:
        return purchasePayload(
          status: "cancelled",
          message: "App Store purchase was cancelled.",
          extraCode: nil
        )
      case .pending:
        // 家长批准等场景：不 finish，稍后由补单协调器经 pending 校验结算。
        return purchasePayload(
          status: "pending",
          message: "App Store purchase is pending approval.",
          extraCode: nil
        )
      @unknown default:
        return purchasePayload(
          status: "unknown",
          message: "App Store purchase returned an unknown result.",
          extraCode: nil
        )
      }
    } catch {
      let code = storeKitFailureCode(error) ?? "STOREKIT_UNKNOWN"
      NSLog("apple_iap purchase failed: code=%@ error=%@", code, error.localizedDescription)
      return purchasePayload(
        status: storeKitFailureStatus(error),
        message: "App Store purchase failed: \(error.localizedDescription)",
        extraCode: code
      )
    }
  }

  private func finishTransaction(_ id: UInt64) async -> Bool {
    stateLock.lock()
    var transaction = transactionCache[id]
    stateLock.unlock()
    if transaction == nil {
      for await verification in Transaction.all {
        guard case .verified(let item) = verification else { continue }
        remember(item)
        if item.id == id {
          transaction = item
          break
        }
      }
    }
    guard transaction != nil else { return false }
    // finish 幂等：已完结时返回 false 也视为达成终态，照常记录。
    _ = await transaction?.finish()
    markFinished(id)
    return true
  }

  // MARK: - 事件监听

  private func startObserving() {
    stopObserving()
    updatesTask = Task { [weak self] in
      guard let self else { return }
      for await verification in Transaction.updates {
        guard case .verified(let transaction) = verification else { continue }
        let signedTransaction = verification.jwsRepresentation
        self.remember(transaction, signedTransaction: signedTransaction)
        // Flutter 事件 sink 需要回到主线程投递。
        let payload = self.transactionEntry(transaction, signedTransaction: signedTransaction)
        DispatchQueue.main.async {
          self.eventHandler.send(payload)
        }
      }
    }
  }

  private func stopObserving() {
    updatesTask?.cancel()
    updatesTask = nil
  }

  // MARK: - 状态与持久化

  private func remember(_ transaction: Transaction, signedTransaction: String? = nil) {
    stateLock.lock()
    transactionCache[transaction.id] = transaction
    if let signedTransaction {
      transactionJwsCache[transaction.id] = signedTransaction
    }
    stateLock.unlock()
  }

  private func markFinished(_ id: UInt64) {
    stateLock.lock()
    finishedTransactionIds.insert(id)
    let values = finishedTransactionIds.sorted().map { NSNumber(value: $0) }
    UserDefaults.standard.set(values, forKey: IapBridge.finishedKey)
    stateLock.unlock()
  }

  // MARK: - 载荷构造

  private func productPayload(_ product: Product) -> [String: Any] {
    let priceMinor = NSDecimalNumber(decimal: product.price)
      .multiplying(by: NSDecimalNumber(value: 100))
      .rounding(accordingToBehavior: NSDecimalNumberHandler(
        roundingMode: .plain,
        scale: 0,
        raiseOnExactness: false,
        raiseOnOverflow: false,
        raiseOnUnderflow: false,
        raiseOnDivideByZero: false
      ))
    return [
      "productId": product.id,
      "priceMinor": priceMinor.intValue,
      "currency": productCurrencyCode(product),
      "displayPrice": product.displayPrice,
      "title": product.displayName,
    ]
  }

  private func transactionEntry(
    _ transaction: Transaction,
    signedTransaction: String? = nil
  ) -> [String: Any] {
    stateLock.lock()
    let jws = signedTransaction ?? transactionJwsCache[transaction.id] ?? ""
    stateLock.unlock()
    return [
      "transactionId": String(transaction.id),
      "signedTransaction": jws,
      "productId": transaction.productID,
    ]
  }

  private func purchasePayload(
    status: String,
    transaction: Transaction? = nil,
    signedTransaction: String? = nil,
    message: String,
    extraCode: String?
  ) -> [String: Any] {
    var payload = [
      "status": status,
      "message": message,
      "extra": (extraCode == nil)
        ? [String: Any]()
        : ["code": extraCode as Any],
    ] as [String: Any]
    if let transaction {
      stateLock.lock()
      let jws = signedTransaction ?? transactionJwsCache[transaction.id] ?? ""
      stateLock.unlock()
      payload["transactionId"] = String(transaction.id)
      payload["signedTransaction"] = jws
      payload["productId"] = transaction.productID
    }
    return payload
  }

  private func storeKitFailureStatus(_ error: Error) -> String {
    if let storeKitError = error as? StoreKitError,
      case StoreKitError.userCancelled = storeKitError {
      return "cancelled"
    }
    return "failed"
  }

  private func storeKitFailureCode(_ error: Error) -> String? {
    if let storeKitError = error as? StoreKitError {
      switch storeKitError {
      case .userCancelled: return "STOREKIT_CANCELLED"
      case .networkError: return "STOREKIT_NETWORK_ERROR"
      case .systemError: return "STOREKIT_SYSTEM_ERROR"
      case .notEntitled: return "STOREKIT_NOT_ENTITLED"
      case .notAvailableInStorefront: return "STOREKIT_UNAVAILABLE"
      case .unknown: return "STOREKIT_UNKNOWN"
      default: return "STOREKIT_FAILED"
      }
    }
    let nsError = error as NSError
    if nsError.domain == SKErrorDomain {
      switch SKError.Code(rawValue: nsError.code) {
      case .paymentCancelled: return "STOREKIT_CANCELLED"
      case .paymentNotAllowed, .paymentInvalid: return "STOREKIT_PAYMENT_INVALID"
      case .storeProductNotAvailable: return "STOREKIT_PRODUCT_NOT_AVAILABLE"
      case .cloudServiceNetworkConnectionFailed: return "STOREKIT_NETWORK_ERROR"
      case .cloudServicePermissionDenied, .cloudServiceRevoked:
        return "STOREKIT_CLOUD_SERVICE_DENIED"
      default: return "SK_ERROR_\(nsError.code)"
      }
    }
    return nil
  }

  /// 从 Product 的展示风格里取货币码；拿不到时回退当前区域设置。
  private func productCurrencyCode(_ product: Product) -> String {
    let code = product.priceFormatStyle.currencyCode
    if !code.isEmpty {
      return code
    }
    if let code = Locale.current.currencyCode {
      return code
    }
    return "CNY"
  }

  private func stringValue(_ map: [String: Any], _ key: String) -> String {
    if let value = map[key] {
      return "\(value)"
    }
    return ""
  }
}

/// 事件通道流处理器：把 StoreKit 新交易转发给 Dart。
private final class IapEventStreamHandler: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func send(_ payload: [String: Any]) {
    guard let sink else { return }
    sink(payload)
  }
}
