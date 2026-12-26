// 项圈详情「地图」tab 顶部的体表温度胶囊。
//
// 从 `collarTemperatureStateProvider`（autoDispose family by license）取状态。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import 'devices_collar_temperature_controller_notifier.dart';

import '../theme/pet_typography.dart';

/// 项圈体表温度卡的展示投影（加载中 / 有数据 / 无数据 / 失败四态共用一套取值）。
typedef CollarTemperatureView = ({
  /// 主值：`38.6℃`（保留 1 位小数）；无可展示读数时为 `0.0℃`（0 + 单位）。
  String value,

  /// 状态标签文案（正常 / 高温中）；加载中 / 无数据 / 失败时为 null（不显示标签）。
  String? status,

  /// 是否处于高温告警：决定状态标签与主值是否用警示色。
  bool highAlarm,

  /// 是否已拿到可展示的读数（决定地图胶囊右侧是否还留一段文字）。
  bool hasReading,

  /// 主值下方一行：采样时刻 / 正在同步 / 暂无数据 / 同步失败。
  String subtitle,

  /// 失败态（含「有旧值时刷新失败」）可点击重试。
  bool retryable,

  /// 读屏文案：标题 + 数值 + 状态 + 采样时刻。
  String semantics,
});

/// 由控制器状态推导项圈体表温度的展示内容。
///
/// 四种状态：加载中（无历史值）/ 有数据 / 无数据（hasData=false）/
/// 加载失败（有历史值时继续展示历史值，仅副标题提示失败）。
/// 2026-11-19 用户口径：「默认空值全部改成默认值 0 + 单位」——无数据 / 加载 /
/// 失败时主值展示 `0.0℃`（英文 `0.0 °C`），副标题仍说明「暂无数据 / 正在同步 /
/// 同步失败」；没有采样时刻时副标题保留 `—`（时间不属于「0 + 单位」）。
CollarTemperatureView collarTemperatureView(
  CollarTemperatureState state,
  DeviceMessageCatalog messages,
) {
  final temperature = state.temperature;
  final placeholder = messages.collarTemperaturePlaceholder;
  final zeroValue = messages.collarTemperatureCelsius(0);
  if (temperature != null && temperature.hasData) {
    final value = messages.collarTemperatureCelsius(temperature.celsius);
    final status = temperature.isHighAlarm
        ? messages.collarTemperatureHigh
        : messages.collarTemperatureNormal;
    final clock = collarTemperatureClock(temperature.reportedAt);
    final syncedAt = clock == null
        ? null
        : messages.collarTemperatureSyncedAt(clock);
    // 刷新失败但还留着最近一次读数：主值与状态照旧展示，只把副标题换成失败提示。
    final failed = state.failure != null;
    final subtitle = failed
        ? '${messages.collarTemperatureFailed} · '
              '${messages.collarTemperatureRetry}'
        : (syncedAt ?? placeholder);
    return (
      value: value,
      status: status,
      highAlarm: temperature.isHighAlarm,
      hasReading: true,
      subtitle: subtitle,
      retryable: failed,
      semantics: messages.collarTemperatureSemantics(
        value: value,
        status: status,
        detail: failed ? subtitle : syncedAt,
      ),
    );
  }
  if (state.failure != null) {
    return (
      value: zeroValue,
      status: null,
      highAlarm: false,
      hasReading: false,
      subtitle:
          '${messages.collarTemperatureFailed} · ${messages.collarTemperatureRetry}',
      retryable: true,
      semantics: messages.collarTemperatureFailureSemantics,
    );
  }
  if (state.loading || !state.hasLoaded) {
    return (
      value: zeroValue,
      status: null,
      highAlarm: false,
      hasReading: false,
      subtitle: messages.collarTemperatureLoading,
      retryable: false,
      semantics: messages.collarTemperatureSemantics(
        status: messages.collarTemperatureLoading,
      ),
    );
  }
  // hasData=false：设备从未上报过体表温度，主值按 0.0℃ 展示，副标题报「暂无数据」。
  return (
    value: zeroValue,
    status: null,
    highAlarm: false,
    hasReading: false,
    subtitle: messages.collarTemperatureEmpty,
    retryable: false,
    semantics: messages.collarTemperatureSemantics(
      status: messages.collarTemperatureEmpty,
    ),
  );
}

