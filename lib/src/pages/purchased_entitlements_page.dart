// 「已购权益」页（我的 → 已购权益，2026-11-19 改成真实接口）。
//
// 数据：`GET /furball_home/orders/purchases/summary`（服务端 order_rpc 只读聚合）。
// 四段内容与今天的商品口径一一对应：
//   * 小屋全开通：账号级，软装整套是否解锁（2026-10-22 口径：一次开通，全部宠物通用）；
//   * 设备操作：账号级，设备操作包是否解锁；
//   * 云回看：按设备逐台列（天数 + 到期），没有生效套餐时显示「未开通」。
//
// 纪律：权益**以服务端台账为准**。这一页只读、不记账、不做乐观更新；接口失败就显示
// 「加载失败 + 重试」，绝不拿空汇总顶替（那会让用户以为自己的付费权益丢了）。
// 「恢复购买」按钮已按 2026-11-19 口径移除：这一页不再承担 App Store 恢复，
// 权益在换设备登录后由服务端台账自动同步。
// 2026-11-23：底部那句「换设备登录后会自动恢复」与「联系客服」按钮也一并下线
// （用户口径：「先去掉…然后继续去掉底部的联系客服的按钮」）——页面只留权益内容本身，
// 不再用一句常驻文案解释同步机制，也不再提供客服入口（客服入口仍在「我的 → 帮助与反馈」）。
//
// 2026-11-19 视觉（方案 A「暖阳权益卡」）：
//   * 顶部先回答「几项生效」，不再让 13 行「未解锁」占满第一屏；
//   * 云回看单独成卡（多设备时补紧凑行，一台都不少）；
//
// 2026-11-19 用户口径（逐字）：「已购权益页面出现错误码，而且布局比较奇怪没有权益的
// 时候，应该是页面的空提示，联系客服放在底部即可」——三处一起改：
//   * 失败态只说人话，**不再把 HTTP 状态 / 业务码（如 `HTTP 503 · UPSTREAM_UNAVAILABLE`）
//     抛给用户**；原始原因由 Provider 写进 appLog，联调与客服仍能定位；
//   * 空态不再走「暖阳卡下面一张小空卡」，改成**整页空提示**（`MaoqiuOrbEmptyState`，
//     与「我的订单 / 我的资产」同一套：毛小球 + 一句结论），在可用高度里上下居中；
//   * 空态 / 失败态共用一套骨架：状态内容居中，说明小字 + 「联系客服」贴底，
//     不再让按钮浮在内容中间、下面留半屏空白。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/pet_commerce_providers.dart';
import '../app/providers/purchase_summary_providers.dart';
import '../commerce/pet_commerce_messages.dart';
import '../commerce/purchase_summary.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_dialog_action.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/profile_back_button.dart';
import 'purchased_entitlements_widgets.dart';

/// 权益卡「即将到期」的判定窗口（自然日）。
const int _expiringSoonDays = 7;

/// 打开「已购权益」页。
Future<void> openPurchasedEntitlementsPage(BuildContext context) {
  return Navigator.of(context).push<void>(
    petSlideRoute<void>(pageBuilder: (_) => const PurchasedEntitlementsPage()),
  );
}

/// 已购权益页。
class PurchasedEntitlementsPage extends ConsumerStatefulWidget {
  const PurchasedEntitlementsPage({
    super.key,
    this.onBack,
    this.embedded = false,
  });

  /// 页内二级面（「我的」→「已购权益」）模式下的返回：交还给「我的」页的
  /// surface 栈。为 null 时按独立整页路由处理（`Navigator.pop`）。
  final VoidCallback? onBack;

  /// 是否作为「我的」页的**页内二级面**渲染：为真时不铺自己的页底（页底由所在页面
  /// 统一提供），打开/返回走页内 surface 转场，与「我的订单」同一套。
  final bool embedded;

  @override
  ConsumerState<PurchasedEntitlementsPage> createState() =>
      _PurchasedEntitlementsPageState();
}

