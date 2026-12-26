import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';
import 'merchant_common.dart';
import 'merchant_reviews_page.dart';
import 'merchant_time_page.dart';

import '../theme/pet_typography.dart';

/// 服务详情（参考「服务商品详情」版式）：封面 + 服务名与评价摘要 +
/// 服务信息 + 服务说明 + 预约须知 + 用户评价 + 适用门店 + 本店其他服务。
///
/// 数据只读已有契约：`MerchantService` 的 `description / durationMin / badge /
/// soldCount / imageUrl`，门店的 `businessHours / tags / rating / reviewCount`。
/// 参考图里的「服务流程 / 茶点水果 / 商家承诺 / 团购购买须知」在本契约没有对应字段，
/// **不编造**，只展示真实存在的服务信息与预约链路须知。
///
/// 2026-11-17 起没有价格体系：本页不展示任何金额 / 折扣。
/// 底栏「选时间」进 `MerchantTimePage`（与门店页同一个选时段页），提交后进预约详情；
/// 门店页原「选服务 + 选时间」链路保留不变，两个入口互不影响。
class MerchantServicePage extends ConsumerWidget {
  const MerchantServicePage({
    required this.request,
    required this.detail,
    required this.service,
    super.key,
  });

  final MerchantStoreRequest request;
  final MerchantStoreDetail detail;
  final MerchantService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(merchantMessagesProvider);
    final store = detail.store;
    final canBook = store.openStatus.acceptsBooking;
    final heroUrl = service.imageUrl.trim().isNotEmpty
        ? service.imageUrl
        : store.coverUrl;
    final moreServices = <MerchantService>[
      for (final item in detail.services)
        if (item.serviceId != service.serviceId) item,
    ];
    return CarePageScaffold(
      title: messages.serviceDetailTitle,
      padding: EdgeInsets.zero,
      bottomBar: CareBottomBar(
        label: messages.selectedServiceLabel,
        value: !canBook ? messages.storeClosedNow : service.name,
        button: CarePrimaryButton(
          label: messages.chooseTimeCta,
          enabled: canBook,
          onTap: canBook ? () => _openTime(context) : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MerchantStoreCover(
            coverUrl: heroUrl,
            storeCode: store.storeCode,
            height: 196,
            borderRadius: 0,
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
                _ServiceSummaryCard(
                  service: service,
                  summary: detail.reviewSummary,
                  messages: messages,
                ),
                const SizedBox(height: PetSpacing.s4),
                CareSectionLine(title: messages.serviceInfoTitle),
                const SizedBox(height: PetSpacing.s2),
                _ServiceInfoCard(
                  service: service,
                  store: store,
                  messages: messages,
                ),
                const SizedBox(height: PetSpacing.s4),
                CareSectionLine(title: messages.serviceDescriptionTitle),
                const SizedBox(height: PetSpacing.s2),
                CareSurfaceCard(
                  child: Text(
                    service.description.trim().isEmpty
                        ? messages.serviceNoDescription
                        : service.description.trim(),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
                const SizedBox(height: PetSpacing.s4),
                CareSectionLine(title: messages.serviceDetailSection),
                const SizedBox(height: PetSpacing.s2),
                _ServiceIntro(
                  request: MerchantServiceDetailRequest(
                    storeId: store.storeId,
                    serviceId: service.serviceId,
                  ),
                  messages: messages,
                ),
                const SizedBox(height: PetSpacing.s4),
                CareSectionLine(title: messages.serviceNoticeTitle),
                const SizedBox(height: PetSpacing.s2),
                CareSurfaceCard(
                  child: MerchantNoticeList(items: messages.bookingNoticeItems),
                ),
                const SizedBox(height: PetSpacing.s4),
                MerchantReviewsHeader(
                  messages: messages,
                  onSeeAll: () => unawaited(
                    Navigator.of(context).push<void>(
                      petSlideRoute<void>(
                        pageBuilder: (_) => MerchantReviewsPage(
                          storeId: store.storeId,
                          storeName: store.name,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                MerchantReviewSummaryCard(
                  summary: detail.reviewSummary,
                  messages: messages,
                  showDistribution: false,
                ),
                const SizedBox(height: PetSpacing.s4),
                CareSectionLine(title: messages.serviceStoreTitle),
                const SizedBox(height: PetSpacing.s2),
                _ServiceStoreCard(store: store, messages: messages),
                if (moreServices.isNotEmpty) ...[
                  const SizedBox(height: PetSpacing.s4),
                  CareSectionLine(title: messages.otherServicesTitle),
                  const SizedBox(height: PetSpacing.s2),
                  SizedBox(
                    height: 168,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: moreServices.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: PetSpacing.s2),
                      itemBuilder: (context, index) {
                        final other = moreServices[index];
                        return _OtherServiceCard(
                          service: other,
                          storeCode: store.storeCode,
                          onTap: () => unawaited(
                            Navigator.of(context).push<void>(
                              petSlideRoute<void>(
                                pageBuilder: (_) => MerchantServicePage(
                                  request: request,
                                  detail: detail,
                                  service: other,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openTime(BuildContext context) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => MerchantTimePage(
            request: request,
            store: detail.store,
            service: service,
            entry: 'service',
          ),
        ),
      ),
    );
  }
}

/// 名称 + 角标 + 评价摘要：服务详情首屏的信息核心（无价格）。
class _ServiceSummaryCard extends StatelessWidget {
  const _ServiceSummaryCard({
    required this.service,
    required this.summary,
    required this.messages,
  });

  final MerchantService service;
  final MerchantReviewSummary summary;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final positive = _positiveRate(summary);
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: PetSpacing.s1 + 2,
                  runSpacing: PetSpacing.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (service.badge.trim().isNotEmpty)
                      _ServicePill(
                        label: service.badge.trim(),
                        foreground: PetColors.deal,
                        background: PetColors.dealSoft,
                        border: PetColors.dealLine,
                      ),
                  ],
                ),
              ),
              if (service.soldCount > 0) ...[
                const SizedBox(width: PetSpacing.s2),
                Text(
                  '${messages.serviceSaleCountLabel} ${service.soldCount}',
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
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            service.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: PetSpacing.s1 + 2),
          if (summary.count > 0)
            CareStoreRatingLine(
              reviewCountText: positive == null
                  ? messages.reviewCount(summary.count)
                  : '${messages.positiveRate(positive)} · '
                        '${messages.reviewCount(summary.count)}',
              rating: summary.rating,
              reviews: summary.count,
              showStars: true,
            )
          else
            Text(
              messages.noReviews,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  static int? _positiveRate(MerchantReviewSummary summary) {
    if (summary.count <= 0) return null;
    final counts = summary.countsByStar;
    final total = counts.fold<int>(0, (sum, count) => sum + count);
    if (total <= 0) return null;
    final positive = counts[0] + counts[1];
    return ((positive / total) * 100).round();
  }
}

/// 一枚小胶囊（服务角标 / 状态）。
class _ServicePill extends StatelessWidget {
  const _ServicePill({
    required this.label,
    required this.foreground,
    required this.background,
    required this.border,
  });

  final String label;
  final Color foreground;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1 + 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.xs2),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: foreground,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 服务信息：时长 / 类目 / 方式 / 门店 / 营业时间。
class _ServiceInfoCard extends StatelessWidget {
  const _ServiceInfoCard({
    required this.service,
    required this.store,
    required this.messages,
  });

  final MerchantService service;
  final MerchantStore store;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final rows = <({String label, String value})>[
      if (service.durationMin > 0)
        (
          label: messages.serviceDurationLabel,
          value: messages.durationMinutes(service.durationMin),
        ),
      if (service.categoryName.trim().isNotEmpty)
        (
          label: messages.serviceCategoryLabel,
          value: service.categoryName.trim(),
        ),
      (label: messages.serviceModeLabel, value: messages.serviceModeValue),
      (label: messages.serviceStoreLabel, value: store.name),
      if (store.businessHours.trim().isNotEmpty)
        (label: messages.serviceHoursLabel, value: store.businessHours.trim()),
    ];
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0) const SizedBox(height: PetSpacing.s2),
            _ServiceInfoRow(label: rows[index].label, value: rows[index].value),
          ],
        ],
      ),
    );
  }
}

class _ServiceInfoRow extends StatelessWidget {
  const _ServiceInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 64,
          child: Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s2),
        Expanded(
          child: Text(
            value,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}

/// 商家配置的图文介绍（契约 §3.15）：TEXT 段落 + IMAGE 按原图比例占位。
///
/// 只读图文接口：加载 / 失败 / 未配置三种态都落在这块里，服务信息与「选时间」
/// 入口照常可用，不让一个营销区块把整页判死（§38）。
class _ServiceIntro extends ConsumerWidget {
  const _ServiceIntro({required this.request, required this.messages});

  final MerchantServiceDetailRequest request;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(merchantServiceDetailProvider(request));
    final detail = detailAsync.value;
    // 有旧数据就先画旧数据，刷新失败时不清空已展示的图文。
    if (detail == null && detailAsync.isLoading) return const MerchantLoading();
    if (detailAsync.hasError) {
      return MerchantFailureView(
        message: messages.serviceDetailLoadFailed,
        messages: messages,
        onRetry: () => ref.invalidate(merchantServiceDetailProvider(request)),
      );
    }
    if (detail == null || !detail.hasContent) {
      return CareSurfaceCard(
        child: Text(
          messages.serviceDetailEmpty,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textTertiary,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final block in detail.blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: PetSpacing.s2),
            child: block.isImage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(PetRadius.sm),
                    child: AspectRatio(
                      aspectRatio: block.aspectRatio,
                      child: PetNetworkImage(
                        url: block.imageUrl,
                        fallback: const _ServiceIntroImageFallback(),
                        loadingFallback: const _ServiceIntroImageFallback(),
                        // 通栏图文按 780 解码：够清晰，也不吃满原图像素。
                        decodeWidth: 780,
                      ),
                    ),
                  )
                : Text(
                    block.text,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
          ),
      ],
    );
  }
}

/// 图文图片加载失败占位：保持比例框，不出现破图 / 跳动。
class _ServiceIntroImageFallback extends StatelessWidget {
  const _ServiceIntroImageFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: PetColors.surfaceMuted,
      child: Center(
        child: Icon(
          LucideIcons.imageOff,
          size: 22,
          color: PetColors.textTertiary,
        ),
      ),
    );
  }
}

/// 适用门店：封面 + 店名 / 营业状态 / 地址 / 营业时间 / 标签。
class _ServiceStoreCard extends StatelessWidget {
  const _ServiceStoreCard({required this.store, required this.messages});

  final MerchantStore store;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: const EdgeInsets.all(PetSpacing.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          MerchantStoreCover(
            coverUrl: store.coverUrl,
            storeCode: store.storeCode,
            width: 64,
            height: 64,
            borderRadius: PetRadius.sm,
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        store.name,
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
                    const SizedBox(width: PetSpacing.s1),
                    MerchantOpenStatusPill(
                      status: store.openStatus,
                      messages: messages,
                    ),
                  ],
                ),
                if (store.address.trim().isNotEmpty) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    store.address.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
                if (store.businessHours.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    store.businessHours.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
                if (store.tags.isNotEmpty) ...[
                  const SizedBox(height: PetSpacing.s1),
                  MerchantTagLine(tags: store.tags, maxTags: 3),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 本店其他服务：横向小卡，点击切到那项服务的详情页。
class _OtherServiceCard extends StatelessWidget {
  const _OtherServiceCard({
    required this.service,
    required this.storeCode,
    required this.onTap,
  });

  final MerchantService service;
  final String storeCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      child: PetPressable(
        borderRadius: PetRadius.control,
        onTap: onTap,
        semanticLabel: service.name,
        child: Container(
          padding: const EdgeInsets.all(PetSpacing.s2),
          decoration: BoxDecoration(
            color: PetColors.taskSkinSurface,
            borderRadius: BorderRadius.circular(PetRadius.control),
            border: Border.all(color: PetColors.taskSkinBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              MerchantStoreCover(
                coverUrl: service.imageUrl,
                storeCode: storeCode,
                width: 116,
                height: 84,
                borderRadius: PetRadius.sm,
              ),
              const SizedBox(height: PetSpacing.s1 + 2),
              Text(
                service.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
