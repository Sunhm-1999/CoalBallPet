import '../network/api_client.dart';
import 'analytics_models.dart';

/// 埋点上报通道（接口形式，便于测试注入替身）。
abstract interface class AnalyticsEventUploader {
  Future<void> upload(AnalyticsEventReport report);
}

/// 埋点上报客户端：`POST /furball_home/public/analytics/events`。
///
/// 契约（服务端待实现）记在 `docs/后端接口契约修改.md`：请求体为
/// [AnalyticsEventReport.toJson]（一次触发一个 `triggerId`，`events` 数组里装
/// 该触发命中的所有事件）；成功要求 HTTP 200 + JSON 对象响应体（沿用
/// [ApiClient] 既有口径，客户端不解析响应内容）。
final class AnalyticsApi implements AnalyticsEventUploader {
  const AnalyticsApi(this._client);

  static const reportPath = '/furball_home/public/analytics/events';

  final ApiClient _client;

  @override
  Future<void> upload(AnalyticsEventReport report) async {
    await _client.postJson(reportPath, report.toJson());
  }
}
