import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/merchant_providers.dart';
import '../device/device_messages.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/map_navigation_picker.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/store_phone_call.dart';
import 'care_common.dart';
import 'merchant_common.dart';
import 'merchant_reviews_page.dart';
import 'merchant_service_page.dart';
import 'merchant_time_page.dart';

import '../theme/pet_typography.dart';

/// 门店详情（契约 §3.3 / §4.2）：封面 + 门店资料 + 服务套餐 + 评价摘要。
///
/// 版式参考大众点评 / 美团的门店页（用户口径 2026-11-06 附参考图）：顶部大图 +
/// **与封面分开、间隔 10dp 的门店资料白卡**，卡内自上而下是
/// 「门店头像 + 店名 → 评分徽标 / 星级 / 评价数 / 起价 · 类目 → 营业状态 · 营业时间 ·
/// 门店标签 → 地址 / 距离 + 右侧导航、电话两枚带文字的圆形动作」；字段缺失时整块
/// 不画，不占空行。门店头像（`avatarUrl`）与宣传相册（`albumUrls`）都来自商家端
/// 「门店设置」，头像为空不占位、相册为空整块不渲染。公告之后是门店宣传相册
/// （3 列方图，点击看大图），再往下才是服务套餐。
///
/// 数据精简口径：门店表不一定填满（没有评分、没有标签、没有公告、没有服务都是常态），
/// 每一块都按字段存在与否单独出现，不占一张空卡；服务卡不再重复服务详情页里已经
/// 有的「服务说明」，避免同一段话在一屏里出现两次。
///
/// 流程拆成「门店服务 → 选择时间 → 提交预约 → 预约详情」：本页只选服务，底部「选时间」
/// 进选择时间页；日期 / 时段请求与失败态都在那一页，门店详情不再被时段拖成整页降级
/// （§38）。2026-11-17 起没有价格与支付：本页不展示任何金额。
class MerchantStorePage extends ConsumerStatefulWidget {
  const MerchantStorePage({
    required this.request,
    this.fallbackStore,
    super.key,
  });

  /// 门店 ID + 可选定位（GCJ-02，用于让服务端算距离）。
  final MerchantStoreRequest request;

  /// 列表已拿到的摘要：详情还在路上时先把它画出来，避免整页空白跳版。
  final MerchantStore? fallbackStore;

  @override
  ConsumerState<MerchantStorePage> createState() => _MerchantStorePageState();
}

