// 「喂养统计」全屏页（喂食记录页顶部概览卡点进来的完整分析）。
//
// 数据来自喂食记录统计接口（`FeedingStatsReport`）。DTO 解析见
// `device/feeding_stats_api.dart`，生产链路走 `RemoteFeedingStatsRepository`；
// 替换 / 演进数据源时本页不用改。
//
// 页面结构（自上而下）：
//   1. 窗口分签：近 7 天 / 近 30 天；
//   2. 概览四格：出粮总量 / 喂养次数 / 计划完成率 / 单日最高；
//   3. 每日出粮：出粮克数曲线（x 轴日期、y 轴克数）；
//   4. 计划执行：每日「计划 / 已执行」两条折线（x 轴日期、y 轴次数）；
//   5. 进食时段：早 / 午 / 晚 / 夜四段出粮克数曲线（x 轴时段、y 轴克数），
//      标题文字右侧紧邻一枚当前宠物头像，和「设备出粮」在视觉上分开。
//
// 统计口径只保留「实际出粮」：余粮 / 余量不再出现在本页（模型与接口仍保留
// `remainingGrams` 等字段，只是页面不消费；数据契约没有变化）。
//
// 视觉语言与记录页一致：白面板（[DeviceCarePanel]）+ 珊瑚主色 + 暖灰辅助文字；
// 三块图共用同一套 x / y 轴、网格与曲线画法，小屏和 30 天档都不会退化成色块。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../device/device_messages.dart';
import '../device/feeding_stats.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/feeding_stats_legend_dot.dart';
import '../widgets/pet_avatar_image.dart';
import '../widgets/pet_segment_tabs.dart';
import 'devices_common.dart';
import 'devices_feeder_controls.dart';
import 'devices_feeding_stats_controller_notifier.dart';

/// 概览四格的最小高度：四格同高，长文案也不撑开。
const double _kpiTileMinHeight = 86;

/// 折线图绘图区高度（三块统计面板共用）。
const double _plotHeight = 96;

/// 绘图区顶部留白：峰值点不贴边，y 轴最高刻度落在这条留白里。
const double _plotTopInset = 8;

/// 绘图区底部留白：贴着基线的数据点（没出粮的那天）不被画布下沿切掉。
const double _plotBottomInset = 6;

/// y 轴刻度列宽 / 刻度列与绘图区的间隙 / 单枚刻度行高。
const double _yAxisWidth = 34;
const double _yAxisGap = 4;
const double _yTickHeight = 12;

/// x 轴标签行高。
const double _xAxisLabelHeight = 15;

/// 「进食时段」标题旁那枚头像该用哪只宠物。
///
/// 顺序：**这台喂食器绑定的那只**（[boundPetId]）→ 首页当前选中的那只 → 账号下第一只
/// 自有宠物；都拿不到时返回 `null`，标题旁就不画头像（比画错一只宠物好）。
HomePet? _feedingStatsPet({
  required String? boundPetId,
  required HomePet? selected,
  required List<HomePet> pets,
}) {
  final id = boundPetId?.trim();
  if (id != null && id.isNotEmpty) {
    for (final pet in pets) {
      if (pet.petId == id) return pet;
    }
  }
  if (selected != null) return selected;
  for (final pet in pets) {
    if (pet.relationship == HomePetRelationship.owner) return pet;
  }
  return pets.isEmpty ? null : pets.first;
}

class FeedingStatsPage extends ConsumerStatefulWidget {
  const FeedingStatsPage({
    super.key,
    required this.license,
    required this.safeBottom,
    this.petId,
  });

  /// 设备物理标识（不是 deviceId）。
  final String license;

  final double safeBottom;

  /// 这台喂食器**绑定的宠物**（`DeviceSummary.petId`）；空 / 不传时按「当前宠物」兜底。
  ///
  /// 只用来给「进食时段」标题旁那枚宠物头像挑图：多宠家庭里两台喂食器各绑一只时，
  /// 看哪台设备就显示哪只宠物，不跟着首页当前选中的那只漂。
  final String? petId;

  @override
  ConsumerState<FeedingStatsPage> createState() => _FeedingStatsPageState();
}

class _FeedingStatsPageState extends ConsumerState<FeedingStatsPage> {
  FeedingStatsRange _range = FeedingStatsRange.week;
  bool _requested = false;

