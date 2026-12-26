// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../device/device_control_repository.dart';
import '../device/device_idempotency_key_pool.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_app_background.dart';
import 'devices_collar_common.dart';
import 'devices_common_actions.dart';
import 'devices_common_constants.dart';
import 'devices_common_tap.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

/// 项圈详情「功能」二级页。
///
/// 「声光报警」操作暂时下线（设备侧能力就绪后再加回）：操作卡与处理函数保留在
/// 本文件内，取消 [build] 里的注释即可恢复。当前页面展示「设备设置」入口卡。
class CollarFunctionPage extends ConsumerStatefulWidget {
  const CollarFunctionPage({
    required this.device,
    required this.onBack,
    required this.onNotice,
    this.onOpenSettings,
    this.showHeader = true,
    this.bottomBarInset = 0,
    super.key,
  });

  final DeviceSummary? device;
  final VoidCallback onBack;
  final ValueChanged<String> onNotice;
  final VoidCallback? onOpenSettings;

  /// 是否由页面自己渲染顶栏；项圈详情 tab 容器统一渲染共享顶栏时为 false。
  final bool showHeader;

  /// 屏幕底部被**浮动导航栏**（项圈详情那条 4 项底栏）占据的高度，默认 0。
  ///
  /// 容器里本页铺满整屏（地图类 tab 的地图画到屏幕底边，让导航栏顶部圆角外侧露出
  /// 地图），本页是列表，靠这条底部留白保证最后一张卡不被那条栏压住；
  /// 独立使用（无底栏）时为 0，与改造前逐值一致。
  final double bottomBarInset;

  @override
  ConsumerState<CollarFunctionPage> createState() => _CollarFunctionPageState();
}

class _CollarFunctionPageState extends ConsumerState<CollarFunctionPage> {
  bool _alarmPending = false;

  /// 项圈报警开关的目标状态：成功响应回来前保持上次服务端确认值。
  bool _continuousAlarm = false;
  bool _continuousAlarmPending = false;
  final DeviceIdempotencyKeyPool _alarmToggleKeys = DeviceIdempotencyKeyPool();

  /// 触发一键报警：每次点击让设备播放一次报警音，pending 防连点。
  Future<void> _playAlarm() async {
    if (_alarmPending) return;
    final license = widget.device?.license ?? '';
    if (!(widget.device?.isOwner ?? true)) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    final Object repository =
        ref.read(deviceRepositoryProvider) ?? const PreviewDeviceRepository();
    final messages = ref.read(deviceMessagesProvider);
    if (repository is! CollarAlarmRepository || license.trim().isEmpty) {
      widget.onNotice(messages.collarNoDeviceNotice);
      return;
    }
    setState(() => _alarmPending = true);
    final result = await repository.playCollarAlarm(license: license);
    if (!mounted) return;
    setState(() => _alarmPending = false);
    switch (result) {
      case DeviceSucceeded<DevicePlayAlarmResult>():
        widget.onNotice(messages.collarAlarmSentNotice);
      case DeviceFailed<DevicePlayAlarmResult>(:final failure):
        if (failure.kind != DeviceFailureKind.cancelled) {
          widget.onNotice(
            collarAlarmFailureMessage(failure, messages: messages),
          );
        }
    }
  }

