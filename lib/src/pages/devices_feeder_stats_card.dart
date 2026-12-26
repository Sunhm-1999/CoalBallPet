// 喂食记录页顶部「近 7 天喂养」概览卡（记录列表上方的统计入口）。
//
// 2026-11-19 用户口径：在喂食记录页里设计统计界面，数据结合喂食器的记录
// （次数 / 克数 / 计划与手动 / 跳过 / 碗内余粮），并且「可以专门为喂食记录统计
// 增加接口」。因此这里与「喂养统计」页共用一份统计接口数据
// （`FeedingStatsReport`，数据源见 `device/feeding_stats_api.dart`，生产链路走
// `RemoteFeedingStatsRepository`：后端已发布统计接口）。
//
// 视觉沿用设备族的既有语言：
// * 卡面与记录面板同一块白面（[DeviceCarePanel]：暖描边 + 20 圆角 + 柔影）；
// * 主色只用品牌珊瑚一族（今日柱珊瑚渐变、其余柱浅珊瑚），不引入新色板；
// * 数字用 token 字号 + 等宽数字（tabular figures）；加载态与有数据态同高。
//
// 整卡可点：点进「喂养统计」页看完整分析（趋势 / 计划完成率 / 时段）。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/feeding_stats.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/feeding_stats_legend_dot.dart';
import '../widgets/pet_chevron.dart';
import 'devices_common.dart';
import 'devices_feeding_stats_controller_notifier.dart';

/// 概览区的固定竖向节奏（加载 / 空 / 有数据三态共用，避免切换时卡片高度跳动）。
///
/// 柱子顶上一行是**当天的克数**、柱底一行是「周几」：2026-11-19 用户口径
/// 「不要在底部啊，放柱子的顶部啊」——数值贴着各自的柱顶走，不再在底部排一行。
/// 峰值那根柱正好顶满柱区，它的数值就落在这条 16dp 的预留带上。
const double _barValueHeight = 14;
const double _barValueGap = 2;

/// 柱区上方为柱顶数值预留的高度（14 的行高 + 2 的空隙）。
const double _barValueBand = _barValueHeight + _barValueGap;
const double _barAreaHeight = 58;
const double _weekdayHeight = 14;
const double _weekdayGap = 4;
const double _chartHeight =
    _barValueBand + _barAreaHeight + _weekdayGap + _weekdayHeight;

/// 柱宽占列宽的比例：7 根柱之间留白充足，窄屏也不挤成一片色块。
const double _barWidthFactor = 0.62;

/// y 轴刻度列宽（能放下「120 g」这种三位数 + 单位，再长由 FittedBox 缩）。
const double _yAxisWidth = 30;

/// y 轴刻度文字行高（与周几标签同一档 micro 字号）。
const double _axisTickHeight = 14;

/// y 轴整列占宽 = 刻度列 + 两侧 4dp 间隙 + 1dp 轴丝（有数据 / 加载态共用）。
const double _yAxisGutter = _yAxisWidth + 1 + PetSpacing.s1 * 2;

/// 有出粮的那天最矮的柱高（几乎看不见的极少克数也要留出一截）。
const double _minBarHeight = 6;

/// 没有出粮的那天只留一截「空档」底座，和空白区分开。
const double _emptyBarHeight = 3;

/// 手动喂食图例点的浅色（与今日柱同一族、只降一档亮度）。
const Color _manualLegendFace = PetColors.coralLine;

/// 喂食记录页顶部的「近 7 天喂养」概览卡。
///
/// [onOpenDetails] 打开「喂养统计」页；[license] 为空或没有统计源时整块不出现。
class FeederFeedingStatsCard extends ConsumerStatefulWidget {
  const FeederFeedingStatsCard({
    super.key,
    required this.license,
    required this.onOpenDetails,
  });

  final String license;

  /// 点击整卡（或标题旁的箭头）进入完整统计页。
  final VoidCallback onOpenDetails;

  @override
  ConsumerState<FeederFeedingStatsCard> createState() =>
      _FeederFeedingStatsCardState();
}