class _PurchasedEntitlementsPageState
    extends ConsumerState<PurchasedEntitlementsPage> {
  @override
  void initState() {
    super.initState();
    // `order_manage.entitlements_view`：已购权益页曝光（生效项数 + 临期数）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _trackEntitlementsView();
    });
  }

  void _trackEntitlementsView() {
    final summary = ref.read(purchaseSummaryProvider).value;
    final now = DateTime.now();
    final expiringCount = summary == null
        ? 0
        : <DateTime?>[
            for (final device in summary.cloudDevices) device.expiresAt,
          ].where((expiresAt) {
            final days = _remainingDays(expiresAt, now);
            return days != null && days >= 0 && days <= _expiringSoonDays;
          }).length;
    final data = summary ?? PurchaseSummary.empty;
    final count = data.cloudDevices.length;
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.entitlementsView,
          etype: AnalyticsEtype.page,
          pageId: AnalyticsPageId.orderEntitlements,
          params: <String, Object?>{
            'count': count,
            'expiringCount': expiringCount,
          },
        );
  }

  void _back() {
    final onBack = widget.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petCommerceMessagesProvider);
    final summary = ref.watch(purchaseSummaryProvider);
    return Scaffold(
      key: const ValueKey('purchased-entitlements-page'),
      backgroundColor: Colors.transparent,
      // 页内二级面不铺自己的页底：页底就是「我的」页那一张（与「我的订单」
      // 一致），转场时背景不动、只有内容滑入。
      body: Stack(
        children: <Widget>[
          if (!widget.embedded)
            const Positioned.fill(child: PetAppBackground()),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  // 全 App 统一页头：标题中心固定落在安全区 + 38dp。
                  height: PetSizes.pageHeaderHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSizes.pageGutter,
                    ),
                    child: Row(
                      children: <Widget>[
                        ProfileBackButton(
                          onPressed: _back,
                          semanticLabel: messages.purchasedTitle,
                        ),
                        const SizedBox(width: PetSpacing.s2),
                        Expanded(
                          child: Text(
                            messages.purchasedTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.pageTitle,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: PetSpacing.s2),
                        const SizedBox(width: PetSizes.touchTarget),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: summary.when(
                    // 首帧拉取：内容区正中的一张加载卡，不整页白屏。
                    loading: () => _buildLoading(messages),
                    // 失败：只说人话 + 重试，绝不降级成「还没有已购内容」——那是在骗用户。
                    error: (error, _) => _buildError(context, ref, messages),
                    data: (data) => _buildContent(context, messages, data),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 首帧拉取：内容区正中的一张加载卡，不整页白屏。
  Widget _buildLoading(PetCommerceMessageCatalog messages) {
    return Center(
      key: const ValueKey('purchased-loading'),
      child: PurchasedCardSurface(
        padding: PurchasedEntitlementsStyle.statusCardPadding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: PurchasedEntitlementsStyle.statusSpinnerSize,
              height: PurchasedEntitlementsStyle.statusSpinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: PurchasedEntitlementsStyle.statusSpinnerStroke,
                color: PetColors.coral,
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Text(
              messages.purchasedLoading,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 加载失败态：一句人话 + 重试按钮。
  ///
  /// 2026-11-19 用户口径（逐字）：「已购权益页面出现错误码」——这里**不再把
  /// `HTTP 503 · UPSTREAM_UNAVAILABLE` 这类状态码 / 业务码摆到界面上**，只留
  /// 「加载失败，请稍后重试」；原始原因由 `purchaseSummaryProvider` 写进 appLog，
  /// 联调与客服定位仍然有据可查。
  Widget _buildError(
    BuildContext context,
    WidgetRef ref,
    PetCommerceMessageCatalog messages,
  ) {
    return _buildStatusPage(
      // 白卡左右留页边距；整块在可用高度里上下居中。
      padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
      PurchasedCardSurface(
        key: const ValueKey('purchased-error'),
        padding: PurchasedEntitlementsStyle.statusCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              messages.purchasedLoadFailed,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            FurballDialogAction(
              key: const ValueKey('purchased-retry'),
              label: messages.purchasedRetry,
              // 重新拉一次：invalidate 会让 FutureProvider 重新发请求，
              // 页面自动回到 loading → data/error。
              onTap: () => ref.invalidate(purchaseSummaryProvider),
            ),
          ],
        ),
      ),
    );
  }

  /// 空态 / 失败态共用的页面骨架：状态内容在可用高度里上下居中。
  ///
  /// 2026-11-23 用户口径（逐字）：「已购权益页面…底部会显示换设备登录后自动恢复，先去掉…
  /// 然后继续去掉底部的联系客服的按钮」——原先贴底的「说明小字 + 联系客服」整块已下线，
  /// 这里只剩居中内容本身。
  Widget _buildStatusPage(
    Widget content, {
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Center(
            child: Padding(padding: padding, child: content),
          ),
        ),
      ],
    );
  }

  /// 成功态：凭证卡 + 我的权益（云回看）。
  Widget _buildContent(
    BuildContext context,
    PetCommerceMessageCatalog messages,
    PurchaseSummary summary,
  ) {
    // 什么都没买：整页空提示（毛小球 + 一句结论，与「我的订单 / 我的资产」同一套），
    // 不在「0 项生效」的凭证卡下面再摊一张空卡——那读不出「这一页是空的」。
    if (summary.isEmpty) {
      return _buildStatusPage(
        MaoqiuOrbEmptyState(
          message: messages.purchasedEmpty,
          keyPrefix: 'purchased',
        ),
      );
    }

    final now = DateTime.now();
    final cloudEntries = <PurchasedCloudEntry>[
      for (final device in summary.cloudDevices)
        PurchasedCloudEntry(
          deviceName: device.displayName.isNotEmpty
              ? device.displayName
              : messages.purchasedDeviceFallback,
          playbackDays: device.playbackDays,
          expiresLabel: _formatDateOrNull(device.expiresAt),
          remainingDays: _remainingDays(device.expiresAt, now),
        ),
    ];
    final hasCloud = cloudEntries.isNotEmpty;
    final activeCount = hasCloud ? 1 : 0;
    final heroCloudDays = _minRemainingDays(cloudEntries);
    final heroSubtitle = messages.purchasedHeroSubtitle(
      hasCloud: hasCloud,
      cloudDays: heroCloudDays,
    );
    final chips = <PurchasedHeroChipData>[
      PurchasedHeroChipData(
        label: messages.purchasedCloudChip(active: hasCloud),
        active: hasCloud,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        PetSizes.pageGutter,
        PetSpacing.s4,
        PetSizes.pageGutter,
        PetSpacing.s6,
      ),
      children: <Widget>[
        PurchasedEntitlementsHero(
          key: const ValueKey('purchased-overview'),
          messages: messages,
          activeCount: activeCount,
          subtitle: heroSubtitle,
          chips: chips,
        ),
        const SizedBox(height: PurchasedEntitlementsStyle.sectionGap),
        PurchasedSectionHeader(messages: messages),
        const SizedBox(height: PetSpacing.s2),
        PurchasedCloudCard(
          key: const ValueKey('purchased-cloud'),
          entries: cloudEntries,
          messages: messages,
        ),
      ],
    );
  }

  /// 云回看里离到期最近的一台，给顶部凭证卡的副行用；全都没到期日时返回 null。
  int? _minRemainingDays(List<PurchasedCloudEntry> entries) {
    int? result;
    for (final entry in entries) {
      final days = entry.remainingDays;
      if (days == null) continue;
      if (result == null || days < result) result = days;
    }
    return result;
  }

  /// 到期日：按本地时区显示到日（服务端下发的是 Unix 毫秒 UTC）。
  String? _formatDateOrNull(DateTime? value) {
    if (value == null) return null;
    final local = value.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  /// 剩余自然日：按本地日历日相减，避免 12-18 当天因时刻差显示成 28 天。
  int? _remainingDays(DateTime? value, DateTime now) {
    if (value == null) return null;
    final local = value.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(local.year, local.month, local.day);
    return expiry.difference(today).inDays;
  }
}