  /// 项圈报警开关（`POST /devices/items/{license}/collar_alarm`）。
  ///
  /// 幂等状态设置：直接传目标状态，成功后以响应里的 `enabled` 为准；
  /// 该接口只把命令写入服务端队列，文案不得提示设备已开始报警。
  Future<void> _setContinuousAlarm(bool enabled) async {
    if (_continuousAlarmPending) return;
    final license = widget.device?.license?.trim() ?? '';
    if (license.isEmpty) {
      widget.onNotice(ref.read(deviceMessagesProvider).collarNoDeviceNotice);
      return;
    }
    if (!(widget.device?.isOwner ?? true)) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    final repository = ref.read(deviceControlRepositoryProvider);
    final messages = ref.read(deviceMessagesProvider);
    if (repository == null) {
      // 原型/预览：没有控制数据源时只切换本地演示状态。
      setState(() => _continuousAlarm = enabled);
      widget.onNotice(
        enabled
            ? messages.collarContinuousAlarmOnNotice
            : messages.collarContinuousAlarmOffNotice,
      );
      return;
    }
    setState(() => _continuousAlarmPending = true);
    final signature = 'collar_alarm|$license|$enabled';
    final result = await repository.setCollarAlarm(
      license: license,
      enabled: enabled,
      idempotencyKey: _alarmToggleKeys.keyFor(signature),
    );
    if (!mounted) return;
    setState(() => _continuousAlarmPending = false);
    switch (result) {
      case DeviceSucceeded<DeviceCollarAlarmResult>(:final value):
        // 成功后释放幂等键：用户再次切换视为新操作。
        _alarmToggleKeys.release(signature);
        setState(() => _continuousAlarm = value.enabled);
        widget.onNotice(
          messages.deviceCommandQueuedMessage(
            value.enabled
                ? messages.collarAlarmStartCommand
                : messages.collarAlarmStopCommand,
          ),
        );
      case DeviceFailed<DeviceCollarAlarmResult>(:final failure):
        final message = messages.collarAlarmFailureMessage(failure);
        if (message.isNotEmpty) widget.onNotice(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final messages = ref.watch(deviceMessagesProvider);
    // 页面底：与设备页 / 毛球小屋 / 「我的」同一张草坪插画模糊底（[PetAppBackground]，
    // 用户口径 2026-10-15：「把 app 的所有页面背景都换为跟毛球小屋、设备页一样的
    // 图片➕模糊效果的背景」）。本页是项圈详情的「功能」Tab 内容，由
    // `devices_collar_tabs.dart` 用 `Positioned.fill` 铺满整屏——原先这层平坦暖粉
    // `0xFFFFF3EE` 会把设备页外层的草坪底整块盖住。
    return Stack(
      fit: StackFit.expand,
      children: [
        const PetAppBackground(paintBaseWhileLoading: false),
        Column(
          key: const ValueKey('devices-collar-function-page'),
          children: [
            if (widget.showHeader)
              CollarCareHeader(
                title: messages.collarTabTitles[3],
                onBack: widget.onBack,
                topInset: safeTop,
              )
            else
              // 容器统一渲染共享顶栏时，保留同高度的留白避免内容被顶栏遮挡。
              SizedBox(height: safeTop + PetSizes.pageHeaderHeight),
            Expanded(
              child: Stack(
                children: [
                  ListView(
                    // 2026-10-27 用户口径：「快捷功能页面里的设备设置怎么距离顶部那么远」——
                    // 顶上原来叠了两层：列表 top 16 + 首个 child 的 12（那条 12 是给
                    // 声光报警 / 语音对讲两张卡留的间距，两张卡下线后成了纯空白）。
                    // 现在只剩 top 12：设备设置卡直接贴着顶栏下方 12dp，与其它二级页
                    // 首卡的距离一致。
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      32 + widget.bottomBarInset,
                    ),
                    children: [
                      // 声光报警暂时下线（设备侧能力就绪后再加回）。
                      // _CollarFunctionAlarmCard(
                      //   pending: _alarmPending,
                      //   onTap: _playAlarm,
                      //   continuous: _continuousAlarm,
                      //   continuousPending: _continuousAlarmPending,
                      //   onContinuousChanged: (value) =>
                      //       unawaited(_setContinuousAlarm(value)),
                      // ),
                      // const SizedBox(height: 12),
                      if (widget.onOpenSettings case final onOpenSettings?) ...[
                        _CollarFunctionEntryCard(
                          key: const ValueKey('collar-function-settings-card'),
                          title: messages.settingsTitle,
                          detail: messages.deviceSettingsEntryDetail,
                          icon: LucideIcons.settings,
                          face: PetColors.iconFaceStone,
                          imageAsset: PetAssets.settingsGear,
                          semanticLabel: messages.deviceSettingsEntrySemantics(
                            widget.device?.name ?? '毛球项圈',
                          ),
                          onTap: onOpenSettings,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 快捷功能页的入口卡：左侧图标 + 标题 / 说明 + 右侧箭头，整卡可点。
///
/// 「宠物声音」「设备设置」两张卡共用这一份面片与排版，避免两套手写几何漂移。
class _CollarFunctionEntryCard extends StatelessWidget {
  const _CollarFunctionEntryCard({
    required this.title,
    required this.detail,
    required this.icon,
    required this.face,
    required this.semanticLabel,
    required this.onTap,
    this.imageAsset,
    super.key,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Color face;
  final String semanticLabel;
  final VoidCallback onTap;

  /// 成品贴纸（优先于 [icon] + 渐变底板）；为空时走原来的扁平字形。
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: _collarCardDecoration,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: semanticLabel,
        borderRadius: PetRadius.control,
        pressedColor: const Color(0xFFF2F8FF),
        child: ExcludeSemantics(
          child: Row(
            children: [
              _CollarFunctionIconTile(
                icon: icon,
                face: face,
                imageAsset: imageAsset,
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
              const ComicIcon(
                LucideIcons.chevronRight,
                size: 20,
                color: Color(0xFF6B7280),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _collarCardDecoration = BoxDecoration(
  color: const Color(0xFFFFFFFF),
  border: Border.all(color: const Color(0xFFE5E7EB)),
  borderRadius: BorderRadius.circular(18),
  boxShadow: const [
    BoxShadow(color: Color(0x0C0F172A), offset: Offset(0, 10), blurRadius: 24),
  ],
);

/// 声光报警操作卡：说明文案 + 一键播放按钮，点击即下发一次报警音。
class _CollarFunctionAlarmCard extends StatelessWidget {
  const _CollarFunctionAlarmCard({
    required this.pending,
    required this.onTap,
    required this.continuous,
    required this.continuousPending,
    required this.onContinuousChanged,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final bool pending;
  final VoidCallback onTap;

  /// 持续报警开关当前（服务端确认过的）目标状态。
  final bool continuous;
  final bool continuousPending;
  final ValueChanged<bool> onContinuousChanged;
  final DeviceMessageCatalog messages;

  static const _coral = Color(0xFF4397F7);

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('collar-function-alarm-card'),
      padding: const EdgeInsets.all(16),
      decoration: _collarCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CollarFunctionIconTile(icon: LucideIcons.bellRing),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.collarAlarmCardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      messages.collarAlarmCardDetail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: pending ? 0.55 : 1,
              child: DeviceTapTarget(
                key: const ValueKey('collar-function-alarm'),
                onTap: pending ? null : onTap,
                semanticLabel: messages.collarAlarmStartLabel,
                borderRadius: 18,
                color: _coral,
                pressedColor: const Color(0xFFDE5F45),
                boxShadow: PetShadows.action,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const ComicIcon(
                      LucideIcons.bellRing,
                      size: 20,
                      color: PetColors.onCoral,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      messages.collarAlarmStartLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // 报警开关：幂等状态设置（直接传目标状态），成功后按响应回显。
          DeviceSettingsToggleRow(
            key: const ValueKey('collar-function-continuous-alarm'),
            title: messages.collarContinuousAlarmTitle,
            detail: messages.collarContinuousAlarmDetail,
            value: continuous,
            onChanged: continuousPending ? (_) {} : onContinuousChanged,
            last: true,
          ),
        ],
      ),
    );
  }
}

/// 功能卡标题左侧的图标块：与一级底栏、「我的」页菜单同一套**实色渐变扁平 +
/// 单色负形图形**（`ComicIcon(..., plate: true)`）。
///
/// 2026-12 图标口径：原来那块 42dp 浅桃瓦片 + 细线字形（设备设置是自绘齿轮）下线，
/// 改成「底板本身就是原来那块底色」的扁平图标，不再方块套方块。42dp 版位、卡片
/// 标题 / 副标题与右侧 chevron 一行未动。
///
/// 2026-10-26 用户口径「快捷功能页里面的设备设置的图标也换为现在的设置图标」：
/// 「设备设置」那一格改走成品贴纸（[PetAssets.settingsGear]，与「我的」页 / 设备卡片
/// 右上角同一枚），版位仍 42dp、贴纸居中 36dp；其余功能卡（报警 / 语音对讲等）
/// 继续走渐变底板字形。
class _CollarFunctionIconTile extends StatelessWidget {
  const _CollarFunctionIconTile({
    required this.icon,
    this.face = PetColors.iconFaceCoral,
    this.imageAsset,
  });

  final IconData icon;

  /// 渐变底板基色（`PetColors.iconFace*` 那六支之一）。
  final Color face;

  /// 成品贴纸（优先于 [icon] + 渐变底板）；为空时走原来的扁平字形。
  final String? imageAsset;

  /// 版位边长（与卡片标题行同档，未动）。
  static const double _size = 42;

  /// 贴纸在版位里的可见边长（3x 屏 108px）。
  static const double _stickerSize = 36;

  @override
  Widget build(BuildContext context) {
    final asset = imageAsset;
    if (asset == null) {
      return ComicIcon(icon, size: _size, color: face, plate: true);
    }
    return SizedBox.square(
      dimension: _size,
      child: Center(
        child: Image.asset(
          asset,
          width: _stickerSize,
          height: _stickerSize,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