class _FeederFeedingStatsCardState
    extends ConsumerState<FeederFeedingStatsCard> {
  bool _requested = false;

  FeedingStatsQuery get _query =>
      (license: widget.license, range: FeedingStatsRange.week);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant FeederFeedingStatsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.license == widget.license) return;
    _requested = false;
    _load();
  }

  /// 首帧后触发一次统计；控制器按查询键幂等，重复挂载只发一轮请求。
  void _load() {
    if (_requested) return;
    _requested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(feedingStatsStateProvider(_query).notifier).load());
    });
  }

  void _retry() {
    unawaited(ref.read(feedingStatsStateProvider(_query).notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final state = ref.watch(feedingStatsStateProvider(_query));
    final report = state.report;

    // 没有统计源 / 服务端回了空窗口：整块不出现，也不留空白占位。
    if (report == null && state.loaded && state.failure == null) {
      return const SizedBox.shrink();
    }
    if (report != null && report.days.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget body;
    if (report == null) {
      body = state.failure == null ? _skeleton(messages) : _failure(messages);
    } else if (report.isEmpty) {
      body = _empty(messages, report);
    } else {
      body = _content(messages, report);
    }
    return Padding(
      // 水平内距与记录面板一致（页面统一 18）。
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: DeviceTapTarget(
        onTap: widget.onOpenDetails,
        semanticLabel: messages.feedingStatsOpenDetails,
        borderRadius: PetRadius.card,
        pressedColor: PetColors.peach.withValues(alpha: 0.6),
        child: DeviceCarePanel(
          key: const ValueKey('feeder-feeding-stats'),
          padding: const EdgeInsets.fromLTRB(
            PetSpacing.s4,
            PetSpacing.s3 + 2,
            PetSpacing.s4,
            PetSpacing.s3,
          ),
          child: body,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 有数据
  // ---------------------------------------------------------------------------

  Widget _content(DeviceMessageCatalog messages, FeedingStatsReport report) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(messages, report),
        const SizedBox(height: PetSpacing.s3 - 2),
        _chart(messages, report),
        const SizedBox(height: PetSpacing.s2 + 2),
        _footer(messages, report),
      ],
    );
  }

  Widget _header(DeviceMessageCatalog messages, FeedingStatsReport report) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      messages.feedingStatsTitle,
                      textScaler: deviceTextScaler,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.cardTitle,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  // 「›」提示整卡可点，进完整统计页。
                  const PetChevron(height: 11, color: PetColors.textWarmMuted),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                _subtitle(messages, report),
                textScaler: deviceTextScaler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.micro + 1,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ],
          ),
        ),
        if (report.totalFeeds > 0) ...[
          const SizedBox(width: PetSpacing.s2),
          _heroGrams(messages, report.totalGrams),
        ],
      ],
    );
  }

  /// 卡头副标题：日期范围 +（有出粮时）日均克数。
  ///
  /// 没有出粮、只有跳过记录时不再拼「日均 0 g」——那串 0 没有信息量。
  String _subtitle(DeviceMessageCatalog messages, FeedingStatsReport report) {
    final range = messages.feedingStatsRange(
      report.days.first.date,
      report.today.date,
    );
    if (report.totalFeeds == 0) return range;
    return '$range · ${messages.feedingStatsAverage(report.averageGrams)}';
  }

  /// 主指标：窗口内出粮总克数（右侧大数字，单位降一档）。
  Widget _heroGrams(DeviceMessageCatalog messages, double grams) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: messages.feedingStatsWeightValue(grams),
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.numberSmall,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text: ' ${messages.feedingStatsGramUnit}',
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
      textScaler: deviceTextScaler,
      maxLines: 1,
    );
  }

  /// 左侧 y 轴刻度 + 7 根日柱（柱顶各带当天克数）+ 场均虚线。
  ///
  /// 2026-11-19 用户口径（逐字）：「喂食记录，顶部的数据图，需要有个 y 轴」——
  /// 柱区左边补一列刻度：顶格是窗口峰值克数、底格是 0，柱高按峰值等比缩放，
  /// 这两个刻度就是柱顶与基线的量程，克数量级一眼可读。
  Widget _chart(DeviceMessageCatalog messages, FeedingStatsReport report) {
    final averageRatio = report.peakDay.grams <= 0
        ? 0.0
        : report.averageGrams / report.peakDay.grams;
    return SizedBox(
      height: _chartHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _yAxis(messages, report.peakDay.grams),
          const SizedBox(width: PetSpacing.s1),
          _yAxisLine(),
          const SizedBox(width: PetSpacing.s1),
          Expanded(
            child: Stack(
              children: [
                if (averageRatio > 0 && averageRatio < 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    top:
                        _barValueBand +
                        _barAreaHeight * (1 - averageRatio) -
                        0.5,
                    child: const SizedBox(
                      height: 1,
                      child: CustomPaint(painter: _AverageLinePainter()),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final day in report.days)
                      Expanded(child: _barColumn(messages, report, day)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// y 轴：两枚刻度（峰值 / 0）落在轴丝的两端——峰值贴柱区上沿、0 贴基线，
  /// 右对齐、暖灰微字。
  ///
  /// 只标量程两端、不画横向网格线：58dp 的迷你柱区多几条横线只会和场均虚线
  /// 抢注意力；峰值那根柱正好顶满柱区，刻度与柱顶、基线一一对上。
  ///
  /// 刻度是纯视觉标注（读屏已有每根柱的克数文案），整列排除语义，避免多出
  /// 一枚孤零零的「0」。
  Widget _yAxis(DeviceMessageCatalog messages, double peakGrams) {
    return ExcludeSemantics(
      child: SizedBox(
        width: _yAxisWidth,
        height: _chartHeight,
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: _barValueBand,
              child: _axisTick(
                '${messages.feedingStatsWeightValue(peakGrams)}'
                ' ${messages.feedingStatsGramUnit}',
              ),
            ),
            Positioned(
              right: 0,
              top: _barValueBand + _barAreaHeight - _axisTickHeight,
              child: _axisTick('0'),
            ),
          ],
        ),
      ),
    );
  }

  /// y 轴的竖线（发丝线，只占柱区高度）：从峰值那根柱的顶一直落到基线，
  /// 让左侧两枚刻度看起来是一条轴、而不是两枚飘着的数字。
  Widget _yAxisLine() {
    return const Padding(
      padding: EdgeInsets.only(top: _barValueBand),
      child: SizedBox(
        width: 1,
        height: _barAreaHeight,
        child: ColoredBox(color: PetColors.deviceFormDivider),
      ),
    );
  }

  /// 单枚刻度：定宽定高 + 缩放兜底，大字号设置下也不会顶出刻度列。
  Widget _axisTick(String text) {
    return SizedBox(
      width: _yAxisWidth,
      height: _axisTickHeight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          text,
          textScaler: deviceTextScaler,
          maxLines: 1,
          style: const TextStyle(
            color: PetColors.textWarmMuted,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.medium,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _barColumn(
    DeviceMessageCatalog messages,
    FeedingStatsReport report,
    FeedingStatsDay day,
  ) {
    final isToday = identical(day, report.today);
    final ratio = report.peakDay.grams <= 0
        ? 0.0
        : day.grams / report.peakDay.grams;
    final barHeight = day.hasFeeding
        ? math.max(_minBarHeight, _barAreaHeight * ratio)
        : _emptyBarHeight;
    // 柱顶克数：今天用珊瑚加粗（带日期一起强调），有出粮用正文色，没出粮降成暖灰。
    final valueColor = isToday
        ? PetColors.coralDeep
        : day.hasFeeding
        ? PetColors.text
        : PetColors.textWarmMuted;
    final valueWeight = isToday
        ? PetTextWeight.heavy
        : day.hasFeeding
        ? PetTextWeight.medium
        : PetTextWeight.regular;
    return Semantics(
      label: messages.feedingStatsDaySemantics(
        now: report.today.date,
        date: day.date,
        grams: day.grams,
        feeds: day.feeds,
        skipped: day.skipped,
      ),
      excludeSemantics: true,
      child: Column(
        children: [
          // 柱区 + 贴着柱顶的数值：数值按 `柱高 + 2dp` 从底往上定位，
          // 柱子越高数值越高；峰值那根正好把数值顶进预留带的最上面一行。
          SizedBox(
            height: _barValueBand + _barAreaHeight,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: FractionallySizedBox(
                    widthFactor: _barWidthFactor,
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: isToday
                            ? const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  PetColors.coralActionStart,
                                  PetColors.coral,
                                ],
                              )
                            : null,
                        color: isToday
                            ? null
                            : day.hasFeeding
                            ? PetColors.coralLine
                            : PetColors.deviceFormDivider,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(PetRadius.xs2),
                          bottom: Radius.circular(PetRadius.xs2),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: barHeight + _barValueGap,
                  height: _barValueHeight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      messages.feedingStatsWeightValue(day.grams),
                      textScaler: deviceTextScaler,
                      maxLines: 1,
                      style: TextStyle(
                        color: valueColor,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.single,
                        fontWeight: valueWeight,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: _weekdayGap),
          SizedBox(
            height: _weekdayHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                messages.feedingStatsWeekdayShort(report.today.date, day.date),
                textScaler: deviceTextScaler,
                maxLines: 1,
                style: TextStyle(
                  color: isToday
                      ? PetColors.coralDeep
                      : PetColors.textWarmMuted,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.single,
                  fontWeight: isToday
                      ? PetTextWeight.heavy
                      : PetTextWeight.medium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 底部一行：计划 / 手动图例 + 近 7 天跳过次数（有才出现）。
  ///
  /// 只有跳过、没有出粮时不再摆「计划 0 次 / 手动 0 次」，那一行只留跳过提示。
  Widget _footer(DeviceMessageCatalog messages, FeedingStatsReport report) {
    if (report.totalFeeds == 0) {
      return Row(
        children: [
          if (report.skippedFeeds > 0) _skippedLabel(messages, report),
        ],
      );
    }
    return Row(
      children: [
        FeedingStatsLegendDot(
          face: PetColors.coral,
          label: messages.feedingStatsPlan(report.planFeeds),
        ),
        const SizedBox(width: PetSpacing.s3),
        FeedingStatsLegendDot(
          face: _manualLegendFace,
          label: messages.feedingStatsManual(report.manualFeeds),
        ),
        const Spacer(),
        if (report.skippedFeeds > 0) _skippedLabel(messages, report),
      ],
    );
  }

  /// 近 7 天跳过次数（暖橙，只有真的跳过过才出现）。
  Widget _skippedLabel(
    DeviceMessageCatalog messages,
    FeedingStatsReport report,
  ) {
    return Text(
      messages.feedingStatsSkipped(report.skippedFeeds),
      textScaler: deviceTextScaler,
      maxLines: 1,
      style: const TextStyle(
        color: PetColors.warning,
        fontSize: PetTextSize.micro + 1,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 空 / 加载 / 失败
  // ---------------------------------------------------------------------------

  /// 近 7 天一条记录都没有：保留卡头与日期范围，柱区换成一句提示。
  Widget _empty(DeviceMessageCatalog messages, FeedingStatsReport report) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerWithoutValue(
          messages,
          report.days.first.date,
          report.today.date,
        ),
        const SizedBox(height: PetSpacing.s3 - 2),
        SizedBox(
          height: _chartHeight,
          child: Center(
            child: Text(
              messages.feedingStatsEmpty,
              textScaler: deviceTextScaler,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 加载中：与有数据态同高，柱区先给一排浅底座。
  Widget _skeleton(DeviceMessageCatalog messages) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(now.year, now.month, now.day - 6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerWithoutValue(messages, start, today),
        const SizedBox(height: PetSpacing.s3 - 2),
        SizedBox(
          height: _chartHeight,
          child: Row(
            children: [
              // 与有数据态同一条 y 轴占位：统计落位时柱子不会突然往左跳。
              const SizedBox(width: _yAxisGutter),
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        bottom: _weekdayGap + _weekdayHeight,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: _barWidthFactor,
                        child: Container(
                          height: 18,
                          decoration: const BoxDecoration(
                            color: PetColors.deviceFormDivider,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(PetRadius.xs2),
                              bottom: Radius.circular(PetRadius.xs2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: PetSpacing.s2 + 2),
        // 与有数据态的图例行同高，统计落位时卡片不会突然长高。
        Row(
          children: [
            _skeletonPill(width: 46),
            const SizedBox(width: PetSpacing.s3),
            _skeletonPill(width: 46),
          ],
        ),
      ],
    );
  }

  Widget _skeletonPill({required double width}) {
    return Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(
        color: PetColors.deviceFormDivider,
        borderRadius: BorderRadius.circular(PetRadius.xs2),
      ),
    );
  }

  /// 失败：整块可点重试（与列表的失败行同一套文案口径）。
  Widget _failure(DeviceMessageCatalog messages) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(now.year, now.month, now.day - 6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerWithoutValue(messages, start, today),
        const SizedBox(height: PetSpacing.s3 - 2),
        SizedBox(
          height: _chartHeight,
          child: Center(
            child: DeviceTapTarget(
              onTap: _retry,
              semanticLabel: messages.feedingStatsLoadFailed,
              borderRadius: PetRadius.sm,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s3,
                  vertical: PetSpacing.s2,
                ),
                child: Text(
                  messages.feedingStatsLoadFailed,
                  textScaler: deviceTextScaler,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 空 / 加载 / 失败三态的卡头：标题 + 日期范围（还没有克数可报）。
  Widget _headerWithoutValue(
    DeviceMessageCatalog messages,
    DateTime start,
    DateTime today,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                messages.feedingStatsTitle,
                textScaler: deviceTextScaler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.cardTitle,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 2),
            const PetChevron(height: 11, color: PetColors.textWarmMuted),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          messages.feedingStatsRange(start, today),
          textScaler: deviceTextScaler,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: PetColors.textWarmMuted,
            fontSize: PetTextSize.micro + 1,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.medium,
          ),
        ),
      ],
    );
  }
}

/// 场均虚线：4dp 实线 + 4dp 空隙，颜色取卡片发丝线的暖灰。
class _AverageLinePainter extends CustomPainter {
  const _AverageLinePainter();

  static const double _dash = 4;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PetColors.deviceFormDivider
      ..strokeWidth = 1
      ..isAntiAlias = true;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + _dash, size.width), y),
        paint,
      );
      x += _dash + _gap;
    }
  }

  @override
  bool shouldRepaint(covariant _AverageLinePainter oldDelegate) => false;
}
