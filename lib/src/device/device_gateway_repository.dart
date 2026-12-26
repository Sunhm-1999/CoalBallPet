/// 设备主动下行仓库：立即喂食直连 device-gateway 下发 `ManualFeed`。
///
/// 与 [DeviceControlRepository] 的 `/furball_home/devices/items/{deviceId}/commands`
/// 不同，本仓库不经过 `device_rpc` 命令队列，也不使用幂等键：
///
/// 1. 用设备身份换取设备 accessToken（按账号 + 设备缓存到过期前）；
/// 2. `setThing(FuncName=ManualFeed, Body={"Portion": n})` 并同步等待设备回复，
///    `Code=0` 表示设备已受理本次出粮。
///
/// 生产装配走 [RemoteDeviceGatewayRepository]；测试与显式 preview 使用
/// [PreviewDeviceGatewayRepository]。
library;

import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_gateway_api.dart';
import 'device_repository.dart';

/// 立即喂食的设备回复。
final class ManualFeedReceipt {
  const ManualFeedReceipt({
    required this.license,
    required this.portion,
    required this.operatedAt,
    this.seqId,
  });

  final String license;
  final int portion;
  final DateTime operatedAt;

  /// 本次下行使用的 `SeqId`，供日志/联调核对。
  final String? seqId;
}

/// 设备主动下行能力（当前只有立即喂食）。
abstract interface class DeviceGatewayRepository {
  /// 立即喂食：向 [license] 对应喂食器下发 [portion] 份并等待设备回复。
  ///
  /// 调用方负责保证 [userId]/[companyId]/[productId]/[license] 来自真实设备；
  /// 入参缺失时按参数错误失败，不做本地假装成功。
  Future<DeviceResult<ManualFeedReceipt>> feedNow({
    required String userId,
    required String companyId,
    required String productId,
    required String license,
    required int portion,
    RequestCancellation? cancellation,
  });

  /// 清空本进程内缓存的设备 access token（退出登录 / 换绑时调用）。
  ///
  /// 只影响内存缓存，不发网络请求；预览实现为空操作。
  void clearSessionCache();
}

/// 生产实现：设备 token 缓存 + `setThing` 下行。
final class RemoteDeviceGatewayRepository implements DeviceGatewayRepository {
  RemoteDeviceGatewayRepository(
    this._api, {
    DateTime Function()? now,
    SecureUuidV7Generator? seqIdGenerator,
    this.timeoutMs = 10000,
    this.tokenSafetyWindow = const Duration(seconds: 60),
  }) : _now = now ?? DateTime.now,
       _seqIdGenerator = seqIdGenerator ?? SecureUuidV7Generator();

  /// 立即喂食的物模型指令名（《无摄像头宠物设备物模型文档》3.1）。
  static const manualFeedFuncName = 'ManualFeed';

  /// 立即喂食 Body 的份数字段（大小写敏感）。
  static const portionFieldName = 'Portion';

  static const minPortion = 1;
  static const maxPortion = 20;

  final DeviceGatewayApi _api;
  final DateTime Function() _now;
  final SecureUuidV7Generator _seqIdGenerator;

  /// 等待设备 `set_thing_reply` 的超时，同时约束 HTTP 读超时。
  final int timeoutMs;

  /// 缓存 token 的提前失效窗口，避免边界过期后仍被使用。
  final Duration tokenSafetyWindow;

  final Map<String, _CachedDeviceToken> _tokens =
      <String, _CachedDeviceToken>{};
  final Map<String, Future<DeviceAccessToken>> _pendingTokens =
      <String, Future<DeviceAccessToken>>{};

  @override
  void clearSessionCache() {
    _tokens.clear();
    _pendingTokens.clear();
  }

