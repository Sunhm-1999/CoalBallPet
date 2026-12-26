import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_api.dart';
import '../merchant/merchant_booking_models.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_review_image_picker.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';
import 'merchant_common.dart';

import '../theme/pet_typography.dart';

/// 评价（契约 §3.13）：星级 + 标签 + 文字，一单一评。
///
/// 仅服务端 `canReview=true`（`DONE` 且未评价）的预约单可评；重复提交由服务端回
/// `BOOKING_ALREADY_REVIEWED`，本页按失败分类提示后直接返回（入口本来也会隐藏）。
/// 提交成功 `pop(true)`，预约详情据此刷新一次。
///
/// 版式按参考图（美团 / 点评 / 抖音的评价页）重排，材质与颜色仍走工程既有的白卡 + 珊瑚
/// token：
/// 1. **评价对象卡**：门店头像 + 服务名 + 「服务已完成」+ 门店名 + 到店时间 / 宠物；
/// 2. **评分行**：五颗大星，每颗下面各压一档短词（很差 / 较差 / 一般 / 满意 / 超赞）；
///    默认不选星（未选是暖灰实心星），选中才允许发布；
/// 3. **评价表单卡**：无边框大输入框（多问式占位文案）→ 选填 / 字数 → 发丝线 →
///    「选择总体印象」标签（可多选、选中带勾）→ 发丝线 → 脱敏昵称展示说明；
/// 4. 主行动固定在底部栏（`发布`）。
///
/// 参考图里的「添加图片 / 视频」「说评价（语音）」「匿名评价」**没有落进来**：
/// 契约 1.4 明确当前 C 端不开放 `images`（`images` 继续传空数组）、评价没有匿名字段，
/// 语音依赖也已从工程移除；与其摆一排不能用的入口，不如把隐私口径写清楚
/// （底部「评价会以脱敏昵称展示在门店页」）。
class MerchantReviewPage extends ConsumerStatefulWidget {
  const MerchantReviewPage({required this.orderNo, super.key});

  final String orderNo;

  @override
  ConsumerState<MerchantReviewPage> createState() => _MerchantReviewPageState();
}

class _MerchantReviewPageState extends ConsumerState<MerchantReviewPage> {
  /// 与服务端 `REVIEW_CONTENT_TOO_LONG` 的口径一致（按字符计，提交前 trim）。
  static const int _maxContentLength = 500;

  final TextEditingController _content = TextEditingController();
  final Set<String> _tags = <String>{};

  /// 默认不选星：参考图里未选星时「发布」是灰的，选到 1–5 星才可用。
  int _rating = 0;
  bool _submitting = false;

