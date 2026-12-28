// 摄像头喂食器详情页的「每日精彩」区块。
//
// 2026-11-16 用户口径（附参考图）：播放器卡片下面新增「每日精彩」，点卡片进竖屏
// 播放页。
// 2026-11-17 用户口径（逐字）：「然后每日精彩组件，只保留最新生成的最后一个」
// ——区块卡片区只展示**最新生成**的 1 条云回看视频（原口径是每天最多 3 条最精彩
// 的横滑卡），多条的浏览改走「更多」。
// 2026-11-17 用户口径（逐字）：「每日精彩旁边的更多，点击后，应该是一个每日精彩
// 的视频的列表，列表一行放2个，按时间倒序排放即可」——「更多」不再直接进竖屏
// 播放页，改为进「每日精彩」视频列表页（见
// `devices_feeder_daily_highlights_list_page.dart`）。
// 视频来源与「今日吃播」同一份云回看事件（`GET /coalballpet/devices/events`，
// 平台事件存储版），不新增后端接口。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../device/camera_event_models.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_network_image.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 「每日精彩」区块：标题行（含「更多」）+ 横向可滚动的视频卡片。
///
/// 云回看接口没有数据（加载中 / 空结果 / 失败）时区块照常渲染：内容区换成一张
/// 占位卡，标题与「更多」入口始终可用。
class FeederDailyHighlights extends StatelessWidget {
  const FeederDailyHighlights({
    super.key,
    required this.highlights,
    required this.messages,
    required this.onMore,
    required this.onPlay,
    this.loading = false,
    this.failed = false,
    this.onRetry,
  });

  /// 区块卡片区要展示的事件（2026-11-17 起只有「最新生成」的 1 条）。
  final List<CameraEvent> highlights;
  final DeviceMessageCatalog messages;

  /// 「更多」：进「每日精彩」视频列表页（2026-11-25 起纯列表排列：一行一条、
  /// 按录制时间倒序）。
  final VoidCallback onMore;

  /// 点卡片：进竖屏播放页，从这条云回看视频开始播。
  final ValueChanged<CameraEvent> onPlay;

  /// 云回看事件是否还在加载。
  final bool loading;

  /// 云回看事件是否加载失败。
  final bool failed;

  /// 失败后的重试回调（无失败 / 无回调时占位卡不可点）。
  final VoidCallback? onRetry;

  /// 卡片外框宽（参考图里一张卡约半个屏宽，横向可扫出第 2、3 条）。
  static const double _cardWidth = 208;