/// 采样时刻的本地时钟（HH:mm）；没有有效采样时间时为 null。
String? collarTemperatureClock(DateTime? reportedAt) {
  if (reportedAt == null) return null;
  final local = reportedAt.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// 项圈详情「地图」tab 顶部悬浮胶囊：`🌡 体温 38.6℃ ｜ 正常`（不展示采样时刻）。
///
/// 只展示不响应点击（失败态例外：点一下重试），不参与地图手势；高温时图标、
/// 主值与状态文字统一转暖红，让用户在地图页也能第一时间发现异常。
class CollarTemperaturePill extends ConsumerStatefulWidget {
  const CollarTemperaturePill({super.key, required this.license});

  /// 设备物理标识（不是 deviceId）。
  final String license;

  @override
  ConsumerState<CollarTemperaturePill> createState() =>
      _CollarTemperaturePillState();
}

class _CollarTemperaturePillState extends ConsumerState<CollarTemperaturePill> {
  bool _listening = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    _load();
  }

  @override
  void didUpdateWidget(covariant CollarTemperaturePill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.license == widget.license) return;
    _load();
  }

  /// 与完整卡一致：首帧后触发一次加载，失败重试走 [_retry]。
  void _load() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(collarTemperatureStateProvider(widget.license).notifier)
            .load(),
      );
    });
  }

  void _retry() {
    unawaited(
      ref
          .read(collarTemperatureStateProvider(widget.license).notifier)
          .refresh(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final view = collarTemperatureView(
      ref.watch(collarTemperatureStateProvider(widget.license)),
      messages,
    );
    // 2026-12-02 用户口径：「把这个时间去掉吧，不要展示这个时间了」——地图胶囊
    // 不再展示体温采样时刻；只有无读数（加载 / 暂无 / 失败）或需要重试时，
    // 才在右侧补一段短文案。
    final String? detail = view.hasReading && !view.retryable
        ? null
        : view.subtitle;
    final accent = view.highAlarm ? PetColors.danger : PetColors.coral;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width - 32,
      ),
      child: Semantics(
        container: true,
        button: view.retryable,
        // 有读数且不需要重试时，读屏也不再带采样时刻。
        label: view.hasReading && !view.retryable
            ? messages.collarTemperatureSemantics(
                value: view.value,
                status: view.status,
              )
            : view.semantics,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: view.retryable ? _retry : null,
          child: Container(
            key: const ValueKey('devices-collar-temperature-pill'),
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xF7FFFFFF),
              border: Border.all(color: const Color(0xFFEFE6DF)),
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1C0F172A),
                  offset: Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              // 2026-11-19 用户口径：「体温 / 度数 / 正常」这些字必须一条水平线、
              // 一个字号——四段文字统一 cardTitle（15）+ single 行高（1.2），
              // 行盒等高后居中即共用同一条基线；层级只靠字重与颜色区分
              // （标签 600 暖灰 / 主值 800 深墨 / 状态 700 绿或红 / 时间 400 暖灰）。
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(LucideIcons.thermometer, size: 20, color: accent),
                const SizedBox(width: 7),
                Text(
                  messages.collarTemperatureShortLabel,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  view.value,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: view.highAlarm
                        ? PetColors.text
                        : const Color(0xFF111827),
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                if (view.status case final status?) ...[
                  const SizedBox(width: 9),
                  Container(
                    width: 1,
                    height: 16,
                    color: const Color(0xFFE5E7EB),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    status,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: view.highAlarm
                          ? PetColors.danger
                          : PetColors.success,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
                if (detail != null) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: view.retryable
                            ? PetColors.danger
                            : const Color(0xFF4B5563),
                        fontSize: PetTextSize.cardTitle,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.regular,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
