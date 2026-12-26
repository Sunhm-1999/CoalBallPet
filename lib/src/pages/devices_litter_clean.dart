// 猫砂盆立即清理、详情摘要与卡片组件。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../device/device_control_repository.dart';
import '../device/device_idempotency_key_pool.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_litter_painters.dart';

import '../theme/pet_typography.dart';

class _LitterImmediateCleanModal extends StatelessWidget {
  const _LitterImmediateCleanModal({
    required this.safeBottom,
    required this.onClose,
    required this.stage,
    required this.progress,
    required this.onStart,
    required this.commandMode,
    required this.messages,
  });

  final double safeBottom;
  final VoidCallback onClose;
  final DeviceFeatureProgressStage stage;
  final int progress;
  final VoidCallback onStart;

  /// true 表示走真实接口下发：文案只表达「已下发」，进度条不假装设备进度。
  final bool commandMode;

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('litter-immediate-clean-modal'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: const ColoredBox(color: Color(0x61111827)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: PetBottomSheetSurface(
            key: const ValueKey('litter-immediate-clean-sheet'),
            constraints: BoxConstraints(
              minHeight:
                  (stage == DeviceFeatureProgressStage.idle ? 378 : 327) +
                  safeBottom,
            ),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + safeBottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const SizedBox.square(dimension: 40),
                      Expanded(
                        child: Text(
                          messages.cleanNowTitle,
                          textAlign: TextAlign.center,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      PrototypeDialogCloseButton(
                        semanticLabel: messages.closeCleanNowSemantics,
                        onPressed: onClose,
                      ),
                    ],
                  ),
                ),
                if (stage == DeviceFeatureProgressStage.success)
                  _buildSuccess()
                else
                  _buildCleanState(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCleanState() {
    final working = stage == DeviceFeatureProgressStage.working;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 0),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFF5EEE9)],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFF4EE), width: 8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x17684535),
                  offset: Offset(0, 10),
                  blurRadius: 20,
                ),
              ],
            ),
            child: const SizedBox.square(
              dimension: 44,
              child: CustomPaint(painter: LitterCleanBasketPainter()),
            ),
          ),
          const SizedBox(height: 13),
          Text(
            messages.litterCleanStatusTitle(
              working: working,
              commandMode: commandMode,
            ),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 27),
          Text(
            messages.litterCleanStatusDetail(
              working: working,
              commandMode: commandMode,
            ),
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          if (working) ...[
            const SizedBox(height: 31),
            Row(
              children: [
                Expanded(
                  child: Text(
                    messages.litterCleanShortStatus(commandMode: commandMode),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF7C6A61),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
                // 命令只入队，没有可展示的设备进度，因此不显示百分比。
                if (!commandMode)
                  Text(
                    '$progress%',
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF7C6A61),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: commandMode ? null : progress / 100,
                minHeight: 8,
                color: const Color(0xFF4397F7),
                backgroundColor: const Color(0xFFEFE5DF),
              ),
            ),
          ] else ...[
            const SizedBox(height: 25),
            Text(
              messages.litterLastCleanLabel,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF9B887E),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
            const SizedBox(height: 27),
            _LitterCleanButton(label: messages.startCleanLabel, onTap: onStart),
          ],
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 0),
      child: Column(
        children: [
          const DeviceCareSuccessMark(),
          const SizedBox(height: 13),
          Text(
            commandMode
                ? messages.litterCleanDispatchedLabel
                : messages.litterCleanDoneLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 25),
          Text(
            messages.litterCleanDoneCopy(commandMode: commandMode),
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 31),
          _LitterCleanButton(label: messages.doneLabel, onTap: onClose),
        ],
      ),
    );
  }
}

class _LitterCleanButton extends StatelessWidget {
  const _LitterCleanButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        // 主行动档（扁平口径）：一条品牌珊瑚渐变 + 那一层柔影，按压整片换按压色。
        // 48 高、15 圆角、14 号 w800 白字与回调未动。
        gradient: PetFlatButtons.primaryFace,
        pressedColor: PetFlatButtons.pressedFace,
        boxShadow: PetFlatButtons.primaryShadow,
        borderRadius: 15,
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.primaryInk,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

/// ---- 猫砂盆详情页组件（从共享层拆出） ----
class LitterDetailSummary extends ConsumerWidget {
  const LitterDetailSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return SizedBox(
      key: const ValueKey('devices-detail-summary-litter'),
      height: 118,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: _LitterDetailGaugeMetric(
                progress: 0.34,
                value: '34%',
                label: messages.litterWasteLabel,
                progressColor: const Color(0xFFE88B54),
                trackColor: const Color(0xFFEEE3DB),
                valueColor: const Color(0xFF8F5C49),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _LitterDetailGaugeMetric(
                progress: 0.76,
                value: '76%',
                label: messages.litterSandLabel,
                progressColor: const Color(0xFF78A67D),
                trackColor: const Color(0xFFE1EBE0),
                valueColor: const Color(0xFF557B5B),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _LitterDetailCount(messages: messages)),
          ],
        ),
      ),
    );
  }
}

