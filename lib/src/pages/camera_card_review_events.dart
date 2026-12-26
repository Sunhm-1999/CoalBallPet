import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../camera/camera_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_network_image.dart';
import 'camera_card_review_models.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 卡回看「事件录像」列表。
///
/// 白底、按小时分组（最新在上），点击事件即可播放。
class PlaybackEventList<T extends PlaybackEventRow> extends StatelessWidget {
  const PlaybackEventList({
    super.key,
    required this.events,
    required this.playingEventId,
    required this.onTapEvent,
    required this.emptyCopy,
    this.loading = false,
    this.title,
    this.total,
    this.bottomPadding = 24,
    this.onLoadMore,
    this.moreLoading = false,
    this.messages = const CameraMessageCatalog.chinese(),
  });

  final List<T> events;
  final String? playingEventId;
  final ValueChanged<T> onTapEvent;
  final String emptyCopy;
  final bool loading;
  final String? title;

  /// 事件总数（来自接口 `total`，不受分页影响）；为空时回退到已加载条数。
  final int? total;

  final double bottomPadding;

  /// 滚动接近底部时触发下一页加载；为 null 时不监听滚动。
  final VoidCallback? onLoadMore;

  /// 下一页事件是否加载中（列表底部展示加载指示）。
  final bool moreLoading;

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final groups = <int, List<T>>{};
    for (final event in events) {
      groups.putIfAbsent(event.time.hour, () => []).add(event);
    }
    final hours = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    final rows = <_EventRowItem<T>>[];
    for (final hour in hours) {
      rows.add(_EventRowItem<T>.header(hour));
      rows.addAll(
        groups[hour]!.map(_EventRowItem<T>.event).toList(growable: false),
      );
    }

    return Column(
      children: [
        // 2026-11-25 用户口径（逐字）：「事件录像的标题不应该在滚动条卡片里面，
        // 在外部」——标题原先铺了一块与事件列表同色的白底，视觉上与下面那张白色
        // 事件卡连成一体；现在去掉白底，标题单独落在页面背景上（列表仍是白卡）。
        SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              title ?? messages.eventClipsTitle(total ?? events.length),
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.bodyLarge,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ),
        Expanded(
          child: loading
              ? const _PlaybackLoadingState()
              : events.isEmpty
              ? _PlaybackEmptyState(copy: emptyCopy)
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (onLoadMore == null) return false;
                    final metrics = notification.metrics;
                    if (metrics.maxScrollExtent <= 0) return false;
                    if (metrics.pixels >= metrics.maxScrollExtent - 200) {
                      onLoadMore?.call();
                    }
                    return false;
                  },
                  child: ListView.builder(
                    key: const ValueKey('camera-card-review-event-list'),
                    padding: EdgeInsets.only(bottom: bottomPadding),
                    itemCount: rows.length + (moreLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (moreLoading && index == rows.length) {
                        return const _EventListMoreLoading();
                      }
                      final row = rows[index];
                      return switch (row) {
                        _EventRowItem(:final isHeader, :final hour) =>
                          isHeader
                              ? _HourGroupHeader(hour: hour)
                              : _PlaybackEventRow(
                                  event: row.event!,
                                  playing: row.event!.id == playingEventId,
                                  onTap: () => onTapEvent(row.event!),
                                ),
                      };
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _EventListMoreLoading extends StatelessWidget {
  const _EventListMoreLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: SizedBox.square(
          key: ValueKey('camera-card-review-event-list-more-loading'),
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

final class _EventRowItem<T extends PlaybackEventRow> {
  const _EventRowItem._({
    required this.isHeader,
    required this.hour,
    this.event,
  });

  factory _EventRowItem.header(int hour) =>
      _EventRowItem<T>._(isHeader: true, hour: hour);

  factory _EventRowItem.event(T event) =>
      _EventRowItem<T>._(isHeader: false, hour: event.time.hour, event: event);

  final bool isHeader;
  final int hour;
  final T? event;
}

class _HourGroupHeader extends StatelessWidget {
  const _HourGroupHeader({required this.hour});

  final int hour;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: PetColors.onCoral,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Text(
            '${twoDigits(hour)}:00',
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.label,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(height: 1, color: PetColors.playbackDivider),
          ),
        ],
      ),
    );
  }
}

class _PlaybackEventRow<T extends PlaybackEventRow> extends StatelessWidget {
  const _PlaybackEventRow({
    required this.event,
    required this.playing,
    required this.onTap,
  });

  final T event;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titleColor = playing ? PetColors.playbackAccent : PetColors.text;
    return DecoratedBox(
      key: ValueKey('camera-card-review-event-${event.id}'),
      decoration: BoxDecoration(
        color: playing ? PetColors.playbackAccentSoft : Colors.white,
        border: playing
            ? const Border(
                left: BorderSide(color: PetColors.playbackAccent, width: 3),
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 96,
                    height: 72,
                    child: PetNetworkImage(
                      url: event.imageUrl,
                      fallback: const _EventImagePlaceholder(),
                      width: 96,
                      height: 72,
                      fit: BoxFit.cover,
                      decodeWidth: 192,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textScaler: deviceTextScaler,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: PetTextSize.cardTitle,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.medium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${twoDigits(event.time.hour)}:'
                        '${twoDigits(event.time.minute)}:'
                        '${twoDigits(event.time.second)}',
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.label,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaybackLoadingState extends StatelessWidget {
  const _PlaybackLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox.square(
        key: ValueKey('camera-card-review-events-loading'),
        dimension: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: PetColors.playbackAccent,
        ),
      ),
    );
  }
}

class _EventImagePlaceholder extends StatelessWidget {
  const _EventImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: PetColors.playbackTrack,
      child: ComicIcon(
        LucideIcons.image,
        size: 22,
        color: PetColors.textTertiary,
      ),
    );
  }
}

class _PlaybackEmptyState extends StatelessWidget {
  const _PlaybackEmptyState({required this.copy});

  final String copy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        copy,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          // 2026-11-25 用户口径（逐字）：「暂无事件录像的文案怎么不是黑色的，
          // 看不清」——原来取三级灰，落在页面背景上太淡；改成主文字色。
          color: PetColors.text,
          fontSize: PetTextSize.label,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.medium,
        ),
      ),
    );
  }
}

