// 喂养统计数据源（统计接口：`GET .../feeding_records/stats`）。
//
// 契约见 `codex/api/service_gateway_api.md` 8.25.4 与
// `codex_log/喂食记录统计接口需求提示词.md`：
//
//   GET /furball_home/devices/items/{license}/feeding_records/stats?range=7d|30d
//
// 服务端口径：自然日按服务端统一业务时区切分（与 `/feeding_records/summary`
// 同一套）；`days` 正好是窗口天数（7 / 30，没有数据的那天补 0）；聚合字段由
// 服务端给，客户端不再二次累加；`remainingGrams` 缺省表示设备当天没有余粮上报，
// 上报 0 g 会返回 0。
//
// 页面只消费本仓库结果，不直接拼 HTTP。2026-11-19 后端统计接口上线后，原先的
// `MockFeedingStatsRepository`（按 license + 日期生成的演示数据）已整体下线，
// 生产链路在 `main.dart` 装配 [RemoteFeedingStatsRepository]。

import '../network/api_transport_types.dart';
import 'device_failure_mapper.dart';
import 'device_repository.dart';
import 'feeding_stats.dart';
import 'feeding_stats_api.dart';

abstract interface class FeedingStatsRepository {
  /// 读取一个统计窗口的完整报告。
  Future<DeviceResult<FeedingStatsReport>> getReport({
    required String license,
    required FeedingStatsRange range,
    RequestCancellation? cancellation,
  });
}

final class RemoteFeedingStatsRepository implements FeedingStatsRepository {
  const RemoteFeedingStatsRepository(this._api);

  final FeedingStatsApi _api;

  @override
  Future<DeviceResult<FeedingStatsReport>> getReport({
    required String license,
    required FeedingStatsRange range,
    RequestCancellation? cancellation,
  }) => runDeviceRequest(() async {
    return (await _api.getReport(
      license: license,
      range: range,
      cancellation: cancellation,
    )).toDomain();
  });
}
