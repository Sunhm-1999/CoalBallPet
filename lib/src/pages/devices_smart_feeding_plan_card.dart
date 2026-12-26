// 喂食计划页顶部的「智能喂食」入口 / 状态卡。
//
// 2026-11-16 用户口径：智能喂食只作用于**计划喂食**，主入口从详情页大卡移到
// 「喂食计划」链路——
//   * 未开通：这里是一张讲价值的入口卡，点进服务介绍页（营销页）；
//   * 已开通：这里是状态卡（有效期 / 开关 / 最近一次执行），开关直接生效；
//   * 分享成员：可以查看状态，但不能购买、不能改开关。
//
// 详情页不再挂智能喂食卡（开启 / 关闭都下线），本页是唯一的智能喂食入口与
// 状态展示位（2026-11-16 用户口径）。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/smart_feeding_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/pet_switch.dart';
import 'devices_common.dart';
import 'devices_smart_feeding_controller_notifier.dart';
import 'devices_smart_feeding_prompt.dart';

import '../theme/pet_typography.dart';

class SmartFeedingPlanCard extends ConsumerStatefulWidget {
  const SmartFeedingPlanCard({
    super.key,
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.canPurchase,
  });

  /// 设备物理标识（不是 deviceId）；为空时整卡不渲染（由调用方拦）。
  final String license;

  /// 设备业务 ID（服务介绍页按它取套餐目录 / 下单）。
  final String deviceId;

  /// 展示用的设备名（服务介绍页「为「XX」开通」）。
  final String deviceName;

  /// 是否设备主人：分享成员只能查看，不能购买、不能改开关。
  final bool canPurchase;

  @override
  ConsumerState<SmartFeedingPlanCard> createState() =>
      _SmartFeedingPlanCardState();
}

class _SmartFeedingPlanCardState extends ConsumerState<SmartFeedingPlanCard> {
  /// 购买确认弹窗是否已经打开：整卡与开关各有一层点击手势，挡住重复弹窗。
  bool _purchasePromptOpen = false;