  FeedingStatsQuery get _query => (license: widget.license, range: _range);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant FeedingStatsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.license == widget.license) return;
    _requested = false;
    _load();
  }

  void _load() {
    if (_requested) return;
    _requested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(feedingStatsStateProvider(_query).notifier).load());
    });
  }

  void _selectRange(FeedingStatsRange range) {
    if (range == _range) return;
    setState(() => _range = range);
    _requested = false;
    _load();
  }

  void _retry() {
    unawaited(ref.read(feedingStatsStateProvider(_query).notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final state = ref.watch(feedingStatsStateProvider(_query));
    final report = state.report;
    final (selectedPet, pets) = ref.watch(
      homePageStateProvider.select(
        (state) => (state.snapshot?.pet, state.pets),
      ),
    );
    final pet = _feedingStatsPet(
      boundPetId: widget.petId,
      selected: selectedPet,
      pets: pets,
    );
    final tabs = PetSegmentTabs<FeedingStatsRange>.taskCenterSkin(
      value: _range,
      height: 44,
      tabKeyBuilder: (range) => ValueKey('feeding-stats-range-${range.name}'),
      tabs: [
        (FeedingStatsRange.week, messages.feedingStatsRangeWeek),
        (FeedingStatsRange.month, messages.feedingStatsRangeMonth),
      ],
      onChanged: _selectRange,
    );
    return FeederFixedPageShell(
      title: messages.feedingStatsPageTitle,
      onBack: () => Navigator.of(context).pop(),
      safeBottom: widget.safeBottom,
      // 本页是 [petSlideRoute] 推入的独立整页路由（从系统顶部起排），页头必须自己让出
      // 状态栏高度，才能与「喂食记录」功能层（外层已排到 safeTop 之下）的 Action Bar
      // 完全对齐；不传的话标题会顶进状态栏。
      safeTop: MediaQuery.paddingOf(context).top,
      child: ListView(
        key: const ValueKey('feeding-stats-scroll'),
        padding: EdgeInsets.fromLTRB(18, 8, 18, 24 + widget.safeBottom),
        children: [
          tabs,
          const SizedBox(height: 12),
          if (report == null || report.days.isEmpty)
            _placeholder(
              messages,
              failed: state.failure != null,
              empty: report != null,
            )
          else ...[
            _KpiGrid(report: report, messages: messages),
            const SizedBox(height: 12),
            _DailyPanel(report: report, messages: messages),
            const SizedBox(height: 12),
            _PlanPanel(report: report, messages: messages),
            const SizedBox(height: 12),
            _SlotPanel(report: report, messages: messages, pet: pet),
          ],
        ],
      ),
    );
  }

  /// 加载 / 失败 / 空数据占位（与记录页一样的居中一行，失败可点重试）。
  Widget _placeholder(
    DeviceMessageCatalog messages, {
    required bool failed,
    bool empty = false,
  }) {
    return DeviceCarePanel(
      padding: const EdgeInsets.symmetric(vertical: PetSpacing.s6),
      child: Center(
        child: failed
            ? DeviceTapTarget(
                onTap: _retry,
                semanticLabel: messages.feedingStatsLoadFailed,
                borderRadius: PetRadius.sm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                    vertical: PetSpacing.s3,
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
              )
            : Text(
                empty
                    ? messages.feedingStatsEmptyIn(_range.days)
                    : messages.feedingStatsLoading,
                textScaler: deviceTextScaler,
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
}

// -----------------------------------------------------------------------------
// 概览四格
// -----------------------------------------------------------------------------

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.report, required this.messages});

  final FeedingStatsReport report;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _KpiTile(
                label: messages.feedingStatsKpiGrams,
                value: messages.feedingStatsWeightValue(report.totalGrams),
                unit: messages.feedingStatsGramUnit,
                hint: messages.feedingStatsAverage(report.averageGrams),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: _KpiTile(
                label: messages.feedingStatsKpiFeeds,
                value: '${report.totalFeeds}',
                unit: messages.feedingStatsFeedsUnit,
                hint:
                    '${messages.feedingStatsPlan(report.planFeeds)} · '
                    '${messages.feedingStatsManual(report.manualFeeds)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: PetSpacing.s2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _KpiTile(
                label: messages.feedingStatsKpiCompletion,
                value: report.plannedFeeds == 0
                    ? '—'
                    : messages.feedingStatsPercent(report.completionRate),
                unit: '',
                hint: report.plannedFeeds == 0
                    ? messages.feedingStatsNoPlan
                    : messages.feedingStatsCompletionHint(
                        report.executedPlannedFeeds,
                        report.plannedFeeds,
                      ),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: _KpiTile(
                label: messages.feedingStatsKpiPeak,
                value: messages.feedingStatsWeightValue(report.peakDay.grams),
                unit: messages.feedingStatsGramUnit,
                hint: report.totalFeeds == 0
                    ? '—'
                    : messages.feedingStatsAxisDate(report.peakDay.date),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 概览里的单格：标签 + 大数字（单位降一档）+ 辅助行。
class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.hint,
  });

  final String label;
  final String value;
  final String unit;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: _kpiTileMinHeight),
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s3,
        PetSpacing.s3,
        PetSpacing.s3,
        PetSpacing.s2 + 2,
      ),
      decoration: BoxDecoration(
        color: PetColors.peach.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.deviceFormDivider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            textScaler: deviceTextScaler,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro + 1,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.numberSmall,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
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
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            hint,
            textScaler: deviceTextScaler,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 统计折线图（三块面板共用）
// -----------------------------------------------------------------------------

/// 一条折线：数值 + 线色；[fill] 为 true 时补一层面积渐变。
class _ChartSeries {
  const _ChartSeries({
    required this.values,
    required this.color,
    this.fill = false,
  });

  final List<double> values;
  final Color color;
  final bool fill;
}

/// 横轴的一枚标签：位置按绘图区宽度取 0–1 的比例。
class _AxisLabel {
  const _AxisLabel({
    required this.fraction,
    required this.text,
    this.highlight = false,
  });

  final double fraction;
  final String text;
  final bool highlight;
}

/// 带 x / y 轴的折线图：左侧刻度 + 绘图区 + 横轴标签。
///
/// 三块统计面板共用这一份实现，保证网格、刻度、面积、圆点的视觉完全一致；
/// 图本身不承载语义，每个 x 槽另挂一枚 [Semantics] 播报当天的明细。
class _StatsCurveChart extends StatelessWidget {
  const _StatsCurveChart({
    required this.series,
    required this.axisMax,
    required this.tickUnit,
    required this.xLabels,
    required this.pointSemantics,
    this.highlightIndex,
  });

  final List<_ChartSeries> series;

  /// y 轴满量程（顶格刻度）。
  final double axisMax;

  /// 顶格刻度后面的单位（`g` / `次`）；空串表示纯数字。
  final String tickUnit;

  final List<_AxisLabel> xLabels;

  /// 每个 x 槽的读屏文案，长度与数据点数一致。
  final List<String> pointSemantics;

  /// 需要强调的 x 下标（今天是最后一格）。
  final int? highlightIndex;

  @override
  Widget build(BuildContext context) {
    final topTick =
        '${_axisNumber(axisMax)}${tickUnit.isEmpty ? '' : ' $tickUnit'}';
    final midTick = _axisNumber(axisMax / 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _plotHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: _yAxisWidth,
                  height: _plotHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        right: 0,
                        top: _plotTopInset - _yTickHeight / 2,
                        child: _tickText(topTick),
                      ),
                      Positioned(
                        right: 0,
                        top:
                            _plotY(axisMax / 2, axisMax, _plotHeight) -
                            _yTickHeight / 2,
                        child: _tickText(midTick),
                      ),
                      Positioned(
                        right: 0,
                        top: _plotY(0, axisMax, _plotHeight) - _yTickHeight / 2,
                        child: _tickText('0'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: _yAxisGap),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _StatsCurvePainter(
                          series: series,
                          axisMax: axisMax,
                          highlightIndex: highlightIndex,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final label in pointSemantics)
                          Expanded(
                            child: Semantics(
                              container: true,
                              label: label,
                              child: const SizedBox.expand(),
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
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: _yAxisWidth + _yAxisGap),
          child: ExcludeSemantics(
            child: SizedBox(
              height: _xAxisLabelHeight,
              child: Stack(
                children: [
                  for (final label in xLabels)
                    Align(
                      alignment: Alignment(label.fraction * 2 - 1, 0),
                      child: Text(
                        label.text,
                        textScaler: deviceTextScaler,
                        maxLines: 1,
                        style: TextStyle(
                          color: label.highlight
                              ? PetColors.coralDeep
                              : PetColors.textWarmMuted,
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.single,
                          fontWeight: label.highlight
                              ? PetTextWeight.heavy
                              : PetTextWeight.medium,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 单枚 y 轴刻度：定宽定高 + 缩放兜底，大字号设置下也不会顶出刻度列。
  Widget _tickText(String text) {
    return SizedBox(
      width: _yAxisWidth,
      height: _yTickHeight,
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
}

/// 绘图区画布：网格、坐标轴、面积、平滑曲线与数据点。
class _StatsCurvePainter extends CustomPainter {
  const _StatsCurvePainter({
    required this.series,
    required this.axisMax,
    this.highlightIndex,
  });

  final List<_ChartSeries> series;
  final double axisMax;
  final int? highlightIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || series.isEmpty) return;
    final count = series.first.values.length;
    if (count == 0) return;

    final axisPaint = Paint()
      ..color = PetColors.deviceFormDivider
      ..strokeWidth = 1;
    // 横向网格：半量程 + 顶格各一条虚线；底边是实线基线，左侧是 y 轴。
    final midY = _plotY(axisMax / 2, axisMax, size.height);
    _drawDashedLine(
      canvas,
      Offset(0, midY),
      Offset(size.width, midY),
      axisPaint,
    );
    _drawDashedLine(
      canvas,
      const Offset(0, _plotTopInset),
      Offset(size.width, _plotTopInset),
      axisPaint,
    );
    canvas
      ..drawLine(
        Offset(0, size.height - _plotBottomInset),
        Offset(size.width, size.height - _plotBottomInset),
        axisPaint,
      )
      ..drawLine(
        const Offset(0, _plotTopInset),
        Offset(0, size.height - _plotBottomInset),
        axisPaint,
      );

    for (final item in series) {
      final points = <Offset>[
        for (var i = 0; i < item.values.length; i++)
          Offset(
            size.width / count * (i + 0.5),
            _plotY(item.values[i], axisMax, size.height),
          ),
      ];
      if (points.isEmpty) continue;
      final path = _smoothPath(points, size.height);
      if (item.fill) {
        final baseline = size.height - _plotBottomInset;
        final area = Path.from(path)
          ..lineTo(points.last.dx, baseline)
          ..lineTo(points.first.dx, baseline)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                item.color.withValues(alpha: 0.22),
                item.color.withValues(alpha: 0),
              ],
            ).createShader(Offset.zero & size),
        );
      }
      if (points.length == 1) {
        canvas.drawCircle(points.first, 2.6, Paint()..color = item.color);
      } else {
        canvas.drawPath(
          path,
          Paint()
            ..color = item.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      _paintDots(canvas, points, item.color, count);
    }
  }

  /// 数据点：今日放大成实心 + 光晕；7 天档白心圆点；30 天档缩成小实点。
  void _paintDots(Canvas canvas, List<Offset> points, Color color, int count) {
    for (var i = 0; i < points.length; i++) {
      if (i == highlightIndex) {
        canvas
          ..drawCircle(
            points[i],
            6,
            Paint()..color = color.withValues(alpha: 0.18),
          )
          ..drawCircle(points[i], 3.2, Paint()..color = color)
          ..drawCircle(
            points[i],
            3.2,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        continue;
      }
      if (count > 14) {
        canvas.drawCircle(points[i], 1.6, Paint()..color = color);
        continue;
      }
      canvas
        ..drawCircle(points[i], 2.6, Paint()..color = Colors.white)
        ..drawCircle(
          points[i],
          2.6,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
    }
  }

  /// Catmull-Rom → 三次贝塞尔：曲线平滑，控制点纵坐标夹在绘图区内不溢出。
  Path _smoothPath(List<Offset> points, double height) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) return path;
    double clampY(double value) =>
        value.clamp(_plotTopInset, height - _plotBottomInset).toDouble();
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = i == 0 ? points[i] : points[i - 1];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        clampY(p1.dy + (p2.dy - p0.dy) / 6),
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        clampY(p2.dy - (p3.dy - p1.dy) / 6),
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  /// 画一段虚线（网格线）。
  void _drawDashedLine(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint paint, {
    double dash = 4,
    double gap = 4,
  }) {
    final delta = to - from;
    final distance = delta.distance;
    if (distance <= 0) return;
    final unit = delta / distance;
    var travelled = 0.0;
    while (travelled < distance) {
      final end = math.min(travelled + dash, distance);
      canvas.drawLine(from + unit * travelled, from + unit * end, paint);
      travelled = end + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _StatsCurvePainter oldDelegate) {
    if (oldDelegate.axisMax != axisMax ||
        oldDelegate.highlightIndex != highlightIndex ||
        oldDelegate.series.length != series.length) {
      return true;
    }
    for (var i = 0; i < series.length; i++) {
      final previous = oldDelegate.series[i];
      final current = series[i];
      if (previous.color != current.color ||
          previous.fill != current.fill ||
          previous.values.length != current.values.length) {
        return true;
      }
      for (var j = 0; j < current.values.length; j++) {
        if (previous.values[j] != current.values[j]) return true;
      }
    }
    return false;
  }
}

/// 纵向比例：0 在基线、[axisMax] 在绘图区顶部（上下各留一条呼吸边）。
double _plotY(double value, double axisMax, double height) {
  final usable = math.max(1.0, height - _plotTopInset - _plotBottomInset);
  final ratio = axisMax <= 0
      ? 0.0
      : (value / axisMax).clamp(0.0, 1.0).toDouble();
  return _plotTopInset + usable * (1 - ratio);
}

/// 克数轴的满量程：10 / 20 / … / 100 / 150 / … / 500 / 600 …，刻度读起来是整数。
double _gramsAxisMax(double peak) {
  if (peak <= 10) return 10;
  if (peak <= 100) return (peak / 10).ceil() * 10;
  if (peak <= 500) return (peak / 50).ceil() * 50;
  return (peak / 100).ceil() * 100;
}

/// 次数轴的满量程：至少 2、向上取偶数，半量程刻度才是整数。
double _countAxisMax(int peak) {
  final safe = math.max(peak, 2);
  return ((safe + 1) ~/ 2 * 2).toDouble();
}

/// 刻度数字：整数不带小数点，非整数保留 1 位。
String _axisNumber(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value.toStringAsFixed(1);
}

/// 日期横轴标签：7 天逐天标周几；30 天每 5 天标一个日期，今天必标并强调。
List<_AxisLabel> _dayAxisLabels(
  DeviceMessageCatalog messages,
  FeedingStatsReport report, {
  required bool highlightToday,
}) {
  final days = report.days;
  final sparse = days.length > 7;
  final labels = <_AxisLabel>[];
  for (var i = 0; i < days.length; i++) {
    final isLast = i == days.length - 1;
    if (sparse && !isLast && (days.length - 1 - i) % 5 != 0) continue;
    labels.add(
      _AxisLabel(
        fraction: (i + 0.5) / days.length,
        text: sparse
            ? messages.feedingStatsAxisDate(days[i].date)
            : messages.feedingStatsWeekdayShort(
                report.today.date,
                days[i].date,
              ),
        highlight: highlightToday && isLast,
      ),
    );
  }
  return labels;
}

// -----------------------------------------------------------------------------
// 每日出粮
// -----------------------------------------------------------------------------

class _DailyPanel extends StatelessWidget {
  const _DailyPanel({required this.report, required this.messages});

  final FeedingStatsReport report;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final days = report.days;
    final peakGrams = report.peakDay.grams;
    return DeviceCarePanel(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s3 + 2,
        PetSpacing.s4,
        PetSpacing.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(
            title: messages.feedingStatsTrendTitle,
            trailing: FeedingStatsLegendDot(
              fontSize: PetTextSize.micro + 1,
              face: PetColors.coral,
              label: messages.feedingStatsLegendGrams,
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          _StatsCurveChart(
            series: [
              _ChartSeries(
                values: [for (final day in days) day.grams],
                color: PetColors.coral,
                fill: true,
              ),
            ],
            axisMax: _gramsAxisMax(peakGrams),
            tickUnit: messages.feedingStatsGramUnit,
            xLabels: _dayAxisLabels(messages, report, highlightToday: true),
            pointSemantics: [
              for (final day in days)
                messages.feedingStatsDaySemantics(
                  now: report.today.date,
                  date: day.date,
                  grams: day.grams,
                  feeds: day.feeds,
                  skipped: day.skipped,
                ),
            ],
            highlightIndex: days.length - 1,
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            '${messages.feedingStatsPeak(peakGrams)}'
            ' · ${messages.feedingStatsAverage(report.averageGrams)}',
            textScaler: deviceTextScaler,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 计划执行
// -----------------------------------------------------------------------------

class _PlanPanel extends StatelessWidget {
  const _PlanPanel({required this.report, required this.messages});

  final FeedingStatsReport report;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final days = report.days;
    final planned = report.plannedFeeds;
    final executed = report.executedPlannedFeeds;
    final skipped = report.skippedFeeds;
    final missed = report.missedPlannedFeeds;
    final hasPlan = planned > 0;
    final peakCount = days.fold<int>(
      0,
      (peak, day) => math.max(peak, math.max(day.planned, day.executed)),
    );
    return DeviceCarePanel(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s3 + 2,
        PetSpacing.s4,
        PetSpacing.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(
            title: messages.feedingStatsPlanTitle,
            trailing: Text(
              hasPlan
                  ? messages.feedingStatsPercent(report.completionRate)
                  : '—',
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.numberSmall,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          if (!hasPlan)
            SizedBox(
              height: _plotHeight + 6 + _xAxisLabelHeight,
              child: Center(
                child: Text(
                  messages.feedingStatsNoPlan,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            )
          else ...[
            _StatsCurveChart(
              series: [
                _ChartSeries(
                  values: [for (final day in days) day.planned.toDouble()],
                  color: PetColors.coralLine,
                ),
                _ChartSeries(
                  values: [for (final day in days) day.executed.toDouble()],
                  color: PetColors.coral,
                  fill: true,
                ),
              ],
              axisMax: _countAxisMax(peakCount),
              tickUnit: messages.feedingStatsFeedsUnit,
              xLabels: _dayAxisLabels(messages, report, highlightToday: true),
              pointSemantics: [
                for (final day in days)
                  messages.feedingStatsPlanDaySemantics(
                    now: report.today.date,
                    date: day.date,
                    planned: day.planned,
                    executed: day.executed,
                    skipped: day.skipped,
                  ),
              ],
              highlightIndex: days.length - 1,
            ),
            const SizedBox(height: PetSpacing.s2 + 2),
            Wrap(
              spacing: PetSpacing.s3,
              runSpacing: PetSpacing.s1,
              children: [
                FeedingStatsLegendDot(
                  fontSize: PetTextSize.micro + 1,
                  face: PetColors.coral,
                  label: '${messages.feedingStatsExecuted} $executed',
                ),
                FeedingStatsLegendDot(
                  fontSize: PetTextSize.micro + 1,
                  face: PetColors.coralLine,
                  label: messages.feedingStatsPlan(planned),
                ),
                if (skipped > 0)
                  FeedingStatsLegendDot(
                    fontSize: PetTextSize.micro + 1,
                    face: PetColors.warning,
                    label: messages.feedingStatsSkipped(skipped),
                  ),
                if (missed > 0)
                  FeedingStatsLegendDot(
                    fontSize: PetTextSize.micro + 1,
                    face: PetColors.textWarmMuted.withValues(alpha: 0.35),
                    label: '${messages.feedingStatsMissed} $missed',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 进食时段
// -----------------------------------------------------------------------------

class _SlotPanel extends StatelessWidget {
  const _SlotPanel({
    required this.report,
    required this.messages,
    required this.pet,
  });

  final FeedingStatsReport report;
  final DeviceMessageCatalog messages;

  /// 「进食时段」标题旁那枚头像要用的宠物；拿不到时不出头像。
  final HomePet? pet;

  @override
  Widget build(BuildContext context) {
    final slots = report.slots;
    final peak = slots.fold<double>(
      0,
      (value, slot) => math.max(value, slot.grams),
    );
    final pet = this.pet;
    return DeviceCarePanel(
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s3 + 2,
        PetSpacing.s4,
        PetSpacing.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(
            title: messages.feedingStatsSlotTitle,
            titleTrailing: pet == null
                ? null
                : _SlotPetAvatar(
                    pet: pet,
                    semanticLabel: messages.feedingStatsSlotPetAvatar(pet.name),
                  ),
          ),
          const SizedBox(height: PetSpacing.s3),
          _StatsCurveChart(
            series: [
              _ChartSeries(
                values: [for (final slot in slots) slot.grams],
                color: PetColors.coral,
                fill: true,
              ),
            ],
            axisMax: _gramsAxisMax(peak),
            tickUnit: messages.feedingStatsGramUnit,
            xLabels: [
              for (var i = 0; i < slots.length; i++)
                _AxisLabel(
                  fraction: (i + 0.5) / slots.length,
                  text: _slotLabel(messages, slots[i].slot),
                ),
            ],
            pointSemantics: [
              for (final slot in slots)
                messages.feedingStatsSlotSemantics(
                  slot: _slotLabel(messages, slot.slot),
                  grams: slot.grams,
                  feeds: slot.feeds,
                ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            messages.feedingStatsSlotSummary(
              feeds: report.totalFeeds,
              grams: report.totalGrams,
            ),
            textScaler: deviceTextScaler,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }

  String _slotLabel(DeviceMessageCatalog messages, FeedingStatsTimeSlot slot) =>
      switch (slot) {
        FeedingStatsTimeSlot.morning => messages.feedingStatsSlotMorning,
        FeedingStatsTimeSlot.noon => messages.feedingStatsSlotNoon,
        FeedingStatsTimeSlot.evening => messages.feedingStatsSlotEvening,
        FeedingStatsTimeSlot.night => messages.feedingStatsSlotNight,
      };
}

/// 「进食时段」标题旁那枚宠物头像：把「**宠物在吃**」和「设备在出粮」在视觉上分开
/// （用户口径 2026-11-23：想区分「喂食」和「进食」，给「进食时段」加个宠物头像）。
///
/// 图源走全 App 同一份头像口径：服务端签名的 `avatarUrl` 优先，本地图只当占位与兜底
/// （收口在 [PetAvatarImage]）；本地图按**品种头像**取（[petBreedAvatarAssetFor]：
/// 专属图 → 同品种主图 → 犬 / 猫通用头像），而不是物种立绘——26dp 的圆里立绘只会
/// 裁出一段身子，认不出是谁。
class _SlotPetAvatar extends StatelessWidget {
  const _SlotPetAvatar({required this.pet, required this.semanticLabel});

  /// 头像直径：比标题（14dp 粗体）高约一倍，是标题旁的一枚标识而不是控件。
  static const double diameter = 26;

  /// 白卡上不用白环（看不见），改用浅珊瑚细描边把圆形勾出来。
  static const double ring = 1.5;

  final HomePet pet;

  /// 读屏文案（「毛球的头像」）：头像本身是图，语义不能只靠视觉。
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final asset =
        petBreedAvatarAssetFor(pet.breed ?? '', pet.species.name) ??
        PetAssets.breedDogGeneric;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: PetColors.peach,
          shape: BoxShape.circle,
          border: Border.all(color: PetColors.coralLine, width: ring),
        ),
        child: ClipOval(
          child: PetAvatarImage(
            asset: asset,
            networkUrl: pet.avatarUrl,
            imageKey: const ValueKey('feeding-stats-slot-pet-avatar'),
            fit: BoxFit.cover,
            alignment: Alignment.center,
            decodeWidth: (diameter * 3).round(),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 共用小件
// -----------------------------------------------------------------------------

/// 面板标题行：左标题，右可选的图例 / 数值。
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.title, this.titleTrailing, this.trailing});

  final String title;

  /// 紧跟在标题文字右侧的标识件（目前只有「进食时段」那枚宠物头像）。
  ///
  /// 为什么在标题文字后面：头像要与标题读成一组，放到整行最右侧会被读成两件事；
  /// 为什么不放在标题前面：那会让这一块面板的标题相对另外两块缩进，三块标题不再左对齐。
  final Widget? titleTrailing;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  textScaler: deviceTextScaler,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              if (titleTrailing != null) ...[
                const SizedBox(width: PetSpacing.s2),
                titleTrailing!,
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: PetSpacing.s2),
          trailing!,
        ],
      ],
    );
  }
}
