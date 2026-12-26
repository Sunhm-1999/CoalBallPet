import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../merchant/merchant_reviews_notifier.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_network_image.dart';
import 'care_common.dart';
import 'merchant_common.dart';

import '../theme/pet_typography.dart';

/// 门店评价列表（契约 §3.6）：评分摘要 + 分页评价。
///
/// 摘要直接读第一页返回的 `summary`（不再单独请求），列表按 `total` 判断还有没有
/// 下一页；失败只影响本页，不回头影响门店详情。
class MerchantReviewsPage extends ConsumerStatefulWidget {
  const MerchantReviewsPage({
    required this.storeId,
    this.storeName = '',
    super.key,
  });

  final String storeId;
  final String storeName;

  @override
  ConsumerState<MerchantReviewsPage> createState() =>
      _MerchantReviewsPageState();
}

class _MerchantReviewsPageState extends ConsumerState<MerchantReviewsPage> {
  bool _loadScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(merchantStoreReviewsProvider(widget.storeId).notifier).load(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final state = ref.watch(merchantStoreReviewsProvider(widget.storeId));
    return CarePageScaffold(
      title: messages.reviewsTitle,
      // 正文自己就是分页 `ListView`，不能再让脚手架套一层滚动（会让它无界）。
      scrollable: false,
      child: _body(state: state, messages: messages),
    );
  }

  Widget _body({
    required MerchantReviewsState state,
    required MerchantMessages messages,
  }) {
    if (state.isLoading && state.reviews.isEmpty) {
      return const MerchantLoading();
    }
    if (state.hasError && state.reviews.isEmpty) {
      final text = messages.failureText(
        state.failure ?? MerchantFailureKind.server,
      );
      return MerchantFailureView(
        message: text.isEmpty ? messages.loadFailedHint : text,
        messages: messages,
        onRetry: () => unawaited(
          ref
              .read(merchantStoreReviewsProvider(widget.storeId).notifier)
              .load(),
        ),
      );
    }
    if (state.reviews.isEmpty) {
      return MerchantEmptyView(title: messages.noReviews);
    }
    // 分页列表走 `ListView.builder`（AGENTS §21）：摘要卡作为第 0 项跟着一起滚，
    // 「加载更多」固定在最后一项，反复加载也不会把整列一次性建完。
    const headerCount = 1;
    const footerCount = 1;
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: headerCount + state.reviews.length + footerCount,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (widget.storeName.trim().isNotEmpty) ...[
                Text(
                  widget.storeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
              ],
              MerchantReviewSummaryCard(
                summary: state.summary,
                messages: messages,
              ),
              const SizedBox(height: PetSpacing.s3),
            ],
          );
        }
        final reviewIndex = index - headerCount;
        if (reviewIndex < state.reviews.length) {
          return Padding(
            padding: const EdgeInsets.only(bottom: PetSpacing.s3),
            child: _ReviewTile(
              review: state.reviews[reviewIndex],
              messages: messages,
            ),
          );
        }
        if (state.hasMore) {
          return Center(
            child: MerchantOutlineButton(
              label: state.loadMoreFailed
                  ? messages.loadMoreFailed
                  : messages.loadMore,
              onTap: () => unawaited(
                ref
                    .read(merchantStoreReviewsProvider(widget.storeId).notifier)
                    .loadMore(),
              ),
            ),
          );
        }
        return Text(
          messages.reviewCount(state.total),
          textAlign: TextAlign.center,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textTertiary,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.bold,
          ),
        );
      },
    );
  }
}

/// 一条评价：昵称 + 星级 + 服务/宠物 + 日期 + 正文 + 标签 + 图 + 商家回复与时间。
class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.messages});

  final MerchantReview review;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final createdAt = review.createdAt?.toLocal();
    final repliedAt = review.merchantRepliedAt?.toLocal();
    // 服务 / 宠物快照：两者都为空（历史数据）时整行不显示；只有一个时也
    // 不出现孤零零的分隔点。
    final serviceContext = <String>[
      review.serviceName.trim(),
      review.petName.trim(),
    ].where((item) => item.isNotEmpty).join(' · ');
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  review.customerName.isEmpty ? '—' : review.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Text(
                _stars(review.rating),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.rating,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.single,
                  letterSpacing: 0.5,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
          if (serviceContext.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              serviceContext,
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
          if (createdAt != null) ...[
            const SizedBox(height: 2),
            Text(
              messages.reviewDate(createdAt),
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ],
          const SizedBox(height: PetSpacing.s2),
          Text(
            review.content.isEmpty ? messages.reviewNoContent : review.content,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: review.content.isEmpty
                  ? PetColors.textTertiary
                  : PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s2),
            MerchantTagLine(tags: review.tags, maxTags: review.tags.length),
          ],
          if (review.images.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s2),
            Wrap(
              spacing: PetSpacing.s2,
              runSpacing: PetSpacing.s2,
              children: <Widget>[
                for (final url in review.images.take(3))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PetRadius.xs),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: PetNetworkImage(
                        url: url,
                        fallback: const ColoredBox(
                          color: PetColors.surfaceMuted,
                        ),
                        decodeWidth: 128,
                        width: 64,
                        height: 64,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (review.merchantReply.trim().isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s2),
            Container(
              padding: const EdgeInsets.all(PetSpacing.s2),
              decoration: BoxDecoration(
                color: PetColors.taskSkinCanvas,
                borderRadius: BorderRadius.circular(PetRadius.xs),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: '${messages.merchantReplyLabel}  ',
                          style: const TextStyle(
                            color: PetColors.text,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                        TextSpan(text: review.merchantReply),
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
                  // 历史回复可能只有内容、没有时间（`merchantRepliedAtMs = "0"`）。
                  if (repliedAt != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${messages.repliedAtLabel} ${messages.reviewDate(repliedAt)}',
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _stars(int rating) {
    final filled = rating.clamp(0, 5);
    return '${'★' * filled}${'☆' * (5 - filled)}';
  }
}