/// 云回看事件列表（真实平台事件）。
///
/// 顶部标题条带云标识与事件计数；正在播放的事件以高亮描述条置顶；
/// 事件行以「真实抓图 + 播放角标 + 标题 + 时间」的卡片形式排列，
/// 与存储卡模式按小时分组的紧凑行区分开。
///
/// 数据来自 `GET /furball_home/devices/events`（`withCover=true`）：加载中 /
/// 加载失败 / 当天没有事件都有独立状态，不再用本地伪随机事件填充。
class CloudPlaybackEventList extends StatelessWidget {
  const CloudPlaybackEventList({
    super.key,
    required this.events,
    required this.playingEventId,
    required this.onTapEvent,
    required this.emptyCopy,
    required this.title,
    this.playingEvent,
    this.loading = false,
    this.failureCopy,
    this.onRetry,
    this.bottomPadding = 24,
    this.messages = const CameraMessageCatalog.chinese(),
  });

  final List<CloudPlaybackEvent> events;
  final String? playingEventId;

  /// 当前正在播放的事件；为空时顶部不展示「正在播放」条。
  final CloudPlaybackEvent? playingEvent;
  final ValueChanged<CloudPlaybackEvent> onTapEvent;
  final String emptyCopy;
  final String title;

  /// 事件列表加载中（首次进入云回看 / 切换日期）。
  final bool loading;

  /// 事件列表加载失败文案；非空时优先于空态展示。
  final String? failureCopy;

  final VoidCallback? onRetry;
  final double bottomPadding;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _CloudListHeader(title: title, messages: messages),
        if (playingEvent != null)
          _CloudPlayingStrip(event: playingEvent!, messages: messages),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (loading) return const _PlaybackLoadingState();
    final failure = failureCopy;
    if (failure != null) {
      return _CloudListFailure(
        copy: failure,
        retryLabel: messages.retryLabel,
        onRetry: onRetry,
      );
    }
    if (events.isEmpty) return _PlaybackEmptyState(copy: emptyCopy);
    return ListView.builder(
      key: const ValueKey('camera-card-review-cloud-event-list'),
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        return _CloudPlaybackEventCard(
          event: event,
          playing: event.id == playingEventId,
          onTap: () => onTapEvent(event),
          messages: messages,
        );
      },
    );
  }
}

/// 云回看事件列表加载失败：文案 + 重试。
class _CloudListFailure extends StatelessWidget {
  const _CloudListFailure({
    required this.copy,
    required this.retryLabel,
    this.onRetry,
  });

