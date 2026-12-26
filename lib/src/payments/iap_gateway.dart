import 'dart:async';

import 'package:flutter/services.dart';

import 'iap_models.dart';

/// App Store 内购方法通道（原生 `ios/Runner/IapBridge.swift`）。
const String furballIapMethodChannel = 'furball_home/apple_iap';

/// App Store 新交易事件通道（原生桥仅在 `startObserving` 后推送，收到不 finish）。
const String furballIapEventChannel = 'furball_home/apple_iap/events';

/// App Store 内购网关抽象（StoreKit 2，仅 iOS 15+ 可用）。
///
/// 命名与装配方式遵循既有 [PaymentGateway] 模式；非 iOS 平台/测试环境使用
/// [UnsupportedIapGateway] 或由 Provider 缺省为 `null`。
abstract interface class IapGateway {
  /// 当前设备/账号是否可发起 App Store 支付。
  Future<bool> isSupported();

  /// 按商品 ID 拉取 StoreKit 商品（价格展示用 [IapProduct.displayPrice]）。
  Future<List<IapProduct>> fetchProducts(List<String> productIds);

  /// 发起购买；成功后返回携带 JWS 的结果，`finish` 由调用方在服务端结算后调用。
  Future<IapPurchaseResult> purchase({
    required String productId,
    String? appAccountToken,
  });

  /// 完成（终结）一笔交易；重复调用幂等，返回是否找到该交易。
  Future<bool> finish(String transactionId);

  /// 当前未结算的 StoreKit 交易（补单用）。
  Future<List<IapPendingTransaction>> pendingTransactions();

  /// 恢复购买：`currentEntitlements` 拉取（非续期订阅为空属正常）。
  Future<List<IapPendingTransaction>> restore();

  /// 开始监听 StoreKit 新交易并返回事件流；先订阅事件再通知原生开启监听，
  /// 避免漏收。重复调用返回同一事件流；配合 [stopObserving] 可再次开启。
  Stream<IapPendingTransaction> startObserving();

  /// 停止监听新交易（登出/页面销毁时调用）。
  Future<void> stopObserving();
}

/// 非 iOS / 未配置平台的内购实现：全部返回不可用语义，不抛异常。
final class UnsupportedIapGateway implements IapGateway {
  const UnsupportedIapGateway();

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<List<IapProduct>> fetchProducts(List<String> productIds) async =>
      const <IapProduct>[];

  @override
  Future<IapPurchaseResult> purchase({
    required String productId,
    String? appAccountToken,
  }) async {
    return const IapPurchaseResult(
      status: IapPurchaseStatus.unsupported,
      message: 'App Store purchase is not supported on this platform.',
    );
  }

  @override
  Future<bool> finish(String transactionId) async => false;

  @override
  Future<List<IapPendingTransaction>> pendingTransactions() async =>
      const <IapPendingTransaction>[];

  @override
  Future<List<IapPendingTransaction>> restore() async =>
      const <IapPendingTransaction>[];

  @override
  Stream<IapPendingTransaction> startObserving() => const Stream.empty();

  @override
  Future<void> stopObserving() async {}
}

/// 原生 MethodChannel 桥实现（对应 `ios/Runner/IapBridge.swift`）。
final class MethodChannelIapGateway implements IapGateway {
  MethodChannelIapGateway({MethodChannel? channel, EventChannel? eventChannel})
    : _channel = channel ?? const MethodChannel(furballIapMethodChannel),
      _eventChannel =
          eventChannel ?? const EventChannel(furballIapEventChannel);

  final MethodChannel _channel;
  final EventChannel _eventChannel;

  final _transactionController =
      StreamController<IapPendingTransaction>.broadcast();
  StreamSubscription<Object?>? _eventSubscription;
  bool _observing = false;

