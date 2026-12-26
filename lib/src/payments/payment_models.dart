enum PaymentChannel {
  wechat,
  alipay,
  unknown;

  static PaymentChannel fromName(Object? value) {
    return switch (value?.toString().toLowerCase()) {
      'wechat' || 'wx' || '1' => PaymentChannel.wechat,
      'alipay' || 'ali' || '2' => PaymentChannel.alipay,
      _ => PaymentChannel.unknown,
    };
  }

  String get name => switch (this) {
    PaymentChannel.wechat => 'wechat',
    PaymentChannel.alipay => 'alipay',
    PaymentChannel.unknown => 'unknown',
  };
}

enum PaymentStatus {
  success,
  failed,
  cancelled,
  waitingCheck,
  timeout,
  unsupported,
  unknown;

  static PaymentStatus fromValue(Object? value) {
    return switch (value?.toString().toLowerCase()) {
      'success' || '9000' || '0' => PaymentStatus.success,
      'cancelled' || 'canceled' || '6001' || '-2' => PaymentStatus.cancelled,
      'waitingcheck' ||
      'waiting_check' ||
      'processing' ||
      '8000' => PaymentStatus.waitingCheck,
      'timeout' => PaymentStatus.timeout,
      'unsupported' || 'unavailable' => PaymentStatus.unsupported,
      'failed' || '4000' || '6002' || '6004' || '-1' => PaymentStatus.failed,
      _ => PaymentStatus.unknown,
    };
  }
}

final class PaymentRequest {
  const PaymentRequest({
    required this.channel,
    required this.orderId,
    this.orderInfo,
    this.appId,
    this.partnerId,
    this.prepayId,
    this.nonceStr,
    this.timestamp,
    this.sign,
    this.packageValue = 'Sign=WXPay',
    this.universalLink,
    this.extra = const <String, Object?>{},
  });

  final PaymentChannel channel;
  final String orderId;
  final String? orderInfo;
  final String? appId;
  final String? partnerId;
  final String? prepayId;
  final String? nonceStr;
  final String? timestamp;
  final String? sign;
  final String packageValue;
  final String? universalLink;
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => <String, Object?>{
    'channel': channel.name,
    'payChannel': channel.name,
    'orderId': orderId,
    'orderInfo': orderInfo,
    'appId': appId,
    'partnerId': partnerId,
    'prepayId': prepayId,
    'nonceStr': nonceStr,
    'timestamp': timestamp,
    'sign': sign,
    'packageValue': packageValue,
    'universalLink': universalLink,
    'extra': extra,
  };
}

final class PaymentResult {
  const PaymentResult({
    required this.status,
    this.orderId,
    this.message,
    this.extra = const <String, Object?>{},
  });

  final PaymentStatus status;
  final String? orderId;
  final String? message;
  final Map<String, Object?> extra;

  bool get isSuccess => status == PaymentStatus.success;

  bool get shouldWaitForOrder {
    return status == PaymentStatus.success ||
        status == PaymentStatus.waitingCheck ||
        status == PaymentStatus.timeout;
  }

  factory PaymentResult.fromJson(Map<String, Object?> json) {
    final extra = json['extra'];
    return PaymentResult(
      status: PaymentStatus.fromValue(json['status'] ?? json['code']),
      orderId: _nullableString(json['orderId'] ?? json['OrderID']),
      message: _nullableString(json['message'] ?? json['msg']),
      extra: extra is Map
          ? extra.map((key, value) => MapEntry(key.toString(), value))
          : json,
    );
  }
}

String? _nullableString(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}
