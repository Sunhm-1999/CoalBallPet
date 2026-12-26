// 喂食记录页「每日喂食时间」散点卡。
//
// 2026-11-19 用户口径：喂养记录那边加「每日喂食时间」的散点图，并且分成两档：
// * 今日：横轴 00:00–24:00、纵轴出粮克数，每个点是一次真实出粮；
// * 本周：横轴周一–周日、纵轴一天里的时刻，每个点是一次真实出粮的时刻。
// 设备报一次喂食事件，服务端就落一条记录，客户端把这些记录画成点即可。
//
// 数据源见 `devices_feeding_time_controller_notifier.dart`（复用喂食记录分页接口，
// 不新增后端接口）；跳过 / 失败没有出粮，不画点。
//
// 视觉沿用记录页同一套语言：白面板（[DeviceCarePanel]）+ 珊瑚主色 + 暖灰刻度；
// 计划喂食用珊瑚实色、手动喂食降一档浅珊瑚（与统计卡图例同一套语义色）；
// 本周图里今天那一列垫一层极浅的品牌暖粉底，方便一眼找到「今天」。
// 加载 / 失败 / 有数据三态同高，切档 / 数据落位时卡片高度不跳。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/feeding_record_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/feeding_stats_legend_dot.dart';
import '../widgets/pet_segment_tabs.dart';
import 'devices_common.dart';
import 'devices_feeding_time_controller_notifier.dart';

/// 散点卡的两档视图。
enum _FeedingTimeRange { today, week }

/// 绘图区高度（今日图的克数量程 / 本周图的时刻量程共用）。
const double _plotHeight = 84;

/// 绘图区上下留白：让 0 点 / 24 点两枚刻度文字完整落在卡片里。
const double _axisPad = 7;

/// 刻度文字行高（与横轴标签同一档）。
const double _tickTextHeight = 14;

/// 左侧刻度列宽（放得下「120 g」/「00:00」，再长由 FittedBox 缩）。
const double _timeAxisWidth = 36;

/// 横轴标签与绘图区的间距。
const double _dayLabelGap = 4;

/// 横轴标签高度。
const double _dayLabelHeight = 14;

/// 散点直径。
const double _dotSize = 6;

/// 今日图上下各留的呼吸量：0 g / 峰值点不贴绘图区边。
const double _todayDotPad = 4;

/// 绘图区 + 上下留白 + 横轴标签的总高（加载 / 失败态共用）。
const double _chartHeight =
    _axisPad * 2 + _plotHeight + _dayLabelGap + _dayLabelHeight;

/// 今日图横轴的刻度（每 6 小时一枚，两端是 00:00 / 24:00）。
const List<int> _tickHours = <int>[0, 6, 12, 18, 24];

/// 手动喂食点的浅珊瑚（与统计卡「手动」图例同一色）。
const Color _manualDotColor = PetColors.coralLine;

/// 「今日 / 本周」切换条的宽度：两档等宽，能放下中文与英文。
const double _rangeTabsWidth = 120;

/// 喂食记录页顶部的「每日喂食时间」散点卡。
///
/// [license] 为空或没有数据源时整块不出现；本周一次出粮都没有时也不出现，
/// 避免在空记录页上再挂一块空图。
class FeederTimeScatterCard extends ConsumerStatefulWidget {
  const FeederTimeScatterCard({super.key, required this.license});

  /// 设备物理标识（不是 deviceId）。
  final String license;

  @override
  ConsumerState<FeederTimeScatterCard> createState() =>
      _FeederTimeScatterCardState();
}

class _FeederTimeScatterCardState extends ConsumerState<FeederTimeScatterCard> {
  bool _requested = false;

