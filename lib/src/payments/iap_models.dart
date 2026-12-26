/// App Store 内购（StoreKit 2）结果状态，镜像原生桥 `status` 字段。
enum IapPurchaseStatus {
  success,
  cancelled,
  failed,
  pending,
  unsupported,
  unknown;

  static IapPurchaseStatus fromName(Object? value) {
    return switch (value?.toString().toLowerCase()) {
      'success' || 'purchased' => IapPurchaseStatus.success,
      'cancelled' || 'canceled' => IapPurchaseStatus.cancelled,
      'failed' => IapPurchaseStatus.failed,
      'pending' => IapPurchaseStatus.pending,
      'unsupported' || 'unavailable' => IapPurchaseStatus.unsupported,
      _ => IapPurchaseStatus.unknown,
    };
  }

  String get name => switch (this) {
    IapPurchaseStatus.success => 'success',
    IapPurchaseStatus.cancelled => 'cancelled',
    IapPurchaseStatus.failed => 'failed',
    IapPurchaseStatus.pending => 'pending',
    IapPurchaseStatus.unsupported => 'unsupported',
    IapPurchaseStatus.unknown => 'unknown',
  };

  bool get isSuccess => this == IapPurchaseStatus.success;

  bool get isTerminal =>
      this == IapPurchaseStatus.success ||
      this == IapPurchaseStatus.cancelled ||
      this == IapPurchaseStatus.failed ||
      this == IapPurchaseStatus.unsupported;
}

/// StoreKit 商品（原生桥 `products` 返回项）。
///
/// [displayPrice] 由 StoreKit 按商店前台本地化（如 `¥6.00`），iOS 界面直接展示；
/// [priceMinor]/[currency] 为桥端换算的展示用金额（两位小数），用于与后端目录
/// 金额做语义一致的最小单位比较，不作为校验依据。
final class IapProduct {
  const IapProduct({
    required this.productId,
    required this.priceMinor,
    required this.currency,
    required this.displayPrice,
    required this.title,
  });

  final String productId;
  final int priceMinor;
  final String currency;
  final String displayPrice;
  final String title;

  factory IapProduct.fromJson(Map<String, Object?> json) {
    return IapProduct(
      productId: (json['productId'] ?? '').toString(),
      priceMinor: _minorOf(json['priceMinor']),
      currency: (json['currency'] ?? '').toString(),
      displayPrice: (json['displayPrice'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
    );
  }
}

/// 一次 App Store 购买的结果（原生桥 `purchase` 返回）。
///
/// 仅 [IapPurchaseStatus.success] 携带 [signedTransaction]（JWS），由客户端
/// 上送 `/furball_home/orders/apple/verify` 结算；[transactionId] 在
/// success/pending 下都有值，成功结算后才调用网关 `finish`。
final class IapPurchaseResult {
  const IapPurchaseResult({
    required this.status,
    this.transactionId,
    this.signedTransaction,
    this.productId,
    this.message = '',
    this.code,
  });

  final IapPurchaseStatus status;
  final String? transactionId;
  final String? signedTransaction;
  final String? productId;
  final String message;

  /// 原生侧归类的错误码（如 `STOREKIT_*`），用于日志与兜底提示。
  final String? code;

  factory IapPurchaseResult.fromJson(Map<String, Object?> json) {
    final extra = json['extra'];
    final extraMap = extra is Map
        ? extra.map((key, value) => MapEntry(key.toString(), value))
        : const <String, Object?>{};
    return IapPurchaseResult(
      status: IapPurchaseStatus.fromName(json['status']),
      transactionId: _nullableString(json['transactionId']),
      signedTransaction: _nullableString(json['signedTransaction']),
      productId: _nullableString(json['productId']),
      message: _nullableString(json['message']) ?? '',
      code: extraMap['code']?.toString(),
    );
  }
}

/// 待结算/待补单的 StoreKit 交易（原生桥 `pendingTransactions`/`restore`
/// 返回项；事件通道推送的新交易也复用同构负载）。
final class IapPendingTransaction {
  const IapPendingTransaction({
    required this.transactionId,
    required this.signedTransaction,
    required this.productId,
  });

  final String transactionId;
  final String signedTransaction;
  final String productId;

  factory IapPendingTransaction.fromJson(Map<String, Object?> json) {
    return IapPendingTransaction(
      transactionId: (json['transactionId'] ?? '').toString(),
      signedTransaction: (json['signedTransaction'] ?? '').toString(),
      productId: (json['productId'] ?? '').toString(),
    );
  }
}

String? _nullableString(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

int _minorOf(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