  /// 缩略图 16:9 + 白框内边距。
  static const double _thumbHeight = _cardWidth * 9 / 16;
  static const double _cardHeight = _thumbHeight + PetSpacing.s2 * 2;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    messages.dailyHighlightsTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    // 与下方「今日吃播」标题同一档（18 / 1.25 / w700）。
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                DeviceTapTarget(
                  key: const ValueKey('feeder-daily-highlights-more'),
                  onTap: onMore,
                  semanticLabel: messages.dailyHighlightsMoreSemantics,
                  borderRadius: PetRadius.xs,
                  pressedColor: PetColors.peach,
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: PetSpacing.s2,
                        right: PetSpacing.s1,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            messages.dailyHighlightsMore,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.textNeutral,
                              fontSize: PetTextSize.label,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const PetChevron(
                            height: 12,
                            strokeWidth: 1.2,
                            color: PetColors.textNeutralTertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PetSpacing.s2),
          SizedBox(
            height: _cardHeight,
            child: highlights.isEmpty
                ? _DailyHighlightsEmptyCard(
                    messages: messages,
                    loading: loading,
                    failed: failed,
                    onRetry: onRetry,
                  )
                : ListView.separated(
                    key: const ValueKey('feeder-daily-highlights-list'),
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: highlights.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: PetSpacing.s3),
                    itemBuilder: (context, index) => FeederDailyHighlightCard(
                      event: highlights[index],
                      width: _cardWidth,
                      thumbHeight: _thumbHeight,
                      messages: messages,
                      onTap: onPlay,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 单条精彩视频卡：白框 + 云抓图封面 + 播放角标 + 录制日期。
///
/// 详情页「每日精彩」区块与「更多」进的视频列表页共用这一张卡（列表页两列网格
/// 只是换个 `width` / `thumbHeight`，视觉不另起一套）。
class FeederDailyHighlightCard extends StatelessWidget {
  const FeederDailyHighlightCard({
    super.key,
    required this.event,
    required this.width,
    required this.thumbHeight,
    required this.messages,
    required this.onTap,
  });

  final CameraEvent event;
  final double width;
  final double thumbHeight;
  final DeviceMessageCatalog messages;
  final ValueChanged<CameraEvent> onTap;

  @override
  Widget build(BuildContext context) {
    final recordedAt = event.startUtc.toLocal();
    final imageUrl = event.imageUrl.trim();
    return SizedBox(
      width: width,
      child: DeviceTapTarget(
        onTap: () => onTap(event),
        semanticLabel: messages.dailyHighlightsPlaySemantics(recordedAt),
        borderRadius: PetRadius.card,
        color: PetColors.surface,
        pressedColor: PetColors.peach,
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.deviceCardShell,
        child: Padding(
          padding: const EdgeInsets.all(PetSpacing.s2),
          child: ClipRRect(
            // 外框圆角减去内边距，缩略图与白框的圆角同心。
            borderRadius: BorderRadius.circular(PetRadius.sm),
            child: SizedBox(
              height: thumbHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PetNetworkImage(
                    url: imageUrl,
                    decodeWidth: 640,
                    fallback: const _HighlightCoverFallback(),
                    loadingFallback: const _HighlightCoverFallback(),
                  ),
                  // 底部压暗一层，保证「录制时间」在亮画面上也读得清。
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [
                          Color(0x00000000),
                          PetColors.mediaCaptionScrim,
                        ],
                      ),
                    ),
                  ),
                  const Center(child: _HighlightPlayBadge()),
                  Positioned(
                    left: PetSpacing.s2,
                    right: PetSpacing.s2,
                    bottom: PetSpacing.s2,
                    child: Text(
                      messages.dailyHighlightsRecordedAt(recordedAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 没有带视频的事件时的占位卡：区块照常展示（加载中 / 空 / 失败三态）。
///
/// 用户口径（2026-11-16）：「回看接口没有数据返回也要有每日精彩的组件显示，
/// 只不过没有视频而已」——区块标题与「更多」始终在，内容区用一张白卡说明当前状态。
class _DailyHighlightsEmptyCard extends StatelessWidget {
  const _DailyHighlightsEmptyCard({
    required this.messages,
    required this.loading,
    required this.failed,
    this.onRetry,
  });

  final DeviceMessageCatalog messages;
  final bool loading;
  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final retryable = failed && onRetry != null;
    final content = Center(child: _buildContent());
    if (retryable) {
      return DeviceTapTarget(
        key: const ValueKey('feeder-daily-highlights-retry'),
        onTap: onRetry!,
        semanticLabel:
            '${messages.dailyHighlightsLoadFailed} · ${messages.tapToRetryLabel}',
        borderRadius: PetRadius.card,
        color: PetColors.surface,
        pressedColor: PetColors.peach,
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.deviceCardShell,
        child: content,
      );
    }
    return Container(
      key: const ValueKey('feeder-daily-highlights-empty'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: PetShadows.deviceCardShell,
      ),
      child: content,
    );
  }

  Widget _buildContent() {
    if (loading) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: PetColors.coral,
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Text(
            messages.dailyHighlightsLoading,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textNeutral,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      );
    }
    if (failed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            messages.dailyHighlightsLoadFailed,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 2),
            Text(
              messages.tapToRetryLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.coralDeep,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ],
      );
    }
    // 用户口径（2026-11-16）：空态只留一句主文案——去掉小狗贴纸图标，也去掉
    // 「有活动后会自动出现在这里」这句补充说明；主文案本身压到浅灰
    // （[PetColors.textNeutralTertiary]，与原先那句补充说明同一档），把视觉重心让给
    // 上方的视频区，不再像标题一样抢眼。
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s4),
      child: Text(
        messages.dailyHighlightsEmptyTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.textNeutralTertiary,
          fontSize: PetTextSize.label,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}

/// 封面没有云抓图 / 加载中时的占位：深色底 + 摄像机图形。
class _HighlightCoverFallback extends StatelessWidget {
  const _HighlightCoverFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: PetColors.text,
      child: Center(
        child: Icon(
          LucideIcons.video,
          size: PetIconSize.base,
          color: Color(0xB3FFFFFF),
        ),
      ),
    );
  }
}

/// 封面中央的播放角标（灰底白三角，与全 App 视频播放按钮同口径）。
class _HighlightPlayBadge extends StatelessWidget {
  const _HighlightPlayBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: PetColors.mediaPlayBadgeScrim,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x8CFFFFFF)),
      ),
      child: const Icon(LucideIcons.play, size: 24, color: PetColors.onCoral),
    );
  }
}