  /// 本次待提交的评价图片（最多 `MerchantApi.maxReviewImages` 张）。
  final List<_ReviewImageEntry> _images = <_ReviewImageEntry>[];
  bool _pickingImages = false;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  /// 星级 / 标签都是「点一下就有结果」的选择动作，补一记轻触感
  /// （与工程里的日期滚轮、装扮目录同一档 `selectionClick`）。
  void _selectRating(int star) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _rating = star);
  }

  void _toggleTag(String tag) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (!_tags.add(tag)) _tags.remove(tag);
    });
  }

  bool get _hasUploadingImage =>
      _images.any((image) => image.stage == _ReviewImageStage.uploading);

  bool get _hasFailedImage =>
      _images.any((image) => image.stage == _ReviewImageStage.failed);

  /// 拉起相册选图（最多还剩几张），选中后**立即**逐张上传。
  ///
  /// 上传走队列而不是等提交时再传：用户填星级 / 标签的这几秒里图片已经在路上，
  /// 底部的「发布」只在队列跑完前置灰（§3.16）。
  Future<void> _addImages() async {
    if (_pickingImages) return;
    final remaining = MerchantApi.maxReviewImages - _images.length;
    if (remaining <= 0) return;
    setState(() => _pickingImages = true);
    try {
      final drafts = await ref
          .read(merchantReviewImagePickerProvider)
          .pick(context, maxCount: remaining);
      if (!mounted) return;
      setState(() => _pickingImages = false);
      if (drafts.isEmpty) return;
      final entries = drafts.map(_ReviewImageEntry.new).toList(growable: false);
      setState(() => _images.addAll(entries));
      unawaited(_uploadQueue(entries));
    } on Object {
      if (!mounted) return;
      setState(() => _pickingImages = false);
      showFurballToast(
        context,
        message: ref.read(merchantMessagesProvider).reviewImagePickFailed,
      );
    }
  }

  Future<void> _uploadQueue(List<_ReviewImageEntry> entries) async {
    for (final entry in entries) {
      if (!mounted) return;
      if (!_images.contains(entry)) continue;
      await _uploadImage(entry);
    }
  }

  Future<void> _uploadImage(_ReviewImageEntry entry) async {
    if (!mounted || !_images.contains(entry)) return;
    setState(() => entry.stage = _ReviewImageStage.uploading);
    try {
      final uploaded = await ref
          .read(merchantApiProvider)
          .uploadReviewImage(
            widget.orderNo,
            bytes: entry.draft.bytes,
            mimeType: entry.draft.mimeType,
            idempotencyKey: entry.draft.idempotencyKey,
          );
      if (!mounted || !_images.contains(entry)) return;
      setState(() {
        entry.stage = _ReviewImageStage.uploaded;
        entry.imageUrl = uploaded.imageUrl;
      });
    } on Object {
      // 失败不弹全局错误：缩略图自己盖一层「重试」，用户可以选择重试 / 删除，
      // 不因为一张图把整页判死。
      if (!mounted || !_images.contains(entry)) return;
      setState(() => entry.stage = _ReviewImageStage.failed);
    }
  }

  void _removeImage(_ReviewImageEntry entry) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _images.remove(entry));
  }

  void _retryImage(_ReviewImageEntry entry) {
    if (entry.stage != _ReviewImageStage.failed) return;
    unawaited(HapticFeedback.selectionClick());
    unawaited(_uploadImage(entry));
  }

  /// 看大图：黑底全屏 + 双指缩放，点任意处 / 右上角叉号关闭。
  void _previewImage(_ReviewImageEntry entry) {
    final messages = ref.read(merchantMessagesProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    unawaited(
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: messages.reviewImagePreview,
        barrierColor: MediaViewerColors.viewerBackground,
        transitionDuration: reduceMotion ? Duration.zero : PetMotion.fast,
        pageBuilder: (dialogContext, _, _) => _ReviewImagePreview(
          bytes: entry.draft.bytes,
          closeLabel: MaterialLocalizations.of(
            dialogContext,
          ).closeButtonTooltip,
          onClose: () => Navigator.of(dialogContext).pop(),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_submitting || _rating <= 0) return;
    final messages = ref.read(merchantMessagesProvider);
    if (_hasUploadingImage) {
      showFurballToast(context, message: messages.reviewImageUploading);
      return;
    }
    if (_hasFailedImage) {
      showFurballToast(context, message: messages.reviewImageUploadFailed);
      return;
    }
    final imageUrls = <String>[];
    for (final image in _images) {
      final url = image.imageUrl;
      if (url != null && url.isNotEmpty) imageUrls.add(url);
    }
    setState(() => _submitting = true);
    final ok = await ref
        .read(merchantBookingProvider(widget.orderNo).notifier)
        .submitReview(
          rating: _rating,
          tags: _tags.toList(growable: false),
          content: _content.text.trim(),
          images: imageUrls,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      // 评价成功直接回预约单：预约单状态即确认，不再 pop 后弹跨页 toast。
      Navigator.of(context).pop(true);
      return;
    }
    final failure = ref
        .read(merchantBookingProvider(widget.orderNo))
        .actionFailure;
    if (failure == MerchantFailureKind.alreadyReviewed) {
      // 一单一评（契约 §3.13）：入口该消失了，直接回去。状态冲突不再走这一支，
      // 否则「订单状态不对」会被误报成「已经评价过」。预约单状态即确认，不弹 toast。
      Navigator.of(context).pop(true);
      return;
    }
    final text = failure == null ? '' : messages.failureText(failure);
    showFurballToast(
      context,
      message: text.isEmpty ? messages.reviewFailed : text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final booking = ref.watch(
      merchantBookingProvider(widget.orderNo).select((state) => state.booking),
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return CarePageScaffold(
      title: messages.reviewTitle,
      bottomBar: CareBottomBar(
        wideButton: true,
        button: CarePrimaryButton(
          label: _submitting ? messages.submittingLabel : messages.submitReview,
          loading: _submitting,
          enabled: !_submitting && _rating > 0 && !_hasUploadingImage,
          onTap: _submit,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (booking != null) ...[
            _ReviewTargetCard(booking: booking, messages: messages),
            const SizedBox(height: PetSpacing.s3),
          ],
          _ReviewRatingRow(
            messages: messages,
            rating: _rating,
            reduceMotion: reduceMotion,
            onRatingChanged: _selectRating,
          ),
          const SizedBox(height: PetSpacing.s3),
          _ReviewFormCard(
            messages: messages,
            tags: _tags,
            content: _content,
            maxContentLength: _maxContentLength,
            images: _images,
            pickingImages: _pickingImages,
            onTagToggled: _toggleTag,
            onAddImage: _addImages,
            onRemoveImage: _removeImage,
            onRetryImage: _retryImage,
            onPreviewImage: _previewImage,
          ),
          const SizedBox(height: PetSpacing.s4),
        ],
      ),
    );
  }
}

/// 评价对象卡：门店头像 + 服务名 + 完成态 + 门店名 + 到店时间 / 宠物。
///
/// 头像优先用订单上的门店头像，没有就退到一枚珊瑚圆底的店铺图标——两种形态同尺寸，
/// 有图 / 无图的行高完全一致。
class _ReviewTargetCard extends StatelessWidget {
  const _ReviewTargetCard({required this.booking, required this.messages});

  final MerchantBooking booking;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final serviceName = booking.serviceName.trim();
    final storeName = booking.storeName.trim();
    final petName = booking.petName.trim();
    final timeLine = <String>[
      messages.appointmentLabel(booking.appointmentDate, booking.slotStart),
      if (petName.isNotEmpty) petName,
    ].where((item) => item.trim().isNotEmpty).join(' · ');
    return CareSurfaceCard(
      padding: const EdgeInsets.all(PetSpacing.s3),
      child: Row(
        children: <Widget>[
          _avatar(messages),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        serviceName.isEmpty
                            ? messages.reviewServiceFallback
                            : serviceName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.body,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    _ReviewDonePill(label: messages.reviewOrderDone),
                  ],
                ),
                if (storeName.isNotEmpty) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    storeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
                if (timeLine.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.clock,
                        size: 13,
                        color: PetColors.textTertiary,
                      ),
                      const SizedBox(width: PetSpacing.s1),
                      Expanded(
                        child: Text(
                          timeLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(MerchantMessages messages) {
    final fallback = Container(
      width: PetSizes.controlMedium,
      height: PetSizes.controlMedium,
      decoration: const BoxDecoration(
        color: PetColors.coralSoft,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Icon(LucideIcons.store, size: 24, color: PetColors.coral),
    );
    final url = booking.storeAvatarUrl.trim();
    if (url.isEmpty) return fallback;
    return MerchantStoreAvatar(
      avatarUrl: url,
      storeName: booking.storeName,
      messages: messages,
      size: PetSizes.controlMedium,
      fallback: fallback,
    );
  }
}

/// 订单摘要卡右上角的完成态胶囊：浅绿底 + 同族描边 + 加粗小字。
class _ReviewDonePill extends StatelessWidget {
  const _ReviewDonePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: PetColors.successSoft,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.successLine),
      ),
      child: Text(
        label,
        maxLines: 1,
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.success,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.fixed,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 评分行：五颗大星 + 星下短词（很差 / 较差 / 一般 / 满意 / 超赞）。
///
/// 每颗星是一个等宽触控列（`Expanded` + 40dp 星标），点哪颗就选到哪颗；未选是暖灰
/// 实心星 [PetColors.ratingIdle]，选中及之前的星是金色 [PetColors.rating]，当前选中的
/// 那档短词翻成珊瑚色。默认 0 星 = 全灰，底部「发布」同步置灰。
class _ReviewRatingRow extends StatelessWidget {
  const _ReviewRatingRow({
    required this.messages,
    required this.rating,
    required this.reduceMotion,
    required this.onRatingChanged,
  });

  final MerchantMessages messages;
  final int rating;
  final bool reduceMotion;
  final ValueChanged<int> onRatingChanged;

  @override
  Widget build(BuildContext context) {
    final turnDuration = reduceMotion ? Duration.zero : PetMotion.fast;
    return CareSurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s3,
      ),
      child: Row(
        children: <Widget>[
          for (var star = 1; star <= 5; star++)
            Expanded(
              child: PetPressable(
                borderRadius: PetRadius.control,
                onTap: () => onRatingChanged(star),
                semanticLabel: messages.reviewStarSemantic(star),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedScale(
                        scale: star == rating ? 1.06 : 1,
                        duration: turnDuration,
                        curve: Curves.easeOut,
                        child: Icon(
                          LucideIcons.star,
                          size: PetSizes.controlSmall,
                          color: star <= rating
                              ? PetColors.rating
                              : PetColors.ratingIdle,
                        ),
                      ),
                      const SizedBox(height: PetSpacing.s1),
                      AnimatedDefaultTextStyle(
                        duration: turnDuration,
                        style: TextStyle(
                          color: star == rating
                              ? PetColors.coral
                              : PetColors.textTertiary,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.single,
                          fontWeight: star == rating
                              ? PetTextWeight.heavy
                              : PetTextWeight.bold,
                        ),
                        child: Text(
                          messages.reviewStarLabel(star),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 评价表单卡：无边框大输入框 + 选填 / 字数 + 图片九宫格 + 总体印象标签 + 隐私说明。
///
/// 输入框不再画描边 / 填充：参考图里就是一大片白底灰字，靠占位文案引导用户；
/// 字数与「（选填）」压在同一行右下 / 左下；图片是 3 列缩略图 + 最后一格虚线
/// 「添加图片」；标签与隐私说明之间用发丝线分隔。
class _ReviewFormCard extends StatelessWidget {
  const _ReviewFormCard({
    required this.messages,
    required this.tags,
    required this.content,
    required this.maxContentLength,
    required this.images,
    required this.pickingImages,
    required this.onTagToggled,
    required this.onAddImage,
    required this.onRemoveImage,
    required this.onRetryImage,
    required this.onPreviewImage,
  });

  final MerchantMessages messages;
  final Set<String> tags;
  final TextEditingController content;
  final int maxContentLength;
  final List<_ReviewImageEntry> images;
  final bool pickingImages;
  final ValueChanged<String> onTagToggled;
  final VoidCallback onAddImage;
  final ValueChanged<_ReviewImageEntry> onRemoveImage;
  final ValueChanged<_ReviewImageEntry> onRetryImage;
  final ValueChanged<_ReviewImageEntry> onPreviewImage;

  @override
  Widget build(BuildContext context) {
    return CareSurfaceCard(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s3,
        PetSpacing.s4,
        PetSpacing.s3,
        PetSpacing.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: content,
            maxLength: maxContentLength,
            minLines: 6,
            maxLines: 10,
            textInputAction: TextInputAction.newline,
            cursorColor: PetColors.coral,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
            decoration: InputDecoration(
              hintText: messages.reviewContentHint,
              hintStyle: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              // 字数由输入框下方统一展示，InputDecorator 自带的计数器不再占位。
              counterText: '',
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          Row(
            children: <Widget>[
              _ReviewSectionHint(text: messages.reviewContentOptional),
              const Spacer(),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: content,
                builder: (context, value, _) => _ReviewSectionHint(
                  text: '${value.text.characters.length}/$maxContentLength',
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          _ReviewImageGrid(
            messages: messages,
            images: images,
            maxImages: MerchantApi.maxReviewImages,
            picking: pickingImages,
            onAdd: onAddImage,
            onRemove: onRemoveImage,
            onRetry: onRetryImage,
            onPreview: onPreviewImage,
          ),
          const _ReviewDivider(),
          _ReviewSectionHeader(
            title: messages.reviewTagsLabel,
            trailing: _ReviewSectionHint(
              text: messages.reviewTagsCount(messages.reviewTagOptions.length),
              fontSize: PetTextSize.label,
            ),
          ),
          const SizedBox(height: PetSpacing.s4),
          Wrap(
            spacing: PetSpacing.s2,
            runSpacing: PetSpacing.s2,
            children: <Widget>[
              for (final tag in messages.reviewTagOptions)
                MerchantPillChip(
                  label: tag,
                  selected: tags.contains(tag),
                  style: MerchantPillChipStyle.impression,
                  showSelectedCheck: true,
                  onTap: () => onTagToggled(tag),
                ),
            ],
          ),
          const _ReviewDivider(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                LucideIcons.lock,
                size: 14,
                color: PetColors.textTertiary,
              ),
              const SizedBox(width: PetSpacing.s1),
              Expanded(
                child: Text(
                  messages.reviewContentGuide,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 表单分区标题行：左标题，右侧挂提示 / 字数。
class _ReviewSectionHeader extends StatelessWidget {
  const _ReviewSectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          title,
          maxLines: 1,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.body,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const Spacer(),
        if (trailing != null) ...[
          const SizedBox(width: PetSpacing.s2),
          trailing!,
        ],
      ],
    );
  }
}

/// 分区标题右侧 / 输入框下方的弱提示文案（总数 / 选填 / 字数）。
class _ReviewSectionHint extends StatelessWidget {
  const _ReviewSectionHint({
    required this.text,
    this.fontSize = PetType.caption,
  });

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      textScaler: PetType.fixedTextScaler,
      style: TextStyle(
        color: PetColors.textTertiary,
        fontSize: fontSize,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.medium,
      ),
    );
  }
}

/// 表单段之间的发丝线：上下各留一档 16dp，视觉上把两段分开但不切碎卡片。
class _ReviewDivider extends StatelessWidget {
  const _ReviewDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: PetSpacing.s4),
      child: SizedBox(
        height: 1,
        child: ColoredBox(color: PetColors.taskSkinBorder),
      ),
    );
  }
}

/// 一张评价图片在上传生命周期里的三档状态。
enum _ReviewImageStage { uploading, uploaded, failed }

/// 评价页里一张图片的本地台账：压缩字节（预览 / 重试都用它）+ 上传阶段 + 服务端地址。
final class _ReviewImageEntry {
  _ReviewImageEntry(this.draft);

  final MerchantReviewImageDraft draft;
  _ReviewImageStage stage = _ReviewImageStage.uploading;
  String? imageUrl;
}

/// 评价图片九宫格：已有缩略图 + 最后一格虚线「添加图片」。
///
/// 3 列等宽，格子边长由可用宽度算出（`(width - 2 × gap) / 3`），因此 320 / 390 / 430
/// 三档宽度下都不会溢出；满 9 张后不再画添加格。
class _ReviewImageGrid extends StatelessWidget {
  const _ReviewImageGrid({
    required this.messages,
    required this.images,
    required this.maxImages,
    required this.picking,
    required this.onAdd,
    required this.onRemove,
    required this.onRetry,
    required this.onPreview,
  });

  final MerchantMessages messages;
  final List<_ReviewImageEntry> images;
  final int maxImages;
  final bool picking;
  final VoidCallback onAdd;
  final ValueChanged<_ReviewImageEntry> onRemove;
  final ValueChanged<_ReviewImageEntry> onRetry;
  final ValueChanged<_ReviewImageEntry> onPreview;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = PetSpacing.s2;
        final tile = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final image in images)
              SizedBox(
                width: tile,
                height: tile,
                child: _ReviewImageTile(
                  messages: messages,
                  image: image,
                  tileSize: tile,
                  onRemove: () => onRemove(image),
                  onRetry: () => onRetry(image),
                  onPreview: () => onPreview(image),
                ),
              ),
            if (images.length < maxImages)
              SizedBox(
                width: tile,
                height: tile,
                child: _ReviewAddImageTile(
                  messages: messages,
                  picking: picking,
                  onTap: onAdd,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 单张缩略图：上传中转圈、失败盖「重试」遮罩、右上角删除；其余时候点开大图。
class _ReviewImageTile extends StatelessWidget {
  const _ReviewImageTile({
    required this.messages,
    required this.image,
    required this.tileSize,
    required this.onRemove,
    required this.onRetry,
    required this.onPreview,
  });

  final MerchantMessages messages;
  final _ReviewImageEntry image;
  final double tileSize;
  final VoidCallback onRemove;
  final VoidCallback onRetry;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final uploading = image.stage == _ReviewImageStage.uploading;
    final failed = image.stage == _ReviewImageStage.failed;
    // 缩略图按格子的物理像素宽解码：9 张 1440px 原图同时按原尺寸解码会吃掉几十 MB。
    final decodeWidth = (tileSize * MediaQuery.devicePixelRatioOf(context))
        .round();
    final overlay = uploading
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(PetColors.onCoral),
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                LucideIcons.refreshCw,
                size: 22,
                color: PetColors.onCoral,
              ),
              const SizedBox(height: 2),
              Text(
                messages.reviewImageRetry,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.sm),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.memory(
            image.draft.bytes,
            fit: BoxFit.cover,
            cacheWidth: decodeWidth,
            gaplessPlayback: true,
          ),
          PetPressable(
            borderRadius: PetRadius.sm,
            onTap: failed ? onRetry : onPreview,
            semanticLabel: failed
                ? messages.reviewImageRetry
                : messages.reviewImagePreview,
            child: const SizedBox.expand(),
          ),
          if (uploading || failed)
            IgnorePointer(
              child: ColoredBox(
                color: PetColors.mediaCaptionScrim,
                child: Center(child: overlay),
              ),
            ),
          Positioned(
            top: 0,
            right: 0,
            child: PetPressable(
              borderRadius: PetRadius.round,
              onTap: onRemove,
              semanticLabel: messages.reviewImageRemove,
              child: SizedBox(
                width: PetSizes.controlSmall,
                height: PetSizes.controlSmall,
                child: Center(
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: PetColors.mediaCaptionScrim,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.x,
                      size: 14,
                      color: PetColors.onCoral,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 九宫格最后一格：虚线珊瑚边 + 浅底 +「添加图片」。
class _ReviewAddImageTile extends StatelessWidget {
  const _ReviewAddImageTile({
    required this.messages,
    required this.picking,
    required this.onTap,
  });

  final MerchantMessages messages;
  final bool picking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CareDashedBorder(
      radius: PetRadius.sm,
      color: PetColors.coralLine,
      child: PetPressable(
        borderRadius: PetRadius.sm,
        onTap: onTap,
        semanticLabel: messages.reviewAddImage,
        child: Container(
          decoration: BoxDecoration(
            color: PetColors.taskSkinSurfaceMuted,
            borderRadius: BorderRadius.circular(PetRadius.sm),
          ),
          alignment: Alignment.center,
          child: picking
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(PetColors.coral),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      LucideIcons.imagePlus,
                      size: 26,
                      // 与下方「添加图片」同色：珊瑚压浅绿底偏“告警红”，
                      // 这格是中性占位，不抢评分 / 标签的视线。
                      color: PetColors.textSecondary,
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      messages.reviewAddImage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 全屏看大图：黑底 + 双指缩放，点任意处或右上角叉号关闭。
class _ReviewImagePreview extends StatelessWidget {
  const _ReviewImagePreview({
    required this.bytes,
    required this.closeLabel,
    required this.onClose,
  });

  final Uint8List bytes;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: InteractiveViewer(
                maxScale: 3,
                child: Center(
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: PetSpacing.s2,
            right: PetSpacing.s3,
            child: PetPressable(
              borderRadius: PetRadius.round,
              onTap: onClose,
              semanticLabel: closeLabel,
              child: Container(
                width: PetSizes.controlSmall,
                height: PetSizes.controlSmall,
                decoration: const BoxDecoration(
                  color: PetColors.mediaCaptionScrim,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.x,
                  size: 20,
                  color: PetColors.onCoral,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
