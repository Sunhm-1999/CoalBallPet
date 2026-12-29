// 喂食器设备详情与设备列表卡片。
//
// 2026-11-12 用户口径（逐字）：「去掉播放器下面的今日进食、当前余量、今日喂食、
// 下次喂食」——详情页顶部不再挂四列白色摘要卡；无摄像头喂食器只保留三枚圆
// （当前余粮 / 今日喂食 / 下次喂食），数据全部取自真实链路：
//   * 当前余粮：`GET .../feeder_storage`（设备真实上报克数，无数据时占位）；
//   * 今日喂食：`GET .../feeding_records/summary`（服务端统一自然日口径）；
//   * 下次喂食：`GET .../schedules?kind=feeding` 里启用计划的下一次执行时刻。
// 设备列表卡片保留背景照片，并在照片上叠真实余粮数据（百分比 / 克数 / 状态行）。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_control_models.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import 'devices_common.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';
import 'devices_schedule_mapping.dart';
import 'devices_schedules_controller_notifier.dart';

import '../theme/pet_typography.dart';

/// 粮仓余量在各展示位共用的一套文案与数值口径。
typedef FeederStorageView = ({
  /// 真实余量克数（`1200 g`）；无数据时为占位符。
  /// 详情摘要的仪表主值与功能页状态行都用它。
  String value,

  /// 百分比主值（`60%`，按 2000 g 满仓折算）；无数据时为占位符。
  String percent,

  /// 百分比进度弧的 0~1 比值；无有效数据时为 null（只画轨道、不画进度弧）。
  double? progress,

  /// 折算基准（`满仓 2000 g`）：与百分比同屏展示，让折算口径有据可查。
  String capacity,

  /// 仪表下方短标签（详情摘要用）：有数据时是「当前余粮」，其余状态是状态名。
  String gaugeLabel,

  /// 状态列主文案（功能页状态行用）：新鲜度时间 / 状态名 / 重试引导。
  String statusValue,

  /// 卡片状态行（列表卡片用）：每个元素渲染成一行（陈旧提示 / 失败与重试引导 /
  /// 同步中 / 暂无数据）。数据正常且新鲜时为空列表：卡片不再展示
  /// 「最近上报 / 刚刚」这类新鲜度文案。失败态刻意拆成「同步失败」+「点击重试」
  /// 两行：320dp 窄屏下环右侧只剩约 56dp，合成一行会被挤到三行。
  List<String> statusLines,

  /// 读屏文案。
  String semantics,

  /// 失败态：余量区域可点击重试（不清空已有值）。
  bool retryable,
});

/// 由控制器状态推导展示内容。
///
/// 四种状态：加载中（无历史值）/ 有数据 / 无数据（hasData=false）/
/// 加载失败（有历史值时继续展示历史值，仅状态行提示失败）。
///
/// 2026-11-19 用户口径：「默认空值全部改成默认值 0 + 单位」——无数据时余粮
/// 按 `0 g` / `0%` 展示，不再留 `—`；时间 / 状态类占位仍走
/// `_feederStoragePlaceholder`。
FeederStorageView feederStorageView(
  FeederStorageState state,
  DeviceMessageCatalog messages, {
  DateTime? now,
}) {
  final moment = now ?? DateTime.now();
  final storage = state.storage;
  // 折算基准是固定的产品口径，任何状态下都可展示，让百分比有据可查。
  final capacity = messages.feederStorageCapacity(
    FeederStorage.nominalCapacityGrams,
  );
  final zeroValue = messages.feederStorageWeight(0);
  final zeroPercent = messages.feederStoragePercent(0);
  if (storage != null && storage.hasData) {
    final reportedAt = storage.reportedAt;
    final freshness = reportedAt == null
        ? _feederStoragePlaceholder
        : messages.feederStorageReportedAt(moment, reportedAt);
    final percent = storage.remainingPercent;
    return (
      value: messages.feederStorageWeight(storage.remainingWeight),
      percent: percent == null
          ? zeroPercent
          : messages.feederStoragePercent(percent),
      progress: storage.remainingProgress,
      capacity: capacity,
      gaugeLabel: messages.feederStorageLabel,
      statusValue: freshness,
      // 数据仍在新鲜度阈值内时不占位（卡片不展示新鲜度文案）；
      // 超过 6 小时提示这是最近一次同步值。
      //
      // 2026-11-12 用户口径（逐字）：「当前余粮右边的数据不要同步失败和点击重试」
      // ——刷新失败时不再往状态行塞「同步失败 / 点击重试」，只保留已有余量。
      statusLines: storage.isStaleAt(moment)
          ? <String>[messages.feederStorageStaleLabel]
          : const <String>[],
      semantics: messages.feederStorageSemantics(
        messages.feederStorageDataSemantics(
          grams: storage.remainingWeight,
          percent: percent,
          freshness: freshness,
        ),
      ),
      retryable: state.failure != null,
    );
  }
  if (state.failure != null) {
    return (
      value: zeroValue,
      percent: zeroPercent,
      progress: null,
      capacity: capacity,
      gaugeLabel: messages.feederStorageFailed,
      statusValue: messages.feederStorageFailed,
      statusLines: const <String>[],
      semantics: messages.feederStorageSemantics(
        messages.feederStorageFailureSemantics,
      ),
      retryable: true,
    );
  }
  if (state.loading || !state.hasLoaded) {
    return (
      value: zeroValue,
      percent: zeroPercent,
      progress: null,
      capacity: capacity,
      gaugeLabel: messages.feederStorageLoading,
      statusValue: messages.feederStorageLoading,
      statusLines: <String>[messages.feederStorageLoading],
      semantics: messages.feederStorageSemantics(messages.feederStorageLoading),
      retryable: false,
    );
  }
  // hasData=false：设备从未上报过粮仓数据，数值按 0 g / 0% 展示，状态行报「暂无数据」。
  return (
    value: zeroValue,
    percent: zeroPercent,
    progress: null,
    capacity: capacity,
    gaugeLabel: messages.feederStorageEmpty,
    statusValue: messages.feederStorageEmpty,
    statusLines: <String>[messages.feederStorageEmpty],
    semantics: messages.feederStorageSemantics(messages.feederStorageEmpty),
    retryable: false,
  );
}