  /// 默认落在「今日」：记录页顶部已有一张近 7 天统计卡，散点先看今天。
  _FeedingTimeRange _range = _FeedingTimeRange.today;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant FeederTimeScatterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.license == widget.license) return;
    _requested = false;
    _load();
  }

  /// 首帧后触发一次；控制器按 license 幂等，重复挂载只发一轮请求。
  void _load() {
    if (_requested) return;
    _requested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(feedingTimeStateProvider(widget.license).notifier).load(),
      );
    });
  }

  void _retry() {
    unawaited(
      ref.read(feedingTimeStateProvider(widget.license).notifier).refresh(),
    );
  }

  void _selectRange(_FeedingTimeRange range) {
    if (range == _range) return;
    setState(() => _range = range);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final state = ref.watch(feedingTimeStateProvider(widget.license));
    final weekPoints = state.points;

    // 成功加载但本周没有真实出粮：整块不出现，也不留空白占位。
    if (weekPoints.isEmpty && state.loaded && state.failure == null) {
      return const SizedBox.shrink();
    }

    final Widget body;
    if (weekPoints.isEmpty) {
      body = _placeholder(messages, loading: state.failure == null);
    } else {
      body = _content(messages, weekPoints);
    }
    return Padding(
      // 与统计卡 / 记录面板同一套水平内距（页面统一 18）。
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: DeviceCarePanel(
        key: const ValueKey('feeder-feeding-time-scatter'),
        padding: const EdgeInsets.fromLTRB(
          PetSpacing.s4,
          PetSpacing.s3 + 2,
          PetSpacing.s4,
          PetSpacing.s3,
        ),
        child: body,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 有数据
  // ---------------------------------------------------------------------------

  Widget _content(
    DeviceMessageCatalog messages,
    List<FeedingTimePoint> weekPoints,
  ) {
    final today = _today();
    final days = _weekDays(today);
    final todayPoints = _todayPoints(weekPoints, today);
    final rangePoints = _range == _FeedingTimeRange.today
        ? todayPoints
        : weekPoints;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(messages, count: rangePoints.length, today: today, days: days),
        const SizedBox(height: PetSpacing.s3 - 2),
        if (_range == _FeedingTimeRange.today)
          _todayChart(messages, todayPoints: todayPoints)
        else
          _weekChart(
            messages,
            today: today,
            days: days,
            byDay: _groupByDay(weekPoints, days.first),
          ),
        const SizedBox(height: PetSpacing.s2 + 2),
        _footer(messages, rangePoints),
      ],
    );
  }

  /// 卡头：标题 +「今日 / 本周」切换 + 当前档位的日期范围 / 出粮次数。
  Widget _header(
    DeviceMessageCatalog messages, {
    required int? count,
    required DateTime today,
    required List<DateTime> days,
  }) {
    final rangeText = _range == _FeedingTimeRange.today
        ? messages.feedingStatsAxisDate(today)
        : messages.feedingStatsRange(days.first, days.last);
    final subtitle = count == null
        ? rangeText
        : '$rangeText · ${messages.feedingTimeCount(count)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                messages.feedingTimeTitle,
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
            const SizedBox(width: PetSpacing.s2),
            _rangeTabs(messages),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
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

  /// 「今日 / 本周」紧凑分段条（页内其它切换条的任务中心配色，28dp 高）。
  Widget _rangeTabs(DeviceMessageCatalog messages) {
    return SizedBox(
      width: _rangeTabsWidth,
      child: PetSegmentTabs<_FeedingTimeRange>(
        value: _range,
        height: 28,
        fontSize: PetTextSize.micro,
        trackColor: PetColors.taskSkinSurface,
        trackBorderColor: PetColors.taskSkinBorder,
        trackInset: 2,
        radius: PetRadius.toast,
        tabKeyBuilder: (range) => ValueKey('feeder-time-range-${range.name}'),
        tabs: [
          (_FeedingTimeRange.today, messages.feedingTimeToday),
          (_FeedingTimeRange.week, messages.feedingTimeWeek),
        ],
        onChanged: _selectRange,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 今日：横轴 00:00–24:00、纵轴克数
  // ---------------------------------------------------------------------------

  Widget _todayChart(
    DeviceMessageCatalog messages, {
    required List<FeedingTimePoint> todayPoints,
  }) {
    if (todayPoints.isEmpty) {
      return SizedBox(
        height: _chartHeight,
        child: Center(
          child: Text(
            messages.feedingTimeEmptyToday,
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
      );
    }
    final peak = todayPoints.fold<double>(
      0,
      (value, point) => math.max(value, point.grams),
    );
    return Semantics(
      container: true,
      label: _todaySemantics(messages, todayPoints),
      child: ExcludeSemantics(
        child: SizedBox(
          height: _chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _gramsAxis(messages, peak),
              const SizedBox(width: PetSpacing.s1),
              _axisLine(),
              const SizedBox(width: PetSpacing.s1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: _axisPad * 2 + _plotHeight,
                      child: _todayPlot(
                        todayPoints,
                        peak: peak <= 0 ? 1 : peak,
                      ),
                    ),
                    const SizedBox(height: _dayLabelGap),
                    SizedBox(height: _dayLabelHeight, child: _hourLabels()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 今日图左侧：顶格峰值克数、中间半量程、底格 0；三枚刻度对齐 50% 网格线。
  Widget _gramsAxis(DeviceMessageCatalog messages, double peak) {
    final unit = messages.feedingStatsGramUnit;
    return ExcludeSemantics(
      child: SizedBox(
        width: _timeAxisWidth,
        height: _axisPad * 2 + _plotHeight,
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: _axisPad - _tickTextHeight / 2,
              child: _axisTick(
                '${messages.feedingStatsWeightValue(peak)} $unit',
              ),
            ),
            if (peak > 0)
              Positioned(
                right: 0,
                top: _axisPad + _plotHeight / 2 - _tickTextHeight / 2,
                child: _axisTick(
                  '${messages.feedingStatsWeightValue(peak / 2)} $unit',
                ),
              ),
            Positioned(
              right: 0,
              top: _axisPad + _plotHeight - _tickTextHeight / 2,
              child: _axisTick('0'),
            ),
          ],
        ),
      ),
    );
  }

  /// 今日绘图区：6 / 12 / 18 点三根竖网格 + 50% 一根横网格 + 每次出粮一个点。
  Widget _todayPlot(List<FeedingTimePoint> points, {required double peak}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const inset = _dotSize / 2 + 1;
        final usableWidth = width - inset * 2;
        const usableHeight = _plotHeight - _todayDotPad * 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final hour in _tickHours.sublist(1, _tickHours.length - 1))
              Positioned(
                left: inset + _ratio(hour / 24) * usableWidth,
                top: _axisPad,
                height: _plotHeight,
                child: const SizedBox(
                  width: 1,
                  child: ColoredBox(color: PetColors.deviceFormDivider),
                ),
              ),
            const Positioned(
              left: 0,
              right: 0,
              top: _axisPad + _plotHeight / 2,
              child: SizedBox(
                height: 1,
                child: ColoredBox(color: PetColors.deviceFormDivider),
              ),
            ),
            for (final point in points)
              Positioned(
                left:
                    inset +
                    _minutesOfDay(point.occurredAt) * usableWidth -
                    _dotSize / 2,
                top:
                    _axisPad +
                    _todayDotPad +
                    (1 - point.grams / peak) * usableHeight -
                    _dotSize / 2,
                child: Container(
                  width: _dotSize,
                  height: _dotSize,
                  decoration: BoxDecoration(
                    color: _dotColor(point.kind),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 今日横轴：00:00 / 06:00 / 12:00 / 18:00 / 24:00，两端贴边、中间对齐网格。
  Widget _hourLabels() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const inset = _dotSize / 2 + 1;
        final usableWidth = width - inset * 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(left: 0, top: 0, child: _HourLabel('00:00')),
            const Positioned(right: 0, top: 0, child: _HourLabel('24:00')),
            for (final hour in _tickHours.sublist(1, _tickHours.length - 1))
              Positioned(
                left: inset + (hour / 24) * usableWidth,
                top: 0,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, 0),
                  child: _HourLabel(_clockLabel(hour)),
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 本周：横轴周一–周日、纵轴时刻
  // ---------------------------------------------------------------------------

  /// 左侧时刻刻度 + 竖轴 + 7 列散点 + 横轴周几。
  Widget _weekChart(
    DeviceMessageCatalog messages, {
    required DateTime today,
    required List<DateTime> days,
    required List<List<FeedingTimePoint>> byDay,
  }) {
    final todayIndex = days.indexWhere((day) => _sameLocalDate(day, today));
    return SizedBox(
      height: _chartHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _timeAxis(),
          const SizedBox(width: PetSpacing.s1),
          _axisLine(),
          const SizedBox(width: PetSpacing.s1),
          Expanded(
            child: Column(
              // 绘图区与横轴都铺满整列宽，散点的列宽才能按 7 等分算。
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _axisPad * 2 + _plotHeight,
                  child: _weekPlot(
                    messages,
                    today: today,
                    todayIndex: todayIndex,
                    days: days,
                    byDay: byDay,
                  ),
                ),
                const SizedBox(height: _dayLabelGap),
                SizedBox(
                  height: _dayLabelHeight,
                  child: ExcludeSemantics(
                    child: _dayLabels(messages, today: today, days: days),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 左侧 5 枚时刻刻度（00:00 / 06:00 / 12:00 / 18:00 / 24:00）。
  ///
  /// 刻度是纯视觉标注（读屏按「天」念时刻列表），整列排除语义，避免多出五枚
  /// 孤零零的时间数字。
  Widget _timeAxis() {
    return ExcludeSemantics(
      child: SizedBox(
        width: _timeAxisWidth,
        height: _axisPad * 2 + _plotHeight,
        child: Stack(
          children: [
            for (final hour in _tickHours)
              Positioned(
                right: 0,
                top:
                    _axisPad +
                    _hourRatio(hour) * _plotHeight -
                    _tickTextHeight / 2,
                child: _axisTick(_clockLabel(hour)),
              ),
          ],
        ),
      ),
    );
  }

  /// 时刻轴的竖线：只占绘图区高度，把左侧刻度连成一条轴。
  Widget _axisLine() {
    return const Padding(
      padding: EdgeInsets.only(top: _axisPad),
      child: SizedBox(
        width: 1,
        height: _plotHeight,
        child: ColoredBox(color: PetColors.deviceFormDivider),
      ),
    );
  }

  /// 单枚刻度：定宽定高 + 缩放兜底，大字号设置下也不会顶出刻度列。
  Widget _axisTick(String text) {
    return SizedBox(
      width: _timeAxisWidth,
      height: _tickTextHeight,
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

  /// 本周绘图区：今天列底、三根 6 小时网格线、散点，顶层是按天分组的读屏区域。
  Widget _weekPlot(
    DeviceMessageCatalog messages, {
    required DateTime today,
    required int todayIndex,
    required List<DateTime> days,
    required List<List<FeedingTimePoint>> byDay,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = constraints.maxWidth / days.length;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // 今天那一列垫一层极浅的暖粉底。
            if (todayIndex >= 0)
              Positioned(
                left: columnWidth * todayIndex + 2,
                top: _axisPad - 2,
                width: columnWidth - 4,
                height: _plotHeight + 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PetColors.peach.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(PetRadius.xs2),
                  ),
                ),
              ),
            // 06:00 / 12:00 / 18:00 三根发丝网格线。
            for (final hour in _tickHours.sublist(1, _tickHours.length - 1))
              Positioned(
                left: 0,
                right: 0,
                top: _axisPad + _hourRatio(hour) * _plotHeight,
                child: const SizedBox(
                  height: 1,
                  child: ColoredBox(color: PetColors.deviceFormDivider),
                ),
              ),
            for (var day = 0; day < days.length; day++)
              for (final point in byDay[day])
                Positioned(
                  left: columnWidth * day + columnWidth / 2 - _dotSize / 2,
                  top:
                      _axisPad +
                      _minutesOfDay(point.occurredAt) * _plotHeight -
                      _dotSize / 2,
                  child: ExcludeSemantics(
                    child: Container(
                      width: _dotSize,
                      height: _dotSize,
                      decoration: BoxDecoration(
                        color: _dotColor(point.kind),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
            // 按天分组的读屏区域：一天一枚节点，念出当天所有出粮时刻。
            Positioned(
              left: 0,
              right: 0,
              top: _axisPad,
              height: _plotHeight,
              child: Row(
                children: [
                  for (var day = 0; day < days.length; day++)
                    Expanded(
                      child: Semantics(
                        container: true,
                        label: _daySemantics(
                          messages,
                          today: today,
                          date: days[day],
                          points: byDay[day],
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// 横轴：7 个周几标签，今天用珊瑚色加粗。
  Widget _dayLabels(
    DeviceMessageCatalog messages, {
    required DateTime today,
    required List<DateTime> days,
  }) {
    return Row(
      children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                messages.feedingStatsWeekdayShort(today, days[i]),
                textScaler: deviceTextScaler,
                maxLines: 1,
                style: TextStyle(
                  color: _sameLocalDate(days[i], today)
                      ? PetColors.coralDeep
                      : PetColors.textWarmMuted,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.single,
                  fontWeight: _sameLocalDate(days[i], today)
                      ? PetTextWeight.heavy
                      : PetTextWeight.medium,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 图例 + 说明
  // ---------------------------------------------------------------------------

  /// 底部：计划 / 手动图例 + 当前档位的读图说明。
  Widget _footer(DeviceMessageCatalog messages, List<FeedingTimePoint> points) {
    final plan = points
        .where((point) => point.kind == FeedingRecordKind.plan)
        .length;
    final manual = points
        .where((point) => point.kind == FeedingRecordKind.manual)
        .length;
    return Row(
      children: [
        if (plan > 0)
          FeedingStatsLegendDot(
            face: PetColors.coral,
            label: messages.feedingStatsPlan(plan),
          ),
        if (plan > 0 && manual > 0) const SizedBox(width: PetSpacing.s3),
        if (manual > 0)
          FeedingStatsLegendDot(
            face: _manualDotColor,
            label: messages.feedingStatsManual(manual),
          ),
        if (plan > 0 || manual > 0) const SizedBox(width: PetSpacing.s2),
        Expanded(
          child: Text(
            _range == _FeedingTimeRange.today
                ? messages.feedingTimeTodayHint
                : messages.feedingTimeHint,
            textScaler: deviceTextScaler,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 加载 / 失败
  // ---------------------------------------------------------------------------

  /// 加载中 / 失败：卡头保留（含档位切换），图区同高给一句提示；失败可点重试。
  Widget _placeholder(DeviceMessageCatalog messages, {required bool loading}) {
    final today = _today();
    final days = _weekDays(today);
    final label = loading
        ? messages.feedingTimeLoading
        : messages.feedingTimeLoadFailed;
    final text = Text(
      label,
      textScaler: deviceTextScaler,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: PetColors.textWarmMuted,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.medium,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(messages, count: null, today: today, days: days),
        const SizedBox(height: PetSpacing.s3 - 2),
        SizedBox(
          height: _chartHeight,
          child: Center(
            child: loading
                ? text
                : DeviceTapTarget(
                    onTap: _retry,
                    semanticLabel: label,
                    borderRadius: PetRadius.sm,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PetSpacing.s3,
                        vertical: PetSpacing.s2,
                      ),
                      child: text,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 数据小工具
  // ---------------------------------------------------------------------------

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// 本周一到周日 7 个自然日。
  List<DateTime> _weekDays(DateTime today) {
    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    return <DateTime>[
      for (var i = 0; i < feedingTimeWeekDays; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
  }

  List<FeedingTimePoint> _todayPoints(
    List<FeedingTimePoint> points,
    DateTime today,
  ) {
    return <FeedingTimePoint>[
      for (final point in points)
        if (_sameLocalDate(point.occurredAt, today)) point,
    ];
  }

  /// 按本地自然日把点分到 7 列；窗口外的点（跨零点那一瞬）直接丢弃。
  ///
  /// 日差用「年月日」折算成 UTC 后再算，避免夏令时地区出现 23/25 小时导致的差一天。
  List<List<FeedingTimePoint>> _groupByDay(
    List<FeedingTimePoint> points,
    DateTime firstDay,
  ) {
    final byDay = <List<FeedingTimePoint>>[
      for (var i = 0; i < feedingTimeWeekDays; i++) <FeedingTimePoint>[],
    ];
    for (final point in points) {
      final local = point.occurredAt;
      final index = _dayIndex(local, firstDay);
      if (index < 0 || index >= byDay.length) continue;
      byDay[index].add(point);
    }
    return byDay;
  }

  bool _sameLocalDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  int _dayIndex(DateTime date, DateTime firstDay) =>
      DateTime.utc(date.year, date.month, date.day)
          .difference(DateTime.utc(firstDay.year, firstDay.month, firstDay.day))
          .inDays;

  String _daySemantics(
    DeviceMessageCatalog messages, {
    required DateTime today,
    required DateTime date,
    required List<FeedingTimePoint> points,
  }) {
    final plan = points
        .where((point) => point.kind == FeedingRecordKind.plan)
        .length;
    final manual = points
        .where((point) => point.kind == FeedingRecordKind.manual)
        .length;
    return messages.feedingTimeDaySemantics(
      now: today,
      date: date,
      times: <String>[for (final point in points) _clock(point.occurredAt)],
      plan: plan,
      manual: manual,
    );
  }

  String _todaySemantics(
    DeviceMessageCatalog messages,
    List<FeedingTimePoint> points,
  ) {
    final plan = points
        .where((point) => point.kind == FeedingRecordKind.plan)
        .length;
    final manual = points
        .where((point) => point.kind == FeedingRecordKind.manual)
        .length;
    return messages.feedingTimeTodaySemantics(
      entries: <String>[
        for (final point in points)
          '${_clock(point.occurredAt)} '
              '${messages.feedingRecordAmount(point.approximate ? null : point.grams, point.grams.round())}',
      ],
      plan: plan,
      manual: manual,
    );
  }

  Color _dotColor(FeedingRecordKind kind) => switch (kind) {
    FeedingRecordKind.plan => PetColors.coral,
    FeedingRecordKind.manual => _manualDotColor,
    FeedingRecordKind.unknown => PetColors.textWarmMuted,
  };

  /// 某小时在时刻量程里的纵向偏移（0 = 00:00，[_plotHeight] = 24:00）。
  double _hourRatio(int hour) => _ratio(hour / 24);

  double _ratio(double value) => value.clamp(0, 1).toDouble();

  /// 一次出粮时刻在 24 小时里的比例（0 = 00:00，1 = 24:00）。
  double _minutesOfDay(DateTime time) =>
      _ratio((time.hour * 60 + time.minute) / Duration.minutesPerDay);

  String _clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  String _clockLabel(int hour) => '${hour.toString().padLeft(2, '0')}:00';
}

/// 今日横轴的一枚时刻标签。
class _HourLabel extends StatelessWidget {
  const _HourLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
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
    );
  }
}
