/// 「我的 → 已购权益」汇总（`GET /furball_home/orders/purchases/summary`，2026-11-19）。
///
/// 服务端把台账折成一份只读视图，客户端**只展示、不记账**：
///
///	云回看        按设备逐台列：天数 + 到期时间
///
/// 契约真源：`codex/api/service_gateway_api.md` 与
/// `D:/goProjectCNB/furball_home_server/docs/purchase_summary_api.md`。
/// 字段全部可选：服务端没下发某个 key ⇒ 按「没有这份权益」处理，不抛错
/// （老服务端 / 灰度期不至于让整页加载失败）。
library;

import '../network/json_reader.dart';

/// 一台设备当前的云回看权益。
final class PurchaseSummaryCloudDevice {
  const PurchaseSummaryCloudDevice({
    required this.deviceId,
    this.deviceName = '',
    this.license = '',
    this.playbackDays = 0,
    this.expiresAt,
  });

  /// 设备关系 ID（`user_devices.device_id`，规范小写 UUID v7 文本）。
  final String deviceId;

  /// 用户给这台设备起的名字；没起名时为空串（界面退回 license）。
  final String deviceName;

  /// 物理设备 license（名字为空时的兜底展示）。
  final String license;

  /// 这份套餐授予的云回看天数；服务端读不到快照时为 0（界面只显示到期日）。
  final int playbackDays;

  /// 到期时刻（UTC）；服务端没给时为 null。
  final DateTime? expiresAt;

  /// 界面上这台设备的展示名：优先用户起的名字，其次 license，最后兜底空串
  /// （由文案层决定用「设备」占位）。
  String get displayName => deviceName.isNotEmpty ? deviceName : license;

  factory PurchaseSummaryCloudDevice.fromJson(Map<String, Object?> json) {
    final reader = JsonReader(json);
    return PurchaseSummaryCloudDevice(
      deviceId: reader.optionalString('deviceId') ?? '',
      deviceName: reader.optionalString('deviceName') ?? '',
      license: reader.optionalString('license') ?? '',
      playbackDays: reader.optionalInt('playbackDays') ?? 0,
      expiresAt: _optionalUnixMillisecondsUtc(reader.source['expiresAt']),
    );
  }
}

/// 「已购权益」页的一份汇总。
final class PurchaseSummary {
  const PurchaseSummary({
    this.cloudDevices = const <PurchaseSummaryCloudDevice>[],
  });

  /// 空汇总（未登录 / 接口没返回数据 / 什么都没买）。
  static const PurchaseSummary empty = PurchaseSummary();

  /// 当前生效的云回看设备（同一台设备只会出现一次）。
  final List<PurchaseSummaryCloudDevice> cloudDevices;

  /// 有没有任何已购内容（决定要不要显示空态）。
  ///
  /// 只影响「整页是不是空的」：云回看看有没有生效权益。
  bool get isEmpty => cloudDevices.isEmpty;

  /// 兼容服务端把载荷包在 `data` 里的网关习惯（其余接口同一形状）。
  factory PurchaseSummary.fromJson(Map<String, Object?> json) {
    final data = json['data'];
    final source = data is Map
        ? data.map((key, value) => MapEntry(key.toString(), value))
        : json;
    final reader = JsonReader(source);
    final cloud = reader.optionalObject('cloud');
    return PurchaseSummary(
      cloudDevices: List<PurchaseSummaryCloudDevice>.unmodifiable(
        JsonReader(
          cloud ?? const <String, Object?>{},
        ).objectList('devices').map(PurchaseSummaryCloudDevice.fromJson),
      ),
    );
  }
}

/// 读 `expiresAt`（Unix 毫秒）。
///
/// 服务端在 Struct 里下发的是 JSON number，但网关一旦改成 int64 字段就会变成十进制字符串；
/// 两种都收，读不出来按 null（界面只显示「已开通」，不编一个到期日）。
DateTime? _optionalUnixMillisecondsUtc(Object? value) {
  final milliseconds = switch (value) {
    final int value => value,
    final num value => value.toInt(),
    final String value => int.tryParse(value),
    _ => null,
  };
  if (milliseconds == null || milliseconds <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
