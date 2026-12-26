/// 「我的 → 已购权益」汇总的 HTTP 客户端（`GET /furball_home/orders/purchases/summary`）。
///
/// 只做一件事：把客户端手里的宠物清单拼成查询参数，拉回一份 [PurchaseSummary]。
/// 失败（含 404 / 鉴权失效 / 网络断）一律抛 [ApiException]，由 Provider 层收敛成
/// 页面的「加载失败 + 重试」，**绝不吞掉后拿空汇总顶替** —— 那会让用户以为
/// 「我买的东西没了」，这是这个页面最不能出现的假象。
library;

import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'purchase_summary.dart';

/// 「已购权益」汇总 HTTP 客户端。
final class PurchaseSummaryApi {
  const PurchaseSummaryApi(this._client);

  /// 汇总路径（服务端 `order_rpc.Order_rpc/GetPurchaseSummary` 的 Gateway 映射）。
  static const String summaryPath = '/furball_home/orders/purchases/summary';

  final AuthenticatedApiClient _client;

  /// 拉当前账号的已购权益汇总。
  ///
  /// [petIds] 是客户端**自己已有宠物**的 id 列表：服务端按它取交集，页面就按这个顺序渲染；
  /// 空列表表示不筛选（服务端返回当前账号名下全部宠物）。逗号分隔是契约的一部分
  /// （见 `codex/api/service_gateway_api.md`），单个 id 也照样走这条路。
  Future<PurchaseSummary> fetchSummary({
    required List<String> petIds,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      summaryPath,
      query: petIds.isEmpty
          ? const <String, String>{}
          : <String, String>{'petIds': petIds.join(',')},
      cancellation: cancellation,
    );
    return PurchaseSummary.fromJson(response);
  }
}
