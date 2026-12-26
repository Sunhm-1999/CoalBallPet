// 出粮语音仓库：统一把接口异常收敛为 DeviceResult，页面只关心成功/失败。
//
// 单语音：保存即替换；不存在“新增第二个语音”的接口。

import 'dart:typed_data';

import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';
import 'feed_voice_api.dart';
import 'feed_voice_models.dart';

abstract interface class FeedVoiceRepository {
  Future<DeviceResult<FeedVoiceStatus>> getStatus({
    required String license,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<FeedVoiceStatus>> upload({
    required String license,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String idempotencyKey,
    required String source,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<FeedVoiceStatus>> clear({
    required String license,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  Future<DeviceResult<FeedVoiceStatus>> sync({
    required String license,
    RequestCancellation? cancellation,
  });
}

final class RemoteFeedVoiceRepository implements FeedVoiceRepository {
  const RemoteFeedVoiceRepository(this._api);

  final FeedVoiceApi _api;

  @override
  Future<DeviceResult<FeedVoiceStatus>> getStatus({
    required String license,
    RequestCancellation? cancellation,
  }) {
    return runDeviceRequest(
      () => _api.getStatus(license: license, cancellation: cancellation),
    );
  }

  @override
  Future<DeviceResult<FeedVoiceStatus>> upload({
    required String license,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String idempotencyKey,
    required String source,
    RequestCancellation? cancellation,
  }) {
    return runDeviceRequest(
      () => _api.upload(
        license: license,
        bytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
        idempotencyKey: idempotencyKey,
        source: source,
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<DeviceResult<FeedVoiceStatus>> clear({
    required String license,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) {
    return runDeviceRequest(
      () => _api.clear(
        license: license,
        idempotencyKey: idempotencyKey,
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<DeviceResult<FeedVoiceStatus>> sync({
    required String license,
    RequestCancellation? cancellation,
  }) {
    return runDeviceRequest(
      () => _api.sync(license: license, cancellation: cancellation),
    );
  }
}