  @override
  Future<bool> isSupported() async {
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<IapProduct>> fetchProducts(List<String> productIds) async {
    if (productIds.isEmpty) return const <IapProduct>[];
    try {
      final payload = await _channel.invokeListMethod<Object?>(
        'products',
        <String, Object?>{'productIds': productIds},
      );
      return (payload ?? const <Object?>[])
          .whereType<Map<Object?, Object?>>()
          .map((item) => IapProduct.fromJson(_stringKeyed(item)))
          .toList(growable: false);
    } on MissingPluginException {
      return const <IapProduct>[];
    } on PlatformException {
      return const <IapProduct>[];
    }
  }

  @override
  Future<IapPurchaseResult> purchase({
    required String productId,
    String? appAccountToken,
  }) async {
    try {
      final arguments = <String, Object?>{'productId': productId};
      if (appAccountToken != null) {
        arguments['appAccountToken'] = appAccountToken;
      }
      final payload = await _channel.invokeMapMethod<String, Object?>(
        'purchase',
        arguments,
      );
      if (payload == null) {
        return const IapPurchaseResult(
          status: IapPurchaseStatus.unknown,
          message: 'App Store purchase returned an empty result.',
        );
      }
      return IapPurchaseResult.fromJson(payload);
    } on MissingPluginException {
      return const IapPurchaseResult(
        status: IapPurchaseStatus.unsupported,
        message: 'App Store purchase plugin is not registered.',
      );
    } on PlatformException catch (error) {
      return IapPurchaseResult(
        status: IapPurchaseStatus.fromName(error.code),
        message: error.message ?? error.code,
        code: error.code,
      );
    } on Object catch (error) {
      return IapPurchaseResult(
        status: IapPurchaseStatus.unknown,
        message: error.toString(),
      );
    }
  }

  @override
  Future<bool> finish(String transactionId) async {
    try {
      return await _channel.invokeMethod<bool>('finish', <String, Object?>{
            'transactionId': transactionId,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<IapPendingTransaction>> pendingTransactions() async {
    try {
      final payload = await _channel.invokeListMethod<Object?>(
        'pendingTransactions',
      );
      return _parseTransactions(payload);
    } on MissingPluginException {
      return const <IapPendingTransaction>[];
    } on PlatformException {
      return const <IapPendingTransaction>[];
    }
  }

  @override
  Future<List<IapPendingTransaction>> restore() async {
    try {
      final payload = await _channel.invokeListMethod<Object?>('restore');
      return _parseTransactions(payload);
    } on MissingPluginException {
      return const <IapPendingTransaction>[];
    } on PlatformException {
      return const <IapPendingTransaction>[];
    }
  }

  @override
  Stream<IapPendingTransaction> startObserving() {
    if (_observing) return _transactionController.stream;
    _observing = true;
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        _transactionController.add(
          IapPendingTransaction.fromJson(_stringKeyed(event)),
        );
      }
    });
    // 原生侧在 Dart 订阅就绪后开启，保证新交易不因监听空窗丢失；
    // 已漏收的由调用方用 pendingTransactions() 兜底。
    unawaited(_channel.invokeMethod<void>('startObserving').catchError((_) {}));
    return _transactionController.stream;
  }

  @override
  Future<void> stopObserving() async {
    if (!_observing) return;
    _observing = false;
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    try {
      await _channel.invokeMethod<void>('stopObserving');
    } on MissingPluginException {
      // 原生未注册时静默。
    } on PlatformException {
      // 忽略停止失败，避免登出链路被打断。
    }
  }

  List<IapPendingTransaction> _parseTransactions(Object? payload) {
    if (payload is! List) return const <IapPendingTransaction>[];
    return payload
        .whereType<Map<Object?, Object?>>()
        .map((item) => IapPendingTransaction.fromJson(_stringKeyed(item)))
        .toList(growable: false);
  }
}

Map<String, Object?> _stringKeyed(Map<Object?, Object?> value) {
  return value.map((key, item) => MapEntry(key.toString(), item));
}