/// 立即清理二级页（猫砂盆）。
class LitterImmediateCleanPage extends ConsumerStatefulWidget {
  const LitterImmediateCleanPage({
    super.key,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
    this.device,
  });

  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;

  /// 当前猫砂盆设备；原型/预览模式可能为空。
  final DeviceSummary? device;

  @override
  ConsumerState<LitterImmediateCleanPage> createState() =>
      LitterImmediateCleanPageState();
}

class LitterImmediateCleanPageState
    extends ConsumerState<LitterImmediateCleanPage> {
  Timer? _timer;
  DeviceFeatureProgressStage _cleanStage = DeviceFeatureProgressStage.idle;
  int _cleanProgress = 8;

  /// 本次清理是否走真实接口下发（决定文案与是否展示设备进度）。
  bool _commandMode = false;
  final DeviceIdempotencyKeyPool _commandKeys = DeviceIdempotencyKeyPool();

  String get _deviceId => widget.device?.deviceId.trim() ?? '';

  bool get _canControlDevice => widget.device?.isOwner ?? true;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startClean() {
    // 控制按钮点击（04-A §16 `action_click`）：无权限拦截也算一次点击。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.actionClick,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.deviceDetail,
          flowId: AnalyticsFlowId.deviceControl,
          params: const <String, Object?>{
            'deviceType': 'litter',
            'action': 'clean',
          },
        );
    final repository = ref.read(deviceControlRepositoryProvider);
    final deviceId = _deviceId;
    if (repository == null || deviceId.isEmpty) {
      _startLocalClean();
      return;
    }
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    unawaited(_dispatchClean(repository, deviceId));
  }

  /// 立即清理：只向服务端下发一次命令，成功后不提示设备已清理完成。
  Future<void> _dispatchClean(
    DeviceControlRepository repository,
    String deviceId,
  ) async {
    setState(() {
      _commandMode = true;
      _cleanStage = DeviceFeatureProgressStage.working;
    });
    final signature = 'clean|$deviceId';
    final AnalyticsOperation op = ref
        .read(analyticsClientProvider)
        .begin(
          AnalyticsEventKey.submit2,
          pageId: AnalyticsPageId.deviceDetail,
          flowId: AnalyticsFlowId.deviceControl,
          params: const <String, Object?>{'action': 'clean'},
        );
    final result = await repository.sendCommand(
      deviceId: deviceId,
      commandType: DeviceCommandType.cleanLitter,
      idempotencyKey: _commandKeys.keyFor(signature),
    );
    if (!mounted) {
      op.cancel();
      return;
    }
    final messages = ref.read(deviceMessagesProvider);
    switch (result) {
      case DeviceSucceeded<DeviceCommandReceipt>():
        op.ok();
        // 成功后释放幂等键：用户再次点击清理视为新操作。
        _commandKeys.release(signature);
        setState(() => _cleanStage = DeviceFeatureProgressStage.success);
        widget.onNotice(
          messages.deviceCommandQueuedMessage(messages.litterCleanCommandLabel),
        );
      case DeviceFailed<DeviceCommandReceipt>(:final failure):
        op.fail(code: failure.serverCode ?? failure.kind.name);
        setState(() => _cleanStage = DeviceFeatureProgressStage.idle);
        final message = messages.deviceCommandFailureMessage(failure);
        if (message.isNotEmpty) widget.onNotice(message);
    }
  }

  /// 原型/预览路径：没有真实设备与数据源时保持原有本地演示行为。
  void _startLocalClean() {
    _timer?.cancel();
    setState(() {
      _commandMode = false;
      _cleanStage = DeviceFeatureProgressStage.working;
      _cleanProgress = 8;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 220), (timer) {
      if (!mounted) return;
      final next = math.min(100, _cleanProgress + 12);
      setState(() => _cleanProgress = next);
      if (next < 100) return;
      timer.cancel();
      _timer = Timer(const Duration(milliseconds: 260), () {
        if (mounted) {
          setState(() => _cleanStage = DeviceFeatureProgressStage.success);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return _LitterImmediateCleanModal(
      safeBottom: widget.safeBottom,
      onClose: widget.onClose,
      stage: _cleanStage,
      progress: _cleanProgress,
      onStart: _startClean,
      commandMode: _commandMode,
      messages: ref.watch(deviceMessagesProvider),
    );
  }
}

class _LitterDetailGaugeMetric extends StatelessWidget {
  const _LitterDetailGaugeMetric({
    required this.progress,
    required this.value,
    required this.label,
    required this.progressColor,
    required this.trackColor,
    required this.valueColor,
  });

  final double progress;
  final String value;
  final String label;
  final Color progressColor;
  final Color trackColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircularDeviceGauge(
          size: 64,
          inset: 7,
          progress: progress,
          progressColor: progressColor,
          trackColor: trackColor,
          value: value,
          valueColor: valueColor,
          valueSize: 17,
        ),
        const SizedBox(height: 7),
        Text(
          label,
          maxLines: 1,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: Color(0xFF4B5563),
            fontSize: PetTextSize.micro,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _LitterDetailCount extends StatelessWidget {
  const _LitterDetailCount({required this.messages});

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xB8DDCDC3))),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            messages.litterVisitCountLabel(2),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontSize: PetTextSize.section,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            messages.litterTodayVisitsLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// ---- 猫砂盆卡片组件（从设备列表页拆出） ----
///
/// 版式：背景照片里猫砂盆与猫在左侧约 1/3 处，其余是空白墙面，
/// 因此两项指标（排泄物存储量 / 猫砂余量）上下并排整体靠右，
/// 不压住画面主体；背景照片不再叠奶油色蒙版（`veil: 0`），原始照片直接展示。
class LitterDeviceOverview extends ConsumerWidget {
  const LitterDeviceOverview({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Semantics(
      button: true,
      label: messages.litterStatusSemantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          key: const ValueKey('devices-litter-overview'),
          height: 154,
          clipBehavior: Clip.hardEdge,
          decoration: const BoxDecoration(color: Color(0xFFFFFFFF)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 暖色居家场景背景（与摄像头卡片同一视觉语言）；
              // 数据整体落在照片右侧空白墙面上，原始照片直接展示。
              const DeviceOverviewBackdrop(
                asset: deviceLitterCardBackdrop,
                tintColors: [
                  Color(0xFFF3F4F6),
                  Color(0xFFFFFFFF),
                  Color(0xFFEDF4EC),
                ],
                tintStops: [0, 0.52, 1],
                veil: 0,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: DeviceOverviewRightPanel(
                  builder: (_) => Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _LitterMetric(
                        ringSize: deviceLitterOverviewRingSize,
                        progress: 0.34,
                        value: '34%',
                        label: messages.litterWasteLabel,
                        detail: messages.litterWasteNormalDetail,
                        progressColor: const Color(0xFFE88B54),
                        trackColor: const Color(0xFFEEE3DB),
                        valueColor: const Color(0xFF8F5C49),
                      ),
                      _LitterMetric(
                        ringSize: deviceLitterOverviewRingSize,
                        progress: 0.76,
                        value: '76%',
                        label: messages.litterSandLabel,
                        detail: messages.litterSandEnoughDetail,
                        progressColor: const Color(0xFF78A67D),
                        trackColor: const Color(0xFFE1EBE0),
                        valueColor: const Color(0xFF557B5B),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 右侧数据区的一项指标：仪表环（含百分比）+ 环右侧的指标名与状态文案。
///
/// 两项指标上下并排，靠行间距区分、不画分隔线。
class _LitterMetric extends StatelessWidget {
  const _LitterMetric({
    required this.ringSize,
    required this.progress,
    required this.value,
    required this.label,
    required this.detail,
    required this.progressColor,
    required this.trackColor,
    required this.valueColor,
  });

  final double ringSize;
  final double progress;
  final String value;
  final String label;
  final String detail;
  final Color progressColor;
  final Color trackColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircularDeviceGauge(
          size: ringSize,
          inset: 6,
          progress: progress,
          progressColor: progressColor,
          trackColor: trackColor,
          value: value,
          valueColor: valueColor,
          valueSize: 15,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF6F5B51),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  detail,
                  maxLines: 1,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF9B887D),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
