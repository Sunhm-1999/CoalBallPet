import '../theme/pet_tokens.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../widgets/maoqiu_butler_orb.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddConnectionPanel extends StatelessWidget {
  const DeviceAddConnectionPanel({
    required this.progress,
    required this.messages,
    this.failed = false,
    this.failureHint,
    super.key,
  });

  /// 真实配网进度（0~1）：由设备侧里程碑驱动，DeviceLogin 成功时才到 1。
  final double progress;

  /// 当前语言的文案目录（标题与失败态文案都从这里取）。
  final DeviceMessageCatalog messages;

  /// 连接失败态（手机扫码配网等服务端确认超时）：标题换成失败提示、下方补一行
  /// 说明，进度条停在 99%；重试按钮由页面底部提供（用户口径 2026-10-10）。
  final bool failed;

  /// 失败态说明行；为空时用手机扫码配网口径的 [DeviceMessageCatalog.addFlowConnectionFailedHint]。
  /// 扫机身二维码链路等的是**设备自己联网**，所以由页面传入设备侧文案（用户口径 2026-10-12）。
  final String? failureHint;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('device-add-connection-panel'),
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 78,
          height: 210,
          child: Center(child: DeviceAddConnectionMascotVisual()),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 296,
          child: Text(
            // 文案走目录；字号/字重/行高与改造前逐像素一致，只有失败态换文案（2026-11-19 起标题不再变红）。
            failed
                ? messages.addFlowConnectionFailedTitle
                : messages.addFlowConnectingTitle,
            key: const ValueKey('device-add-connection-title'),
            textAlign: TextAlign.center,
            textScaler: deviceAddTextScaler,
            style: TextStyle(
              color: failed ? PetColors.text : const Color(0xFF111827),
              fontSize: PetTextSize.display,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        if (failed)
          Positioned(
            left: 0,
            right: 0,
            top: 505,
            child: Text(
              failureHint ?? messages.addFlowConnectionFailedHint,
              key: const ValueKey('device-add-connection-failure-hint'),
              textAlign: TextAlign.center,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        // 进度条全程显示：补满 100% 之后到跳命名页之间仍留满格
        // （用户口径 2026-10-12：「连接设备页面没有进度条了」——收尾补满 100% 的那一刻
        // 不能把进度条整条藏掉）；失败态停留在 99%（用户口径 2026-10-10）。
        Positioned(
          left: 26,
          right: 26,
          top: 428,
          child: DeviceAddDeviceConnectionProgress(progress: progress),
        ),
      ],
    );
  }
}

class DeviceAddConnectionMascotVisual extends StatefulWidget {
  const DeviceAddConnectionMascotVisual({super.key});

  @override
  State<DeviceAddConnectionMascotVisual> createState() =>
      _DeviceAddConnectionMascotVisualState();
}

class _DeviceAddConnectionMascotVisualState
    extends State<DeviceAddConnectionMascotVisual>
    with TickerProviderStateMixin {
  late final AnimationController _primaryPulse;
  late final AnimationController _secondaryPulse;
  Timer? _secondaryDelay;
  bool _secondaryPulseActive = false;
  bool? _animationsDisabled;

  @override
  void initState() {
    super.initState();
    _primaryPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _secondaryPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (_animationsDisabled == disabled) return;
    _animationsDisabled = disabled;
    _secondaryDelay?.cancel();
    if (disabled) {
      _primaryPulse
        ..stop()
        ..value = 0;
      _secondaryPulse
        ..stop()
        ..value = 0;
      _secondaryPulseActive = false;
      return;
    }
    unawaited(_primaryPulse.repeat());
    _secondaryPulse
      ..stop()
      ..value = 0;
    _secondaryPulseActive = false;
    _secondaryDelay = Timer(const Duration(milliseconds: 700), () {
      if (!mounted || (_animationsDisabled ?? false)) return;
      setState(() => _secondaryPulseActive = true);
      unawaited(_secondaryPulse.repeat());
    });
  }

  @override
  void dispose() {
    _secondaryDelay?.cancel();
    _primaryPulse.dispose();
    _secondaryPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _animationsDisabled ?? false;
    return SizedBox(
      width: 210,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([_primaryPulse, _secondaryPulse]),
              builder: (context, child) => CustomPaint(
                key: const ValueKey('device-add-connection-rings'),
                painter: DeviceAddConnectionPulsePainter(
                  primaryProgress: _primaryPulse.value,
                  secondaryProgress: _secondaryPulseActive
                      ? _secondaryPulse.value
                      : null,
                  reducedMotion: disabled,
                ),
              ),
            ),
          ),
          const MaoqiuButlerOrb(size: 112),
        ],
      ),
    );
  }
}

class DeviceAddDeviceConnectionProgress extends StatelessWidget {
  const DeviceAddDeviceConnectionProgress({required this.progress, super.key});

  /// 真实进度（0~1）。
  final double progress;

  static int _percentFor(double value) =>
      (value * 100).round().clamp(0, 100).toInt();

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final percent = _percentFor(progress);
    return Semantics(
      label: '设备连接进度',
      value: '$percent%',
      child: SizedBox(
        key: const ValueKey('device-add-connection-progress'),
        height: 69,
        child: Column(
          children: [
            SizedBox(
              height: 24,
              child: Row(
                children: [
                  const Text(
                    '连接进度',
                    textScaler: deviceAddTextScaler,
                    style: TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$percent%',
                    key: const ValueKey('device-add-connection-percent'),
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              key: const ValueKey('device-add-connection-track'),
              width: double.infinity,
              height: 10,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0xFFEEF0F4)),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: reduceMotion ? percent / 100 : 0,
                        end: percent / 100,
                      ),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: const Cubic(0.22, 0.8, 0.22, 1),
                      builder: (context, visualProgress, child) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            key: const ValueKey('device-add-connection-fill'),
                            widthFactor: visualProgress,
                            heightFactor: 1,
                            child: child,
                          ),
                        );
                      },
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(99)),
                          gradient: LinearGradient(
                            colors: [Color(0xFF4397F7), Color(0xFFF6B36E)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
