// 喂食器设备列表卡片与余粮展示口径。
//
// 设备列表卡片保留背景照片，并在照片上叠真实余粮数据（百分比 / 克数 / 状态行）。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import 'devices_common.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';

import '../theme/pet_typography.dart';

/// 粮仓余量在各展示位共用的一套文案与数值口径。
typedef FeederStorageView = ({
  /// 真实余量克数（`1200 g`）；无数据时为占位符。
  /// 功能页状态行 / 卡片展示用它。
  String value,

  /// 百分比主值（`60%`，按 2000 g 满仓折算）；无数据时为占位符。
  String percent,

  /// 百分比进度弧的 0~1 比值；无有效数据时为 null（只画轨道、不画进度弧）。
  double? progress,

  /// 状态列主文案（功能页状态行用）：新鲜度时间 / 状态名 / 重试引导。
  String statusValue,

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
      statusValue: freshness,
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
      statusValue: messages.feederStorageFailed,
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
      statusValue: messages.feederStorageLoading,
      semantics: messages.feederStorageSemantics(messages.feederStorageLoading),
      retryable: false,
    );
  }
  // hasData=false：设备从未上报过粮仓数据，数值按 0 g / 0% 展示，状态行报「暂无数据」。
  return (
    value: zeroValue,
    percent: zeroPercent,
    progress: null,
    statusValue: messages.feederStorageEmpty,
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
    // 所有喂食器（含入口卡片）的当前余粮右边显示今日喂食次数。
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