  @override
  Future<DeviceResult<ManualFeedReceipt>> feedNow({
    required String userId,
    required String companyId,
    required String productId,
    required String license,
    required int portion,
    RequestCancellation? cancellation,
  }) async {
    final trimmedUserId = userId.trim();
    final trimmedCompanyId = companyId.trim();
    final trimmedProductId = productId.trim();
    final trimmedLicense = license.trim();
    if (trimmedUserId.isEmpty ||
        trimmedCompanyId.isEmpty ||
        trimmedProductId.isEmpty ||
        trimmedLicense.isEmpty) {
      return const DeviceFailed<ManualFeedReceipt>(
        DeviceFailure(kind: DeviceFailureKind.validation),
      );
    }
    if (portion < minPortion || portion > maxPortion) {
      return const DeviceFailed<ManualFeedReceipt>(
        DeviceFailure(kind: DeviceFailureKind.validation),
      );
    }
    if (cancellation?.isCancelled ?? false) {
      return const DeviceFailed<ManualFeedReceipt>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }

    final tokenResult = await runDeviceRequest(
      () => _deviceAccessToken(
        userId: trimmedUserId,
        companyId: trimmedCompanyId,
        productId: trimmedProductId,
        license: trimmedLicense,
        cancellation: cancellation,
      ),
    );
    final String token;
    switch (tokenResult) {
      case DeviceSucceeded<String>(:final value):
        token = value;
      case DeviceFailed<String>(:final failure):
        return DeviceFailed<ManualFeedReceipt>(failure);
    }

    final replyResult = await runDeviceRequest(
      () => _api.setThing(
        deviceAccessToken: token,
        companyId: trimmedCompanyId,
        productId: trimmedProductId,
        license: trimmedLicense,
        seqId: _seqIdGenerator.generate(),
        funcName: manualFeedFuncName,
        data: <String, Object?>{portionFieldName: portion},
        timeoutMs: timeoutMs,
        cancellation: cancellation,
        // 设备回复可能等到 timeoutMs 才返回，HTTP 读超时必须更宽，
        // 否则客户端会先于设备回执超时，把成功下行误判为失败。
        timeout: Duration(milliseconds: timeoutMs) + const Duration(seconds: 2),
      ),
    );
    return switch (replyResult) {
      DeviceFailed<DeviceSetThingReply>(:final failure) =>
        DeviceFailed<ManualFeedReceipt>(failure),
      DeviceSucceeded<DeviceSetThingReply>(:final value) =>
        value.accepted
            ? DeviceSucceeded<ManualFeedReceipt>(
                ManualFeedReceipt(
                  license: trimmedLicense,
                  portion: portion,
                  operatedAt: _now(),
                  seqId: value.seqId,
                ),
              )
            : DeviceFailed<ManualFeedReceipt>(
                DeviceFailure(
                  kind: DeviceFailureKind.deviceRejected,
                  serverCode: '${value.code}',
                  cause: value.errorMessage,
                ),
              ),
    };
  }

  /// 取出账号 + 设备维度的设备 accessToken；过期或缺失时重新换取。
  ///
  /// 同一身份并发调用共享一次换取请求，避免连点时重复申请 token。
  Future<String> _deviceAccessToken({
    required String userId,
    required String companyId,
    required String productId,
    required String license,
    RequestCancellation? cancellation,
  }) async {
    final cacheKey = '$userId|$companyId|$productId|$license';
    final cached = _tokens[cacheKey];
    if (cached != null && _now().isBefore(cached.validUntil)) {
      return cached.accessToken;
    }
    final pending = _pendingTokens[cacheKey];
    if (pending != null) {
      return (await pending).accessToken;
    }
    final request = _api.issueDeviceAccessToken(
      userId: userId,
      companyId: companyId,
      productId: productId,
      license: license,
      cancellation: cancellation,
    );
    _pendingTokens[cacheKey] = request;
    try {
      final token = await request;
      final validUntil = _now()
          .add(Duration(seconds: token.expiresInSeconds))
          .subtract(tokenSafetyWindow);
      if (validUntil.isAfter(_now())) {
        _tokens[cacheKey] = _CachedDeviceToken(
          accessToken: token.accessToken,
          validUntil: validUntil,
        );
      } else {
        _tokens.remove(cacheKey);
      }
      return token.accessToken;
    } finally {
      _pendingTokens.remove(cacheKey);
    }
  }
}

final class _CachedDeviceToken {
  const _CachedDeviceToken({
    required this.accessToken,
    required this.validUntil,
  });

  final String accessToken;
  final DateTime validUntil;
}

/// 一次立即喂食下行的入参记录，供测试与预览断言。
final class ManualFeedCall {
  const ManualFeedCall({
    required this.userId,
    required this.companyId,
    required this.productId,
    required this.license,
    required this.portion,
  });

  final String userId;
  final String companyId;
  final String productId;
  final String license;
  final int portion;
}

/// 预览/测试实现：记录调用并按注入结果返回，不发起真实请求。
final class PreviewDeviceGatewayRepository implements DeviceGatewayRepository {
  PreviewDeviceGatewayRepository({this.operatedAt, this.failure});

  /// 受理时刻；为空时取当前时间（测试可注入固定值）。
  final DateTime? operatedAt;

  /// 非空时固定返回该失败，用于测试失败文案。
  final DeviceFailure? failure;

  /// 已下发的立即喂食记录（追加顺序）。
  final List<ManualFeedCall> feedCalls = <ManualFeedCall>[];

  @override
  void clearSessionCache() {}

  @override
  Future<DeviceResult<ManualFeedReceipt>> feedNow({
    required String userId,
    required String companyId,
    required String productId,
    required String license,
    required int portion,
    RequestCancellation? cancellation,
  }) async {
    feedCalls.add(
      ManualFeedCall(
        userId: userId,
        companyId: companyId,
        productId: productId,
        license: license,
        portion: portion,
      ),
    );
    final injected = failure;
    if (injected != null) return DeviceFailed<ManualFeedReceipt>(injected);
    return DeviceSucceeded<ManualFeedReceipt>(
      ManualFeedReceipt(
        license: license,
        portion: portion,
        operatedAt: operatedAt ?? DateTime.now().toUtc(),
        seqId: 'preview-seq-${feedCalls.length}',
      ),
    );
  }
}