class _MerchantStorePageState extends ConsumerState<MerchantStorePage> {
  String? _selectedServiceId;

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final detailAsync = ref.watch(merchantStoreDetailProvider(widget.request));
    final detail = detailAsync.value;
    final store = detail?.store ?? widget.fallbackStore;
    if (detail == null && store == null) {
      return CarePageScaffold(
        title: messages.storeTitle,
        child: detailAsync.hasError
            ? MerchantFailureView(
                message: _failureMessage(detailAsync.error, messages),
                messages: messages,
                // 契约 §2：门店不存在 / 已下线 → 回列表并提示，不给「重试」。
                actionLabel:
                    merchantFailureKindOf(detailAsync.error!) ==
                        MerchantFailureKind.storeNotFound
                    ? messages.backToStores
                    : null,
                onRetry: () =>
                    merchantFailureKindOf(detailAsync.error!) ==
                        MerchantFailureKind.storeNotFound
                    ? Navigator.of(context).maybePop()
                    : ref.invalidate(
                        merchantStoreDetailProvider(widget.request),
                      ),
              )
            : const MerchantLoading(),
      );
    }
    final services = detail?.services ?? const <MerchantService>[];
    final selectedService = _selectedService(services);
    final canBook = store!.openStatus.acceptsBooking;
    return CarePageScaffold(
      title: messages.storeTitle,
      padding: EdgeInsets.zero,
      bottomBar: CareBottomBar(
        label: messages.selectedServiceLabel,
        value: !canBook
            ? messages.storeClosedNow
            : selectedService == null
            ? messages.selectServiceHint
            : selectedService.name,
        button: CarePrimaryButton(
          label: messages.chooseTimeCta,
          // 契约 §2：`STORE_UNAVAILABLE`（暂停 / 关闭）要「置灰下单按钮」——详情与
          // 列表摘要里的 `openStatus` 任一不可下单都不放行，不靠 services 为空兜底。
          enabled: selectedService != null && canBook,
          onTap: selectedService != null && canBook
              ? () => _openTime(store: store, service: selectedService)
              : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _StoreHero(store: store, messages: messages),
          // 封面与门店资料卡分开（用户口径 2026-11-06）：不再让白卡压住封面，
          // 两者之间留 10dp。
          const SizedBox(height: PetSpacing.storeHeroGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
            child: _StoreHeaderCard(
              store: store,
              messages: messages,
              onNavigate: store.hasCoordinates ? () => _navigate(store) : null,
              onCall: store.phone.trim().isNotEmpty ? () => _call(store) : null,
              onOpenReviews: () => _openReviews(store),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PetSpacing.s3,
              PetSpacing.s3,
              PetSpacing.s3,
              PetSpacing.s4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (detail == null) ...[
                  const SizedBox(height: PetSpacing.s4),
                  // 详情失败但列表摘要还在：标题继续可读，错误与重试就地给出来，
                  // 不让页面停在转圈上（§38）。
                  if (detailAsync.hasError)
                    MerchantFailureView(
                      message: _failureMessage(detailAsync.error, messages),
                      messages: messages,
                      onRetry: () => ref.invalidate(
                        merchantStoreDetailProvider(widget.request),
                      ),
                    )
                  else
                    const MerchantLoading(),
                ] else ...[
                  if (detail.announcement.trim().isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s3),
                    _AnnouncementCard(
                      label: messages.announcementTitle,
                      text: detail.announcement,
                    ),
                  ],
                  // 相册插在公告之后、服务价目之前（契约 §3.3）；没有相册的门店整块
                  // 不渲染，C 端不给空态。
                  if (store.albumUrls.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s3),
                    _StoreAlbumSection(
                      urls: store.albumUrls,
                      messages: messages,
                    ),
                  ],
                  const SizedBox(height: PetSpacing.s4),
                  CareSectionLine(
                    title: messages.servicesTitle,
                    hint: messages.servicesHint,
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  if (services.isEmpty)
                    CareSurfaceCard(
                      child: Text(
                        messages.servicesEmpty,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textTertiary,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    )
                  else
                    for (var index = 0; index < services.length; index++) ...[
                      if (index > 0) const SizedBox(height: PetSpacing.s2),
                      _ServiceCard(
                        service: services[index],
                        selected:
                            services[index].serviceId ==
                            selectedService?.serviceId,
                        messages: messages,
                        onTap: () => setState(() {
                          _selectedServiceId = services[index].serviceId;
                        }),
                        onDetail: () => unawaited(
                          Navigator.of(context).push<void>(
                            petSlideRoute<void>(
                              pageBuilder: (_) => MerchantServicePage(
                                request: widget.request,
                                detail: detail,
                                service: services[index],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  if (selectedService != null) ...[
                    const SizedBox(height: PetSpacing.s4),
                    _IncludesCard(service: selectedService, messages: messages),
                  ],
                  if (services.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s2),
                    Text(
                      messages.packagesFootnote,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                  const SizedBox(height: PetSpacing.s4),
                  MerchantReviewsHeader(
                    messages: messages,
                    onSeeAll: () => _openReviews(store),
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  MerchantReviewSummaryCard(
                    summary: detail.reviewSummary,
                    messages: messages,
                    // 门店页只需要「大号分数 + 条数」；分布条留给全部评价页，
                    // 避免首屏被一张五行的评分卡占满。
                    showDistribution: false,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 进选择时间页：门店 / 服务由本页带入，日期与时段在那一页选。
  void _openTime({
    required MerchantStore store,
    required MerchantService service,
  }) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => MerchantTimePage(
            request: widget.request,
            store: store,
            service: service,
          ),
        ),
      ),
    );
  }

  /// 全部评价页：头卡的「N 条评价 ›」与下方评价模块的「查看全部」共用同一个落点。
  void _openReviews(MerchantStore store) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => MerchantReviewsPage(
            storeId: widget.request.storeId,
            storeName: store.name,
          ),
        ),
      ),
    );
  }

  MerchantService? _selectedService(List<MerchantService> services) {
    if (services.isEmpty) return null;
    for (final service in services) {
      if (service.serviceId == _selectedServiceId) return service;
    }
    return services.first;
  }

  /// 导航：复用全 App 一份的「选择地图 App → 拉起第三方地图」交互。
  ///
  /// 只认门店自己下发的 GCJ-02 坐标（[MerchantStore.hasCoordinates]），不猜坐标；
  /// 没有坐标时调用方已经整颗不画按钮。
  Future<void> _navigate(MerchantStore store) async {
    final messages = ref.read(merchantMessagesProvider);
    await launchExternalMapNavigation(
      context,
      latitude: store.latitude,
      longitude: store.longitude,
      destinationName: store.name,
      unavailableMessage: messages.navigateAppUnavailable,
      failedMessage: messages.navigateFailed,
      pickerTitle: messages.navigateSheetTitle,
      deviceMessages: DeviceMessageCatalog(messages.language),
      sheetKey: const ValueKey('merchant-store-map-picker'),
      optionKeyPrefix: 'merchant-store-map-option',
    );
  }

  /// 电话：交给系统拨号盘；拉起失败由 [openStoreDialer] 统一提示。
  Future<void> _call(MerchantStore store) async {
    final messages = ref.read(merchantMessagesProvider);
    await openStoreDialer(
      context,
      phone: store.phone,
      failedMessage: messages.callStoreFailed,
    );
  }

  String _failureMessage(Object? error, MerchantMessages messages) {
    if (error == null) return messages.loadFailedHint;
    final text = messages.failureText(merchantFailureKindOf(error));
    return text.isEmpty ? messages.loadFailedHint : text;
  }
}

/// 门店详情封面：整宽大图，左上角保留「到店服务」胶囊。
///
/// 胶囊放在顶部而不是底部：下方紧接门店资料白卡，底部留给大图本身。
class _StoreHero extends StatelessWidget {
  const _StoreHero({required this.store, required this.messages});

  final MerchantStore store;
  final MerchantMessages messages;

  static const double _height = 142;

  @override
  Widget build(BuildContext context) {
    // `StackFit.passthrough` 是这层的关键：默认的 `StackFit.loose` 会把父级的
    // 紧约束放松成 0..屏宽，封面内部的 `Image` 于是在「高度 142 固定、宽度不定」
    // 下按**图片自身宽高比**算宽度——宽高比小于屏宽的封面就只占左边一条，右侧
    // 露出页面底色，看起来就是「背景图歪了 / 没对齐」。passthrough 让封面直接
    // 吃父级的紧宽度，[MerchantStoreCover] 的通栏（width == null）才真的通栏。
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        MerchantStoreCover(
          coverUrl: store.coverUrl,
          storeCode: store.storeCode,
          height: _height,
          borderRadius: 0,
        ),
        Positioned(
          left: PetSpacing.s3,
          top: PetSpacing.s3,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s2,
              vertical: PetSpacing.s1,
            ),
            decoration: BoxDecoration(
              color: PetColors.careCoverScrim,
              borderRadius: BorderRadius.circular(PetRadius.round),
              border: Border.all(
                color: PetColors.surface.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              messages.storeServiceBadge,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.onCoral,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 门店资料卡（参考图 2026-11-06）：白卡接在封面下方（间隔 [PetSpacing.storeHeroGap]），
/// 自上而下是
/// 门店头像 + 店名 → 评分 / 评价数 / 起价 · 类目 → 营业状态 + 门店标签 →
/// 地址 / 距离 + 右侧导航、电话两枚带文字的圆形动作。
///
/// 版式对齐大众点评的门店头卡：店名用页面内最大的一档，评分是一枚珊瑚实底分数
/// 徽标而不是一行「★ 4.9」小字；评分行下方一道发丝分隔线，把「口碑」和「到店
/// 信息」分成两层。字段全部按有无出现，不画空行：
/// - 没有评分 / 评价 / 起价时不画评分行，也不画那条分隔线；
/// - 营业状态、营业时间、标签放在同一行 `Wrap` 里，标签多了自然换行；
/// - 地址没有坐标时不可点、也不画右箭头；
/// - 导航 / 电话只画门店真实有的那一枚，按钮文字在圆形图标下方。
class _StoreHeaderCard extends StatelessWidget {
  const _StoreHeaderCard({
    required this.store,
    required this.messages,
    required this.onNavigate,
    required this.onCall,
    required this.onOpenReviews,
  });

  final MerchantStore store;
  final MerchantMessages messages;

  /// 导航 / 电话动作；为空表示门店缺坐标 / 电话，对应按钮不画。
  final VoidCallback? onNavigate;
  final VoidCallback? onCall;

  /// 评分行「N 条评价 ›」的点击：进全部评价页。
  final VoidCallback onOpenReviews;

  @override
  Widget build(BuildContext context) {
    // 门店能力标签与商家级标签二选一：商家级 `tags` 有值时优先展示，否则用
    // `storeTags`（与门店卡 / 服务详情页的现有口径一致），空串逐个剔除。
    final tags = <String>[
      for (final tag in (store.tags.isNotEmpty ? store.tags : store.storeTags))
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
    final address = store.address.trim().isNotEmpty
        ? store.address.trim()
        : store.city.trim();
    final hours = store.businessHours.trim();
    final statusLabel = messages.openStatusLabel(store.openStatus);
    final showStatus = store.openStatus != MerchantOpenStatus.unknown;
    final distance = store.distanceLabel;
    final category = store.category.trim();
    // 2026-11-17 起价格体系下线：头卡评分行右侧只留类目，不再有「¥x 起」。
    final rightMeta = category;
    final showRating = store.rating > 0;
    final showReviews = store.reviewCount > 0;
    final showRatingLine = showRating || showReviews || rightMeta.isNotEmpty;
    final showStatusLine = showStatus || hours.isNotEmpty || tags.isNotEmpty;
    final hasLocation = address.isNotEmpty || distance.isNotEmpty;
    final hasActions = onNavigate != null || onCall != null;
    final avatarUrl = store.avatarUrl.trim();

    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.taskSkinBorder),
        boxShadow: PetShadows.careCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 门店头像（孙海铭版本回归）：与店名同一行，门店没有头像时不留空位。
              if (avatarUrl.isNotEmpty) ...[
                MerchantStoreAvatar(
                  avatarUrl: avatarUrl,
                  storeName: store.name,
                  messages: messages,
                  size: PetSizes.controlSmall,
                ),
                const SizedBox(width: PetSpacing.s2),
              ],
              Expanded(
                child: Text(
                  store.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
          if (showRatingLine) ...[
            const SizedBox(height: PetSpacing.s2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (showRating || showReviews)
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: <Widget>[
                        if (showRating) ...[
                          _StoreScoreBadge(rating: store.rating),
                          const SizedBox(width: PetSpacing.s1),
                          CareRatingStars(rating: store.rating),
                        ],
                        if (showReviews) ...[
                          const SizedBox(width: PetSpacing.s1),
                          Flexible(
                            child: PetPressable(
                              borderRadius: PetRadius.xs,
                              onTap: onOpenReviews,
                              semanticLabel: messages.reviewCount(
                                store.reviewCount,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      messages.reviewCount(store.reviewCount),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textScaler: PetType.fixedTextScaler,
                                      style: const TextStyle(
                                        color: PetColors.textTertiary,
                                        fontSize: PetTextSize.caption,
                                        height: PetTextHeight.title,
                                        fontWeight: PetTextWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    LucideIcons.chevronRight,
                                    size: 14,
                                    color: PetColors.textTertiary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (rightMeta.isNotEmpty) ...[
                  const SizedBox(width: PetSpacing.s2),
                  Flexible(
                    flex: 2,
                    child: Text(
                      rightMeta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: PetSpacing.s3),
            const Divider(
              height: 1,
              thickness: 1,
              color: PetColors.taskSkinBorder,
            ),
            const SizedBox(height: PetSpacing.s3),
          ] else
            const SizedBox(height: PetSpacing.s2),
          if (showStatusLine) ...[
            Wrap(
              spacing: PetSpacing.s1,
              runSpacing: PetSpacing.s1,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (showStatus || hours.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        if (showStatus)
                          TextSpan(
                            text: statusLabel,
                            style: TextStyle(
                              color: store.openStatus.isOnline
                                  ? PetColors.success
                                  : PetColors.textTertiary,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        if (showStatus && hours.isNotEmpty)
                          const TextSpan(text: '  '),
                        if (hours.isNotEmpty) TextSpan(text: hours),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                for (final tag in tags) CareStoreTagChip(label: tag),
              ],
            ),
            const SizedBox(height: PetSpacing.s2),
          ],
          if (hasLocation) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (address.isNotEmpty)
                        _StoreAddressRow(
                          address: address,
                          messages: messages,
                          onNavigate: onNavigate,
                        ),
                      if (distance.isNotEmpty) ...[
                        if (address.isNotEmpty)
                          const SizedBox(height: PetSpacing.s1),
                        Text(
                          messages.distanceAway(distance),
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasActions) ...[
                  const SizedBox(width: PetSpacing.s2),
                  _StoreContactActions(
                    messages: messages,
                    onNavigate: onNavigate,
                    onCall: onCall,
                  ),
                ],
              ],
            ),
          ] else if (hasActions) ...[
            const SizedBox(height: PetSpacing.s2),
            Align(
              alignment: Alignment.centerRight,
              child: _StoreContactActions(
                messages: messages,
                onNavigate: onNavigate,
                onCall: onCall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 评分行左侧的珊瑚实底分数徽标（参考图里「4.4」那一枚）。
class _StoreScoreBadge extends StatelessWidget {
  const _StoreScoreBadge({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: PetColors.coral,
        borderRadius: BorderRadius.circular(PetRadius.xs2),
      ),
      child: Text(
        rating.toStringAsFixed(1),
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.caption,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 门店地址行：有坐标时整行可点（拉起地图选择），右侧给一枚箭头；没有坐标时
/// 保持纯文本、不画箭头，避免出现点了没反应的入口。
class _StoreAddressRow extends StatelessWidget {
  const _StoreAddressRow({
    required this.address,
    required this.messages,
    required this.onNavigate,
  });

  final String address;
  final MerchantMessages messages;
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            address,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        if (onNavigate != null) ...[
          const SizedBox(width: PetSpacing.s1),
          const Icon(
            LucideIcons.chevronRight,
            size: 18,
            color: PetColors.textTertiary,
          ),
        ],
      ],
    );
    if (onNavigate == null) return row;
    return PetPressable(
      borderRadius: PetRadius.xs,
      onTap: onNavigate,
      semanticLabel: '${messages.navigate} $address',
      child: row,
    );
  }
}

/// 门店资料右下角的两颗快捷动作：圆形图标 + 下方文字（参考图里的「打车 / 电话」）。
///
/// 只用门店真实有的动作：没有坐标不画导航，没有电话不画电话。读屏语义仍是
/// 「导航」「联系门店」，可见文字是「导航」「电话」。
class _StoreContactActions extends StatelessWidget {
  const _StoreContactActions({
    required this.messages,
    required this.onNavigate,
    required this.onCall,
  });

  final MerchantMessages messages;
  final VoidCallback? onNavigate;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (onNavigate != null)
          _StoreActionButton(
            icon: LucideIcons.navigation,
            label: messages.navigate,
            semanticLabel: messages.navigate,
            onTap: onNavigate!,
          ),
        if (onNavigate != null && onCall != null)
          const SizedBox(width: PetSpacing.s3),
        if (onCall != null)
          _StoreActionButton(
            icon: LucideIcons.phone,
            label: messages.callShort,
            semanticLabel: messages.callStore,
            onTap: onCall!,
          ),
      ],
    );
  }
}

/// 一颗「圆形图标 + 下方文字」的快捷动作（40dp 圆形、发丝描边、中性浅底）。
class _StoreActionButton extends StatelessWidget {
  const _StoreActionButton({
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.xs,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: PetSizes.controlSmall,
            height: PetSizes.controlSmall,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PetColors.taskSkinSurfaceMuted,
              shape: BoxShape.circle,
              border: Border.all(color: PetColors.taskSkinBorder),
            ),
            child: Icon(icon, size: 18, color: PetColors.text),
          ),
          const SizedBox(height: PetSpacing.s1),
          Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 费用说明卡：`费用包含：{description}。到店后如服务内容有调整，门店会先说明并确认。`
class _IncludesCard extends StatelessWidget {
  const _IncludesCard({required this.service, required this.messages});

  final MerchantService service;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final description = service.description.trim().isEmpty
        ? messages.serviceNoDescription
        : service.description.trim();
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: messages.packageIncludesLead,
              style: const TextStyle(
                color: PetColors.text,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            TextSpan(text: messages.packageIncludesBody(description)),
          ],
        ),
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.textSecondary,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.body,
          fontWeight: PetTextWeight.medium,
        ),
      ),
    );
  }
}

/// 门店公告卡。
class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.dealSoft,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.dealLine),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$label  ',
              style: const TextStyle(
                color: PetColors.deal,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.textSecondary,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.body,
          fontWeight: PetTextWeight.medium,
        ),
      ),
    );
  }
}

/// 门店宣传相册：3 列方形网格，最多 9 张（服务端已限制）；点开看大图。
///
/// 用「行 × 列」的 [Expanded] 网格而不是 `Wrap`：每格宽度严格三等分，最后一行的空格
/// 也占住同一份宽度，右边缘不会因为浮点余数多出 1–2dp；行高由 [AspectRatio] 锁定为
/// 正方形，照片张数不同也不会把下一行顶歪。
///
/// 地址是服务端下发的绝对签名地址（带 `q-sign-*`），原样使用，不拼域名、不解码重建；
/// 单张加载失败只影响这一格，不影响其它格。
class _StoreAlbumSection extends StatelessWidget {
  const _StoreAlbumSection({required this.urls, required this.messages});

  final List<String> urls;
  final MerchantMessages messages;

  static const int _columns = 3;

  @override
  Widget build(BuildContext context) {
    final photos = urls.take(_columns * _columns).toList(growable: false);
    if (photos.isEmpty) return const SizedBox.shrink();
    final rows = (photos.length + _columns - 1) ~/ _columns;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CareSectionLine(title: messages.storeAlbumTitle),
        const SizedBox(height: PetSpacing.s2),
        for (var row = 0; row < rows; row++) ...[
          if (row > 0) const SizedBox(height: PetSpacing.s1),
          Row(
            children: <Widget>[
              for (var column = 0; column < _columns; column++) ...[
                if (column > 0) const SizedBox(width: PetSpacing.s1),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _tileFor(row, column, photos),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// 按行列号取这一格；超出照片数时返回零尺寸，靠外层 [Expanded] 继续占位。
  Widget _tileFor(int row, int column, List<String> photos) {
    final index = row * _columns + column;
    if (index >= photos.length) return const SizedBox.shrink();
    return _StoreAlbumTile(
      url: photos[index],
      index: index,
      urls: photos,
      messages: messages,
    );
  }
}

/// 相册里的一格：方形缩略图 + 点击看大图。
class _StoreAlbumTile extends StatelessWidget {
  const _StoreAlbumTile({
    required this.url,
    required this.index,
    required this.urls,
    required this.messages,
  });

  final String url;
  final int index;
  final List<String> urls;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    // 解码宽度按「屏宽 / 3」的 2 倍取；比实际格子略大一点，弱网换机时也不糊。
    final media = MediaQuery.of(context);
    final decodeWidth = (media.size.width * media.devicePixelRatio / 3).round();
    const placeholder = ColoredBox(
      color: PetColors.surfaceMuted,
      child: Center(
        child: Icon(
          LucideIcons.image,
          size: PetType.label,
          color: PetColors.textTertiary,
        ),
      ),
    );
    return Semantics(
      button: true,
      label: messages.storeAlbumPhotoLabel(index + 1),
      child: GestureDetector(
        onTap: () => _openStoreAlbumPhoto(context, urls, index),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PetRadius.sm),
          child: SizedBox.expand(
            child: PetNetworkImage(
              url: url,
              fallback: placeholder,
              loadingFallback: placeholder,
              decodeWidth: decodeWidth,
            ),
          ),
        ),
      ),
    );
  }
}

/// 全屏看图：黑底 + 双指缩放，点击任意处关闭（不引入新依赖）。
void _openStoreAlbumPhoto(BuildContext context, List<String> urls, int index) {
  final media = MediaQuery.of(context);
  final decodeWidth = (media.size.width * media.devicePixelRatio).round();
  unawaited(
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) {
        const placeholder = ColoredBox(
          color: Colors.black,
          child: Center(
            child: Icon(
              LucideIcons.imageOff,
              color: PetColors.textTertiary,
              size: PetType.label,
            ),
          ),
        );
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(dialogContext).pop(),
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: SizedBox.expand(
                child: PetNetworkImage(
                  url: urls[index],
                  fallback: placeholder,
                  loadingFallback: placeholder,
                  fit: BoxFit.contain,
                  decodeWidth: decodeWidth,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// 服务价目卡：类别插图 / 名称 / 角标 / 现价 / 划线价 / 时长 / 已售 / 详情入口。
///
/// 版式按「左图右文」三行对齐：第一行服务名 + 价格（现价与划线价同一基线），第二行
/// 时长 / 已售，第三行类别与「查看详情」胶囊左右分居——三行都从同一条左基线起排，
/// 右侧价格与详情胶囊贴同一条右基线。划线价不再单独压在现价下面：否则同一批卡里
/// 「有划线价 / 没划线价」的第一行高度不同，第二、三行会跟着上下错位。
///
/// 整张卡片点击选中服务（底栏随之更新），**选中态只换卡片描边与浅底**，不再在右下角
/// 画一枚打勾圆标（用户口径 2026-11-06）：这样「查看详情」胶囊在选中 / 未选中时都停在
/// 同一条右基线，不会因为勾标出现而被挤到左边。
///
/// 右下角「查看详情 ›」另开 `MerchantServicePage`，两个动作互不抢点击（§56 两个入口
/// 各有一份语义）。服务说明只在服务详情页展示，这里不再重复一行，避免门店页和服务
/// 详情页说同一句话。
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.selected,
    required this.messages,
    required this.onTap,
    required this.onDetail,
  });

  final MerchantService service;
  final bool selected;
  final MerchantMessages messages;
  final VoidCallback onTap;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final duration = service.durationMin > 0
        ? messages.durationMinutes(service.durationMin)
        : '';
    final meta = <String>[
      if (duration.isNotEmpty) duration,
      if (service.soldCount > 0) messages.soldCount(service.soldCount),
    ].join(' · ');
    final category = service.categoryName.trim();
    return Semantics(
      selected: selected,
      child: PetPressable(
        borderRadius: PetRadius.card,
        onTap: onTap,
        clip: false,
        semanticLabel: service.name,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.ease,
          padding: const EdgeInsets.all(PetSpacing.s3),
          decoration: BoxDecoration(
            // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
            // 文字、缩略图与卡片几何全部保持原样。
            color: selected
                ? PetListSelectStyle.face
                : PetColors.taskSkinSurface,
            borderRadius: BorderRadius.circular(PetRadius.card),
            border: selected
                ? PetListSelectStyle.border
                : Border.all(color: PetColors.taskSkinBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _ServiceThumbnail(service: service),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                TextSpan(text: service.name),
                                if (service.badge.trim().isNotEmpty)
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Container(
                                      margin: const EdgeInsets.only(
                                        left: PetSpacing.s1,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: PetColors.dealSoft,
                                        borderRadius: BorderRadius.circular(
                                          PetRadius.xs2,
                                        ),
                                        border: Border.all(
                                          color: PetColors.dealLine,
                                        ),
                                      ),
                                      child: Text(
                                        service.badge,
                                        style: const TextStyle(
                                          color: PetColors.deal,
                                          fontSize: FlowType.tiny,
                                          height: PetTextHeight.single,
                                          fontWeight: PetTextWeight.heavy,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.label,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: PetSpacing.s1),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textTertiary,
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: PetSpacing.s2),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: category.isEmpty
                              ? const SizedBox.shrink()
                              : Text(
                                  category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: PetType.fixedTextScaler,
                                  style: const TextStyle(
                                    color: PetColors.textTertiary,
                                    fontSize: PetTextSize.micro,
                                    height: PetTextHeight.title,
                                    fontWeight: PetTextWeight.bold,
                                  ),
                                ),
                        ),
                        const SizedBox(width: PetSpacing.s2),
                        PetPressable(
                          borderRadius: PetRadius.round,
                          onTap: onDetail,
                          semanticLabel:
                              '${service.name} ${messages.serviceDetailLink}',
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PetSpacing.s2,
                              vertical: PetSpacing.s1,
                            ),
                            decoration: BoxDecoration(
                              color: PetColors.coralSoft,
                              borderRadius: BorderRadius.circular(
                                PetRadius.round,
                              ),
                              border: Border.all(color: PetColors.coralLine),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  messages.serviceDetailLink,
                                  textScaler: PetType.fixedTextScaler,
                                  style: const TextStyle(
                                    color: PetColors.coral,
                                    fontSize: PetTextSize.micro + 0.5,
                                    height: PetTextHeight.fixed,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                                const Icon(
                                  LucideIcons.chevronRight,
                                  size: 14,
                                  color: PetColors.coral,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 服务卡左侧缩略图（64×64，圆角 [PetRadius.sm]）。
///
/// 有商家封面就展示封面；空 URL / 加载中 / 加载失败都回退到 [_ServiceTypeArt]——
/// 一枚按服务类别选的 3D 贴纸插画（驱虫 / 洁牙 / 剪甲 / 洗耳 / 体检 / 疫苗 / 洗护），
/// 不再用「服务名首字」占位。缩略图是**装饰**：读屏只念服务卡的服务名（外层
/// `PetPressable.semanticLabel`），整块缩略图用 [ExcludeSemantics] 排除，不重复朗读
/// 「图片」。
class _ServiceThumbnail extends StatelessWidget {
  const _ServiceThumbnail({required this.service});

  final MerchantService service;

  /// 缩略图边长（dp）；插画兜底与它同尺寸，换图 / 加载中都不会让卡片跳动。
  static const double size = 64;

  @override
  Widget build(BuildContext context) {
    final art = _ServiceTypeArt(service: service);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.sm),
        child: PetNetworkImage(
          url: service.imageUrl,
          width: size,
          height: size,
          // 2 倍图解码：64dp 缩略图不必按原图解，省内存也够清晰。
          decodeWidth: (size * 2).round(),
          fallback: art,
          loadingFallback: art,
        ),
      ),
    );
  }
}

/// 无封面时的类别插图：浅薄荷圆角底盘 + 一枚 3D 贴纸（按服务类别取，见
/// [merchantServiceArtAsset]）。
///
/// 只做占位，不参与业务判断：`imageUrl` 为空 / 预签名地址过期 / 取图失败都由
/// [PetNetworkImage] 退到这里，不弹提示、不阻断页面。
class _ServiceTypeArt extends StatelessWidget {
  const _ServiceTypeArt({required this.service});

  final MerchantService service;

  /// 贴纸在 64dp 底盘里留 8dp 呼吸位。
  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _ServiceThumbnail.size,
      height: _ServiceThumbnail.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: PetStickerIcon(merchantServiceArtAsset(service), size: _iconSize),
    );
  }
}
