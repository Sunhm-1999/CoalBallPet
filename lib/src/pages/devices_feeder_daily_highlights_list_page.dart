// 每日精彩 · 视频列表页。
//
// 2026-11-17 用户口径（逐字）：「每日精彩旁边的更多，点击后，应该是一个每日精彩
// 的视频的列表，列表一行放2个，按时间倒序排放即可」——喂食器详情页「每日精彩」
// 区块右上角的「更多」不再直接进竖屏播放页，而是进本页；点其中一条仍进竖屏
// 播放页，从这条开始播（顺序与列表一致，可继续上下滑）。
//
// 2026-11-25 用户口径（逐字）：「就进入一个纯列表排列的页面就好了，暂时不要分组」
// ——版式从「一行 2 个的封面卡网格」改成**纯列表排列**：一行一条、卡片占满内容
// 宽，仍按录制时间倒序、暂不按天分组。
//
// 数据与区块同源（喂食器详情页当天整份精彩列表），本页不发请求、不再挑「精彩度」，
// 只按时间倒序铺开；封面卡复用区块里的 [FeederDailyHighlightCard]。

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/camera_event_models.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_aurora_scaffold.dart';
import 'devices_common.dart';
import 'devices_feeder_daily_highlights.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

/// 「每日精彩」视频列表页：一行一条的纯列表，按录制时间倒序。
class FeederDailyHighlightsListPage extends ConsumerWidget {
  const FeederDailyHighlightsListPage({
    super.key,
    required this.highlights,
    required this.onPlay,
  });

  /// 当天带云回看视频的事件（详情页整份精彩列表，未截断；本页自己按时间倒序）。
  final List<CameraEvent> highlights;

  /// 点某张卡：进竖屏播放页，参数是**本页倒序后的列表**与这张卡的下标，
  /// 上下滑动的顺序与列表一致。
  final void Function(List<CameraEvent> highlights, int index) onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    // 接口按时间倒序返回事件，但这里不依赖上游顺序：显式排一次，保证列表口径
    // 就是「按时间倒序」（最新录制的在最上面）。
    final ordered = [...highlights]
      ..sort((a, b) => b.startUtc.compareTo(a.startUtc));
    return PetAuroraScaffold(
      key: const ValueKey('feeder-daily-highlights-list-page'),
      appBar: DeviceSettingsAppBar(
        title: messages.dailyHighlightsTitle,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: SafeArea(top: false, child: _buildBody(messages, ordered)),
    );
  }

  Widget _buildBody(DeviceMessageCatalog messages, List<CameraEvent> ordered) {
    // 入口处已经拦掉空列表（加载中 / 失败 / 当天没有视频都不进本页）；这里只做
    // 一次兜底，避免直接构造本页时出现空白页。
    if (ordered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(PetSpacing.s6),
          child: Text(
            messages.dailyHighlightsEmptyTitle,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textNeutralTertiary,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, PetLayout.contentMaxWidth);
        // 纯列表排列（2026-11-25）：一行一条，卡片占满内容宽（左右各 16 内边距）；
        // 缩略图仍 16:9，卡片高 = 缩略图 + 白框上下内边距（与区块卡的算式同一份）。
        final itemWidth = width - PetSpacing.s4 * 2;
        final thumbHeight = itemWidth * 9 / 16;
        return Center(
          child: SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: ListView.separated(
              key: const ValueKey('feeder-daily-highlights-list-page-items'),
              padding: const EdgeInsets.fromLTRB(
                PetSpacing.s4,
                PetSpacing.s3,
                PetSpacing.s4,
                PetSpacing.s6,
              ),
              itemCount: ordered.length,
              separatorBuilder: (_, _) => const SizedBox(height: PetSpacing.s3),
              itemBuilder: (context, index) => FeederDailyHighlightCard(
                event: ordered[index],
                width: itemWidth,
                thumbHeight: thumbHeight,
                messages: messages,
                onTap: (_) => onPlay(ordered, index),
              ),
            ),
          ),
        );
      },
    );
  }
}
