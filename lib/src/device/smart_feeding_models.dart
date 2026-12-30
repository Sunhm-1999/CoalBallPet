/// 智能喂食领域模型。
///
/// 契约（已实现）：`GET /coalballpet/devices/items/{license}/smart_feeding`
/// 与 `POST .../smart_feeding/enabled`。注意 protobuf 编码：
/// * `expiresAt` / `scheduledAt` 是 **int64 的十进制字符串**（毫秒）；
/// * `precheckLeadSeconds` / `portion` 是 int32（JSON number）；
/// * `weightGrams` 是 number，设备未上报时不返回；
/// * `lastExecution` 整块可能不出现（从未执行过），缺失不是错误。
library;

/// 一次智能喂食的执行结论（后端 `lastExecution.status`）。
enum SmartFeedingExecutionStatus {
  /// 设备按计划出粮。
  executed,

  /// 计划被前置检查拦下（碗满 / 设备拒绝 / 没收到设备结果）。
  skipped,

  /// 下发或设备执行失败。
  failed,

  /// 后端下发了未知枚举名：按「结果未知」展示，不猜成成功。
  unknown,
}

/// 服务端枚举名 -> 领域枚举。
///
/// 契约取值是 `EXECUTED` / `SKIPPED` / `FAILED` / `UNKNOWN`；这里按「包含关键字」
/// 归一化，兼顾网关未来可能带上的 `SMART_FEEDING_*` 前缀，同时保证未知值落
/// [SmartFeedingExecutionStatus.unknown]（绝不当成功）。
SmartFeedingExecutionStatus smartFeedingExecutionStatusFromApi(String raw) {
  final value = raw.trim().toUpperCase();
  if (value.contains('EXECUTED') || value.contains('SUCCEEDED')) {
    return SmartFeedingExecutionStatus.executed;
  }
  if (value.contains('SKIPPED')) return SmartFeedingExecutionStatus.skipped;
  if (value.contains('FAILED')) return SmartFeedingExecutionStatus.failed;
  return SmartFeedingExecutionStatus.unknown;
}

/// 最近一次智能喂食执行。
final class SmartFeedingLastExecution {
  const SmartFeedingLastExecution({
    required this.executionId,
    required this.status,
    required this.reason,
    required this.planName,
    required this.scheduledAt,
    required this.portion,
    required this.weightGrams,
  });

  /// 执行流水号；服务端未下发时为空串。
  final String executionId;

  final SmartFeedingExecutionStatus status;

  /// 稳定机器码（`BOWL_FULL` / `DEVICE_REJECTED` / `NO_RESULT` 等）。
  /// 空串表示服务端未下发原因。
  final String reason;

  /// 计划名（如「早餐」）；空串表示该次执行没有关联计划。
  final String planName;

  /// 计划执行时刻（UTC）；服务端未下发时为 null。
  final DateTime? scheduledAt;

  /// 计划份数。
  final int portion;

  /// 设备回传的实际出粮克数；未上报时为 null（不得反推后当真实值）。
  final double? weightGrams;
}

/// 智能喂食设备状态（`GET .../smart_feeding`）。
///
/// [deviceSupported] 为 false 是**正常响应**（不是喂食器，或该机型不支持），
/// 页面据此不展示入口；[entitled] 为 false 表示未开通或已到期，两者用
/// [expiresAt] 是否已经过去区分（见 [expiredAt]）。
final class SmartFeedingStatus {
  const SmartFeedingStatus({
    required this.license,
    required this.deviceSupported,
    required this.entitled,
    required this.enabled,
    required this.userEnabled,
    required this.packageCode,
    required this.packageName,
    required this.expiresAt,
    required this.precheckLeadSeconds,
    required this.configSynced,
    required this.configVersion,
    required this.cameraAvailable,
    required this.lastExecution,
  });

  /// 回显的设备物理标识。
  final String license;

  /// 设备是否支持智能喂食（false = 不是喂食器或该机型不支持，正常响应）。
  final bool deviceSupported;

  /// 当前账号是否已开通且未到期。
  final bool entitled;

  /// 实际生效开关（用户开关 + 设备能力 + 权益的合成结果）。
  final bool enabled;

  /// 用户开关意图：页面开关展示它，避免把「权益到期导致实际未生效」画成用户关掉了。
  final bool userEnabled;

  /// 套餐码（如 `cash-smart-feeding-month`）；未开通时为空串。
  final String packageCode;

  /// 套餐展示名（如「智能喂食 · 月卡」）；未开通时为空串。
  final String packageName;

  /// 权益到期时刻（UTC）；未开通 / 服务端未下发时为 null。
  final DateTime? expiresAt;

  /// 喂食前预检提前量（秒）：设备按它在计划时刻之前检查碗内余粮。
  final int precheckLeadSeconds;

  /// 配置是否已同步到设备；false 时界面提示「设备联网后自动生效」。
  final bool configSynced;

  /// 设备侧配置版本号（十进制字符串）；未下发时为空串。
  final String configVersion;

  /// 设备摄像头是否可用（当前卡片不依赖它，保留给后续「喂食看播」入口）。
  final bool cameraAvailable;

  /// 最近一次执行；从未执行过时为 null。
  final SmartFeedingLastExecution? lastExecution;

  /// 是否可操作开关：设备支持且权益生效。
  bool get canToggle => deviceSupported && entitled;

  /// 是否已到期：未开通 + 有到期时刻且已经过去了。
  ///
  /// 后端只给 `entitled`，不区分「从未开通」与「到期」；用 `expiresAt` 区分，
  /// 缺失（null）时按「未开通」处理，不凭空判成到期。
  bool expiredAt(DateTime now) {
    if (entitled) return false;
    final at = expiresAt;
    return at != null && !at.isAfter(now);
  }

  /// 开关切换成功后的合并：只覆盖后端在开关接口里回显的四个字段。
  SmartFeedingStatus copyWithToggleResult({
    required bool entitled,
    required bool enabled,
    required bool userEnabled,
    required String configVersion,
    required bool configSynced,
  }) {
    return SmartFeedingStatus(
      license: license,
      deviceSupported: deviceSupported,
      entitled: entitled,
      enabled: enabled,
      userEnabled: userEnabled,
      packageCode: packageCode,
      packageName: packageName,
      expiresAt: expiresAt,
      precheckLeadSeconds: precheckLeadSeconds,
      configSynced: configSynced,
      configVersion: configVersion,
      cameraAvailable: cameraAvailable,
      lastExecution: lastExecution,
    );
  }
}

/// 开关接口（`POST .../smart_feeding/enabled`）的返回结果。
final class SmartFeedingToggleResult {
  const SmartFeedingToggleResult({
    required this.entitled,
    required this.enabled,
    required this.userEnabled,
    required this.configVersion,
    required this.configSynced,
  });

  final bool entitled;
  final bool enabled;
  final bool userEnabled;
  final String configVersion;

  /// 配置是否已同步到设备；false 表示要等设备联网后自动生效。
  final bool configSynced;
}
