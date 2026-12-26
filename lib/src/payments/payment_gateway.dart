import 'dart:async';

import 'package:flutter/services.dart';

import 'payment_models.dart';

const String furballPaymentMethodChannel = 'furball_home/payments';

final class PaymentGatewayConfig {
  const PaymentGatewayConfig({
    this.wechatAppId = '',
    this.wechatPartnerId = '',
    this.wechatPackageValue = 'Sign=WXPay',
    this.wechatUniversalLink = '',
    this.alipaySignAppId = '',
    this.timeout = const Duration(minutes: 3),
  });

  final String wechatAppId;
  final String wechatPartnerId;
  final String wechatPackageValue;
  final String wechatUniversalLink;
  final String alipaySignAppId;
  final Duration timeout;

  Map<String, Object?> toJson() => <String, Object?>{
    'wechatAppId': wechatAppId,
    'wechatPartnerId': wechatPartnerId,
    'wechatPackageValue': wechatPackageValue,
    'wechatUniversalLink': wechatUniversalLink,
    'alipaySignAppId': alipaySignAppId,
    'timeoutMs': timeout.inMilliseconds,
  };
}

abstract interface class PaymentGateway {
  Future<PaymentResult> pay(PaymentRequest request);

  Future<bool> isAvailable(PaymentChannel channel);
}

final class UnsupportedPaymentGateway implements PaymentGateway {
  const UnsupportedPaymentGateway();

  @override
  Future<bool> isAvailable(PaymentChannel channel) async => false;

  @override
  Future<PaymentResult> pay(PaymentRequest request) async {
    return PaymentResult(
      status: PaymentStatus.unsupported,
      orderId: request.orderId,
      message: 'Payment plugin is not configured.',
    );
  }
}

final class MethodChannelPaymentGateway implements PaymentGateway {
  MethodChannelPaymentGateway({
    this.config = const PaymentGatewayConfig(),
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel(furballPaymentMethodChannel);

  final PaymentGatewayConfig config;
  final MethodChannel _channel;

  @override
  Future<bool> isAvailable(PaymentChannel channel) async {
    if (channel == PaymentChannel.unknown) return false;
    try {
      final available = await _channel.invokeMethod<bool>(
        'isAvailable',
        <String, Object?>{'channel': channel.name, 'config': config.toJson()},
      );
      return available ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<PaymentResult> pay(PaymentRequest request) async {
    if (request.channel == PaymentChannel.unknown) {
      return PaymentResult(
        status: PaymentStatus.unsupported,
        orderId: request.orderId,
        message: 'Unsupported payment channel.',
      );
    }
    try {
      final payload = await _channel
          .invokeMapMethod<String, Object?>('pay', <String, Object?>{
            'request': request.toJson(),
            'config': config.toJson(),
          })
          .timeout(config.timeout);
      if (payload == null) {
        return PaymentResult(
          status: PaymentStatus.failed,
          orderId: request.orderId,
          message: 'Payment returned an empty result.',
        );
      }
      final result = PaymentResult.fromJson(payload);
      return result.orderId == null
          ? PaymentResult(
              status: result.status,
              orderId: request.orderId,
              message: result.message,
              extra: result.extra,
            )
          : result;
    } on TimeoutException {
      return PaymentResult(
        status: PaymentStatus.timeout,
        orderId: request.orderId,
        message: 'Payment timed out.',
      );
    } on MissingPluginException {
      return PaymentResult(
        status: PaymentStatus.unsupported,
        orderId: request.orderId,
        message: 'Payment plugin is not registered.',
      );
    } on PlatformException catch (error) {
      return PaymentResult(
        status: PaymentStatus.fromValue(error.code),
        orderId: request.orderId,
        message: error.message ?? error.code,
        extra: <String, Object?>{
          'code': error.code,
          if (error.details != null) 'details': error.details,
        },
      );
    } on Object catch (error) {
      return PaymentResult(
        status: PaymentStatus.failed,
        orderId: request.orderId,
        message: error.toString(),
      );
    }
  }
}