/// 余粮等级配色：充足（≥50%）绿、一般（≥20%）橙、不足（<20%）红。
///
/// 2026-11-12 用户口径（逐字）：「当前余粮的数值颜色和圆颜色应该是要划分等级的呀，
/// 充足肯定是绿色」。无数据（progress 为 null）时沿用橙色。
({Color ring, Color ink}) feederStorageLevelColors(double? progress) {
  if (progress == null) {
    return (ring: const Color(0xFF4397F7), ink: const Color(0xFF135DB3));
  }
  if (progress >= 0.5) {
    return (ring: const Color(0xFF5BB663), ink: const Color(0xFF2F7D3A));
  }
  if (progress >= 0.2) {
    return (ring: const Color(0xFF4397F7), ink: const Color(0xFF135DB3));
  }
  return (ring: const Color(0xFFE05B4A), ink: const Color(0xFFB33A2E));
}

/// 时间 / 状态类占位；数值（余粮 / 百分比）已改为 `0 g` / `0%`。
const _feederStoragePlaceholder = '—';

class FeederDetailSummary extends ConsumerWidget {
  const FeederDetailSummary({
    super.key,
    this.license = '',
    this.deviceId = '',
    this.todayFeedCount,
  });

  /// 设备物理标识（不是 deviceId）；为空时保持占位，不请求余量 / 汇总接口。
  final String license;

  /// 设备业务 ID（计划接口按 deviceId 查询）；为空时不查计划。
  final String deviceId;

