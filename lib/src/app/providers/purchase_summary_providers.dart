import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commerce/purchase_summary.dart';
import '../../commerce/purchase_summary_api.dart';
import '../../config/app_log.dart';
import '../../network/api_client.dart';
import 'infrastructure_providers.dart';
import 'navigation_providers.dart';

/// 「已购权益」汇总的 HTTP 客户端（复用全 App 唯一的已鉴权 ApiClient）。
final purchaseSummaryApiProvider = Provider<PurchaseSummaryApi>(
  (ref) => PurchaseSummaryApi(ref.watch(authenticatedApiClientProvider)),
);

/// 「已购权益」页的数据源。
///
/// 为什么用 `FutureProvider` 而不是手写 Notifier：这一页只有**一次只读请求**，
/// `AsyncValue` 已经把 loading / error / data 三态、以及 `ref.invalidate` 触发的
/// 「重试」表达完整；再包一层 Notifier 只是复制一份框架已有的状态机（AGENTS §13）。
///
/// 依赖 [homePetsProvider]：请求里带的是**客户端自己已有宠物**的 id（契约里的 `petIds`），
/// 宠物清单变化时自动重拉；清单为空时不带筛选，由服务端返回当前账号全部宠物。
/// 请求失败（含 404 / 401 / 断网）会以 error 态抛到页面，**不会被折成空汇总**。
///
/// **关闭 Riverpod 3 的自动重试**（`retry: null`）：3.x 默认会在失败后按 200ms→6.4s
/// 退避重试 10 次，而每一次重试都会把 `AsyncValue` 翻回 loading（`when` 的
/// `skipLoadingOnReload` 默认是 false）——在「网关还没部署这条路由」这种**确定性 404**
/// 上，页面表现就是一直转圈、用户既看不到失败也点不到重试。这里改为失败立即落到页面，
/// 由用户点「重试」显式再发起一次（与 `merchantServiceDetailProvider` 同一口径，
/// 那条也是踩过「网关未部署 → 图文区块长时间转圈」之后关掉的）。
///
/// 失败原因**不进界面**（2026-11-19 用户口径：这一页不再出现 `HTTP 503 ·
/// UPSTREAM_UNAVAILABLE` 这类错误码），只在这里写一行 appLog；页面统一显示
/// 「加载失败，请稍后重试」。
final purchaseSummaryProvider = FutureProvider.autoDispose<PurchaseSummary>((
  ref,
) async {
  final api = ref.watch(purchaseSummaryApiProvider);
  // select 的返回值必须是**值相等**的类型：这里拼成逗号分隔的字符串而不是 List。
  // List 没有值相等语义，每次选择器重算都会得到一个新实例，会让上游（首页宠物状态）
  // 每次任何刷新都触发一次无意义的重拉。
  final petIds = ref.watch(
    homePetsProvider.select(
      (pets) =>
          pets.map((pet) => pet.petId).where((id) => id.isNotEmpty).join(','),
    ),
  );
  try {
    return await api.fetchSummary(
      petIds: petIds.isEmpty ? const <String>[] : petIds.split(','),
    );
  } on ApiException catch (error, stackTrace) {
    // 冷路径（失败才走到这里），不需要 `appLogEnabled` 短路。
    appLog('[purchases] 已购权益汇总加载失败：$error');
    Error.throwWithStackTrace(error, stackTrace);
  }
}, retry: (retryCount, error) => null);