  @override
  void initState() {
    super.initState();
    // 与详情卡共用 `smartFeedingStateProvider(license)`：任何一处刷新，两边同步。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(smartFeedingStateProvider(widget.license).notifier).load(),
      );
    });
  }

  void _toast(String message, {bool isError = false}) {
    if (message.isEmpty) return;
    showFurballToast(
      context,
      message: message,
      variant: isError ? FurballToastVariant.error : FurballToastVariant.normal,
    );
  }

  Future<void> _toggle(bool next) async {
    final messages = ref.read(deviceMessagesProvider);
    if (!widget.canPurchase) {
      _toast(messages.smartFeedingOwnerOnlyControl);
      return;
    }
    final outcome = await ref
        .read(smartFeedingStateProvider(widget.license).notifier)
        .setEnabled(next);
    if (!mounted) return;
    switch (outcome) {
      case SmartFeedingToggleSucceeded(:final enabled, :final configSynced):
        _toast(
          !enabled
              ? messages.smartFeedingDisabledToast
              : configSynced
              ? messages.smartFeedingEnabledSyncedToast
              : messages.smartFeedingEnabledToast,
        );
      case SmartFeedingToggleNotEntitled():
        _toast(messages.smartFeedingNotEntitledToast);
      case SmartFeedingToggleUnsupported():
        _toast(messages.smartFeedingUnsupportedToast);
      case SmartFeedingToggleFailed(:final message):
        _toast(
          message.isEmpty ? messages.smartFeedingToggleFailed : message,
          isError: true,
        );
    }
  }

  /// 未开通：大开关 / 整卡点击都先弹「是否购买」，确认后才进服务落地页。
  ///
  /// 2026-11-17 用户口径（逐字）：「需要有一个大的开关，在外面，默认不打开，用户点击后
  /// 提示是否想购买喂食计划，然后点击确认后进入落地页」——不再像改造前那样一点整卡就
  /// 直接进落地页。
  Future<void> _requestPurchase() async {
    if (_purchasePromptOpen) return;
    final messages = ref.read(deviceMessagesProvider);
    if (!widget.canPurchase) {
      _toast(messages.smartFeedingOwnerOnlyPurchase);
      return;
    }
    _purchasePromptOpen = true;
    try {
      await promptSmartFeedingPurchase(
        context,
        messages: messages,
        license: widget.license,
        deviceId: widget.deviceId,
        deviceName: widget.deviceName,
        canPurchase: widget.canPurchase,
        afterNewPlan: false,
      );
    } finally {
      _purchasePromptOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(smartFeedingStateProvider(widget.license));
    final messages = ref.watch(deviceMessagesProvider);
    final status = state.status;
    // 设备不支持（不是带摄像头的喂食器）：整卡不渲染。
    if (status != null && !status.deviceSupported) {
      return const SizedBox.shrink();
    }
    if (status == null) {
      // 2026-11-25 用户口径（逐字）：「喂食计划页为啥会有智能喂食状态加载失败的
      // 提示，去掉」——状态拉取失败时不再渲染红色「智能喂食状态加载失败 · 点击
      // 重试」占位卡，整块静默不占位（加载中仍有「正在同步…」占位；下次进页或
      // 开关重试成功后再正常出卡）。
      if (state.failure != null) return const SizedBox.shrink();
      if (state.loading) return _buildLoading(messages);
      return const SizedBox.shrink();
    }
    return status.entitled
        ? _buildStatus(status, state, messages)
        : _buildUpsell(status, messages);
  }

  /// 未开通：价值入口卡 + 页面级大开关（默认关；点击先确认购买）。
  Widget _buildUpsell(
    SmartFeedingStatus status,
    DeviceMessageCatalog messages,
  ) {
    final expired = status.expiredAt(DateTime.now());
    return Container(
      key: const ValueKey('smart-feeding-plan-entry'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[PetColors.peach, PetColors.surface],
        ),
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: PetShadows.deviceCardShell,
      ),
      child: DeviceTapTarget(
        onTap: () => unawaited(_requestPurchase()),
        semanticLabel:
            '${messages.smartFeedingTitle} ${messages.smartFeedingPurchaseAction}',
        pressedColor: PetColors.peach,
        borderRadius: PetRadius.card,
        child: Padding(
          padding: const EdgeInsets.all(PetSpacing.s4),
          child: Row(
            children: [
              const PetStickerIcon(PetAssets.deviceFeedBowlIcon, size: 42),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            messages.smartFeedingTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.bodyLarge,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: PetSpacing.s2),
                        _StatusPill(
                          label: expired
                              ? messages.smartFeedingStatusExpired
                              : messages.smartFeedingStatusInactive,
                          foreground: expired
                              ? PetColors.warning
                              : PetColors.textSecondary,
                          background: PetColors.surface,
                        ),
                      ],
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      widget.canPurchase
                          ? messages.smartFeedingPlanEntryHint
                          : messages.smartFeedingOwnerOnlyPurchase,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              // 默认不打开：未开通时开关恒为关；点击不直接改值，先弹购买确认，
              // 确认后才进服务落地页。
              PetSwitch(
                value: false,
                large: true,
                enabled: widget.canPurchase,
                onChanged: widget.canPurchase
                    ? (_) => unawaited(_requestPurchase())
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 已开通：状态 + 有效期 + 开关 + 最近一次执行。
  Widget _buildStatus(
    SmartFeedingStatus status,
    SmartFeedingState state,
    DeviceMessageCatalog messages,
  ) {
    final on = state.displayUserEnabled;
    final canToggle = widget.canPurchase && status.canToggle && !state.toggling;
    final expiresAt = status.expiresAt;
    final execution = status.lastExecution;
    final executionLine = execution == null
        ? null
        : '${messages.smartFeedingPlanLastRunLabel} · '
              '${messages.smartFeedingExecutionSummary(execution.status, execution.portion)}'
              '${messages.smartFeedingExecutionReason(execution.reason).isEmpty ? '' : ' · ${messages.smartFeedingExecutionReason(execution.reason)}'}';
    return Container(
      key: const ValueKey('smart-feeding-plan-status'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: PetShadows.deviceCardShell,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PetStickerIcon(PetAssets.deviceFeedBowlIcon, size: 38),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        messages.smartFeedingTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.bodyLarge,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    _StatusPill(
                      label: on
                          ? messages.smartFeedingPlanStatusOn
                          : messages.smartFeedingPlanStatusOff,
                      foreground: on
                          ? PetColors.success
                          : PetColors.textSecondary,
                      background: on
                          ? PetColors.successSoft
                          : PetColors.surfaceMuted,
                    ),
                  ],
                ),
                if (expiresAt != null) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    messages.smartFeedingValidUntil(expiresAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                    ),
                  ),
                ],
                const SizedBox(height: PetSpacing.s1),
                Text(
                  executionLine ?? messages.smartFeedingPlanWaitingHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: TextStyle(
                    color: executionLine == null
                        ? PetColors.textTertiary
                        : PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                  ),
                ),
                if (!status.configSynced) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    '${messages.smartFeedingNotSynced} · '
                    '${messages.smartFeedingSyncPendingHint}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                    ),
                  ),
                ],
                if (!widget.canPurchase) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    messages.smartFeedingOwnerOnlyControl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Semantics(
            label: messages.smartFeedingSwitchSemantics,
            child: PetSwitch(
              value: on,
              large: true,
              enabled: canToggle,
              onChanged: canToggle ? (next) => unawaited(_toggle(next)) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading(DeviceMessageCatalog messages) {
    return _pendingShell(
      key: const ValueKey('smart-feeding-plan-loading'),
      child: Text(
        '${messages.smartFeedingTitle} · ${messages.smartFeedingLoading}',
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.textSecondary,
          fontSize: PetTextSize.caption,
          height: PetTextHeight.title,
        ),
      ),
    );
  }

  Widget _pendingShell({required Key key, required Widget child}) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.card),
      ),
      child: Center(child: child),
    );
  }
}

/// 状态小胶囊：已开启 / 已关闭 / 未开通。
class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        label,
        textScaler: deviceTextScaler,
        style: TextStyle(
          color: foreground,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}