  /// 演示 / 出图兜底次数：只在显式传入、且没有装配真实汇总数据源时使用。
  /// 生产详情页不传，永远以服务端汇总为准（真实的 0 次也照实展示）。
  final int? todayFeedCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    // 2026-11-12 用户口径（逐字）：「去掉播放器下面的今日进食、当前余量、今日喂食、
    // 下次喂食」——顶部信息带不再挂白色四列摘要卡，无摄像头喂食器只留三枚圆
    // （余量 / 今日喂食 / 下次喂食）。三枚圆的数据仍是真实链路：
    //   * 余量：设备上报克数（无上报才占位，不展示 0 g）；
    //   * 今日喂食：服务端自然日汇总，真实 0 次也照实展示；
    //   * 下次喂食：启用中的喂食计划里最近的一次执行时刻（本地时区 `HH:mm`），
    //     没有启用的计划、或计划尚未加载完成时展示占位符。
    final storageView = feederStorageView(
      ref.watch(feederStorageStateProvider(license)),
      messages,
    );
    const ringSize = 104.0;
    final summary = ref.watch(feedingSummaryStateProvider(license)).summary;
    final fallbackCount = todayFeedCount;
    final todayFeedValue = summary != null
        ? messages.feederFeedCountLabel(summary.todayCount)
        : fallbackCount != null
        ? messages.feederFeedCountLabel(fallbackCount)
        : messages.feederFeedCountLabel(0);
    // 计划状态与计划页共用同一个 family query：计划页保存 / 删除 / 开关后，
    // 这里监听到的是同一份状态，不需要额外刷新。
    final queryDeviceId = deviceId.trim();
    final schedulesState = queryDeviceId.isEmpty
        ? null
        : ref.watch(
            deviceSchedulesStateProvider(
              DeviceScheduleQuery(
                deviceId: queryDeviceId,
                kind: DeviceScheduleKind.feeding,
              ),
            ),
          );
    final schedules = schedulesState?.phase == DeviceSchedulesPhase.content
        ? schedulesState!.schedules
        : null;
    final nextFeed = schedules == null
        ? null
        : nextScheduleRunAt(schedules, DateTime.now());
    // 2026-11-12 用户口径（逐字）：「顶部的当前余额和今日喂食模块的右边增加一个圆，
    // 是下次喂食的时间」——三枚圆（余粮 / 今日喂食 / 下次喂食）均分，外环 104dp。
    final nextFeedValue = nextFeed == null
        ? _feederStoragePlaceholder
        : scheduleClockLabel(nextFeed.hour * 60 + nextFeed.minute);
    return Padding(
      // 2026-11-12 用户口径（逐字）：「喂食记录的模块包括图标标题好像距离上面的圆
      // 的距离有点大」——底部内距 16 → 8，紧接下方记录模块。
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: CircularDeviceGauge(
                size: ringSize,
                inset: 9,
                showTrack: false,
                progress: storageView.progress,
                // 2026-11-12：余粮按等级着色（充足绿 / 一般橙 / 不足红）。
                progressColor: feederStorageLevelColors(
                  storageView.progress,
                ).ring,
                trackColor: const Color(0xFFEEF0F4),
                value: storageView.percent,
                label: messages.feederStorageLabel,
                // 2026-11-12 用户口径（逐字）：「当前余额的数值颜色和圆环的一致呀」
                // ——余粮数值跟随等级色（与进度环同色），标签仍正文黑。
                valueColor: feederStorageLevelColors(storageView.progress).ring,
                valueSize: 24,
                labelColor: const Color(0xFF111827),
                labelSize: 10,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.center,
              child: CircularDeviceGauge(
                size: ringSize,
                inset: 9,
                showTrack: false,
                progress: null,
                progressColor: const Color(0xFF4397F7),
                trackColor: const Color(0xFFEEF0F4),
                value: todayFeedValue,
                label: messages.feederTodayFeedLabel,
                valueColor: const Color(0xFF111827),
                valueSize: 24,
                labelColor: const Color(0xFF111827),
                labelSize: 10,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: CircularDeviceGauge(
                size: ringSize,
                inset: 9,
                showTrack: false,
                progress: null,
                progressColor: const Color(0xFF4397F7),
                trackColor: const Color(0xFFEEF0F4),
                value: nextFeedValue,
                label: messages.feederNextFeedLabel,
                valueColor: const Color(0xFF111827),
                valueSize: 22,
                labelColor: const Color(0xFF111827),
                labelSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---- 喂食器卡片组件（设备列表） ----
///
/// 2026-11-11 用户口径：恢复旧样式——**余粮百分比 + 真实克数 + 状态行**重新浮在背景
/// 照片上。数据全部来自 [feederStorageStateProvider]（设备真实上报值）：百分比按
/// 2000 g 满仓折算，克数取真实上报值，状态行展示同步中 / 失败重试 / 无数据 / 最近
/// 一次同步等真实状态；没有上报时不伪造 0 g 或 0%。
class FeederDeviceOverview extends ConsumerWidget {
  const FeederDeviceOverview({
    super.key,
    required this.license,
    required this.onTap,
  });

  /// 设备物理标识（不是 deviceId）；为空时保持占位，不请求接口。
  final String license;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(feederStorageStateProvider(license));
    final messages = ref.watch(deviceMessagesProvider);
    final view = feederStorageView(state, messages);
    // 2026-11-12 用户口径（逐字）：「所有喂食器，包括有摄像头、无摄像头、入口卡片的
    // 当前余粮右边的数据应该是今日喂食」——卡片右侧那圈显示今日喂食次数。
    final summary = ref.watch(feedingSummaryStateProvider(license)).summary;
    final todayFeedValue = summary == null
        ? messages.feederFeedCountLabel(0)
        : messages.feederFeedCountLabel(summary.todayCount);
    final content = Container(
      key: const ValueKey('devices-feeder-overview'),
      height: 142,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(color: Color(0xFFFFFFFF)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 透明底产品图放在左侧，余粮环与今日喂食次数放在右侧。
          const DeviceProductBackdrop(
            asset: deviceFeederProductAsset,
            tintColors: [
              Color(0xFFFFF7ED),
              Color(0xFFFFFFFF),
              Color(0xFFF3EEE6),
            ],
            tintStops: [0, 0.54, 1],
            imageWidthFactor: 0.34,
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Expanded(flex: 34, child: SizedBox.shrink()),
                Expanded(
                  flex: 66,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularDeviceGauge(
                            size: deviceOverviewRingSize,
                            inset: 8,
                            // 按 2000 g 标称容量折算的余粮占比；
                            // 无可用余量（加载中 / 暂无数据 / 失败）时只画轨道不画弧。
                            progress: view.progress,
                            // 2026-11-12 用户口径（逐字）：「卡片入口的当前余粮的内圆怎么背后
                            // 的灰色显示出来了」——去掉灰轨道，与详情页一样纯白圆面。
                            showTrack: false,
                            // 2026-11-12：余粮按等级着色（充足绿 / 一般橙 / 不足红）。
                            progressColor: feederStorageLevelColors(
                              view.progress,
                            ).ring,
                            trackColor: const Color(0xFFEEF0F4),
                            value: view.percent,
                            label: messages.feederStorageLabel,
                            // 数值与进度环同色（等级色）。
                            valueColor: feederStorageLevelColors(
                              view.progress,
                            ).ring,
                            valueSize: 22,
                            labelColor: const Color(0xFF111827),
                            labelSize: 10,
                          ),
                          const SizedBox(width: 32),
                          // 右侧圆形指标盘：今日喂食次数 + 标签。
                          _FeederMetricsCircle(
                            value: todayFeedValue,
                            label: messages.feederTodayFeedLabel,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: view.semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // 失败态点击余量区域重试（不清空已有值）；其余状态点击进入设备详情。
        onTap: view.retryable
            ? () => ref
                  .read(feederStorageStateProvider(license).notifier)
                  .refresh()
            : onTap,
        child: content,
      ),
    );
  }
}

/// 喂食器卡片右侧的**圆形指标盘**：真实克数 + 折算基准（+ 状态行）。
///
/// 几何完全对齐左侧的 [CircularDeviceGauge]：同尺寸（[deviceOverviewRingSize]）、
/// 同 8dp 轨道内衬、白内圆 + 发丝描边；差别只在轨道是纯色（没有进度弧）而已。
/// 文案在圆内居中：「1440 g」为主值，下面一行折算基准与状态行（只在需要时出现）。
class _FeederMetricsCircle extends StatelessWidget {
  const _FeederMetricsCircle({required this.value, required this.label});

  /// 主值（今日喂食次数，如「2 次」）。
  final String value;

  /// 主值下方的标签（「今日喂食」）。
  final String label;

  @override
  Widget build(BuildContext context) {
    // 2026-11-12 用户口径（逐字）：「今日喂食的圆形怎么有层灰色的背景卡片，跟详情页
    // 一样是纯白色的呀，大小跟当前余额一样大」——去掉外圈灰色卡片/环，直接是
    // 与左侧余粮圆同尺寸（deviceOverviewRingSize）的纯白圆面。
    return SizedBox.square(
      dimension: deviceOverviewRingSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE8DBD2)),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FeederOverviewLine(
                  text: value,
                  color: const Color(0xFF111827),
                  fontSize: PetTextSize.pageTitle,
                  lineHeight: 1.2,
                ),
                const SizedBox(height: 5),
                _FeederOverviewLine(
                  text: label,
                  color: const Color(0xFF111827),
                  fontSize: PetTextSize.micro,
                  lineHeight: 1.3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片文字列的一行：窄屏（320dp 屏下卡片内容宽 244dp、圆内只剩约 56dp）或
/// 数值较长（如 12500 g）时按需等比缩小，不改变字号取值、不换行、不裁切文字。
class _FeederOverviewLine extends StatelessWidget {
  const _FeederOverviewLine({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.lineHeight,
  });

  final String? text;
  final Color color;
  final double fontSize;
  final double lineHeight;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text ?? '',
        maxLines: 1,
        textScaler: deviceTextScaler,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          height: lineHeight,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}