  final String copy;
  final String retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ComicIcon(
            LucideIcons.cloudOff,
            size: 26,
            color: PetColors.textTertiary,
          ),
          const SizedBox(height: 8),
          Text(
            copy,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              key: const ValueKey('camera-card-review-cloud-events-retry'),
              behavior: HitTestBehavior.opaque,
              onTap: onRetry,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Text(
                  retryLabel,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.cloudBrand,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 云回看列表标题条：云标识 + 「云回看事件（N条）」 + 云存储角标。
class _CloudListHeader extends StatelessWidget {
  const _CloudListHeader({required this.title, required this.messages});

  final String title;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: PetColors.onCoral,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: PetColors.cloudBrandSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const ComicIcon(
              LucideIcons.cloud,
              size: 17,
              color: PetColors.cloudBrand,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.bodyLarge,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: PetColors.cloudBrand.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              messages.cloudStorageLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.cloudBrand,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 正在播放的云回看事件高亮条。
class _CloudPlayingStrip extends StatelessWidget {
  const _CloudPlayingStrip({required this.event, required this.messages});

  final CloudPlaybackEvent event;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 2026-11-27：顶部播放条去掉整条珊瑚底，只留信息与一条暖发丝分隔。
    return Container(
      key: const ValueKey('cloud-playback-now-playing'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: PetColors.hairlineWarm)),
      ),
      child: Row(
        children: [
          const ComicIcon(
            LucideIcons.audioLines,
            size: 16,
            color: PetColors.cloudBrand,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              messages.nowPlayingLabel(event.title),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${twoDigits(event.time.hour)}:'
            '${twoDigits(event.time.minute)}:'
            '${twoDigits(event.time.second)}',
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.cloudBrand,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 云回看事件卡片：左侧真实抓图缩略图 + 播放角标，右侧标题 + 时间 + 云回看标识。
class _CloudPlaybackEventCard extends StatelessWidget {
  const _CloudPlaybackEventCard({
    required this.event,
    required this.playing,
    required this.onTap,
    required this.messages,
  });

  final CloudPlaybackEvent event;
  final bool playing;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框（不再铺浅珊瑚底）。
    return Container(
      key: ValueKey('camera-card-review-cloud-event-${event.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: playing
            ? PetListSelectStyle.border
            : Border.all(color: const Color(0xFFF1E7DF)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 126,
                    height: 72,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PetNetworkImage(
                          url: event.imageUrl,
                          decodeWidth: 252,
                          fallback: const _CloudEventCoverPlaceholder(),
                          loadingFallback: const _CloudEventCoverPlaceholder(),
                        ),
                        if (event.hasVideo)
                          Center(
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  width: 1.4,
                                ),
                              ),
                              child: const ComicIcon(
                                LucideIcons.play,
                                size: 20,
                                color: PetColors.onCoral,
                              ),
                            ),
                          )
                        else
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Container(
                              key: const ValueKey(
                                'camera-card-review-cloud-event-no-video',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                messages.noCloudVideoLabel,
                                textScaler: deviceTextScaler,
                                style: const TextStyle(
                                  color: PetColors.onCoral,
                                  fontSize: PetTextSize.micro,
                                  height: PetTextHeight.title,
                                  fontWeight: PetTextWeight.medium,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textScaler: deviceTextScaler,
                              style: TextStyle(
                                color: playing
                                    ? PetColors.text
                                    : PetColors.text,
                                fontSize: PetTextSize.cardTitle,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.medium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const ComicIcon(
                            LucideIcons.clock,
                            size: 14,
                            color: PetColors.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${twoDigits(event.time.hour)}:'
                              '${twoDigits(event.time.minute)}:'
                              '${twoDigits(event.time.second)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: deviceTextScaler,
                              style: const TextStyle(
                                color: PetColors.textSecondary,
                                fontSize: PetTextSize.label,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.medium,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const ComicIcon(
                            LucideIcons.cloud,
                            size: 13,
                            color: PetColors.cloudBrand,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            messages.cloudPlaybackLabel,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.cloudBrand,
                              fontSize: PetTextSize.micro,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.bold,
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
      ),
    );
  }
}

/// 云回看事件缩略图占位：无抓图或加载失败。
class _CloudEventCoverPlaceholder extends StatelessWidget {
  const _CloudEventCoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFF3E9E1),
      child: ComicIcon(
        LucideIcons.video,
        size: 26,
        color: PetColors.textTertiary,
      ),
    );
  }
}
