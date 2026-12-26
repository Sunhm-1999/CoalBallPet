import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../data/content_safety.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_models.dart';
import '../device/camera_ptz_repository.dart';
import '../device/device_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_app_background.dart';
import '../webrtc/webrtc_live_models.dart';
import '../webrtc/webrtc_live_view.dart';
import '../widgets/back_arrow.dart';
import 'devices_common.dart';
import 'devices_firmware_page.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

/// 摄像机设备专属页面组件：实时画面播放器、横屏控制、清晰度菜单、对讲状态。
/// 摄像机相关的 UI 统一放在本文件，避免与其它设备类型混在一个文件里。

class CameraLivePlayerVideo extends ConsumerWidget {
  const CameraLivePlayerVideo({
    super.key,
    required this.playerIdFuture,
    required this.state,
    required this.error,
    required this.soundEnabled,
    required this.talkActive,
    required this.controlsVisible,
    required this.cameraQuality,
    required this.cameraClarityMenuVisible,
    required this.onToggleSound,
    required this.onToggleControls,
    required this.onCameraClarityToggle,
    required this.onCameraQualitySelected,
    required this.onCameraLandscape,
    required this.onRetry,
    this.height = 224,
    this.showLandscapeControl = true,
  });

  final Future<int> playerIdFuture;
  final WebRtcPlayerState state;
  final String? error;
  final bool soundEnabled;
  final bool talkActive;
  final bool controlsVisible;
  final CameraQuality cameraQuality;
  final bool cameraClarityMenuVisible;
  final VoidCallback onToggleSound;
  final VoidCallback onToggleControls;
  final VoidCallback onCameraClarityToggle;
  final ValueChanged<CameraQuality> onCameraQualitySelected;
  final VoidCallback onCameraLandscape;
  final VoidCallback onRetry;

  /// 视频区高度（dp）。小屋内的嵌入式播放器按卡片宽度等比收窄；摄像头详情
  /// 保持 224dp，带摄像头喂食器详情（播放器 + 立即喂食同卡）传 190dp。
  final double height;

  /// 是否展示「横屏」控制。小屋内的浮层播放器没有独立横屏页，
  /// 传 `false` 收起这枚按钮，避免出现点了没反应的控件。
  final bool showLandscapeControl;

  /// 底部三枚控制（清晰度 / 声音 / 横屏）的行高：与 [DeviceVideoControl]
  /// 固定 44dp 同源，失败态据此给控制行让位。
  static const double _liveControlsRowHeight = 44;

  /// 控制行距视频底缘的距离（控制收起时改贴到 6）。
  static const double _liveControlsBottomInset = 12;

  /// 失败态内容与控制行之间的最小空隙。
  static const double _liveFailureControlsGap = 6;

  /// 失败态毛小球直径：比加载态的 94 小一档，给文案 + 重连让位。
  static const double _liveFailureMascotSize = 52;

  bool get _connecting =>
      state == WebRtcPlayerState.idle ||
      state == WebRtcPlayerState.creatingSession ||
      state == WebRtcPlayerState.connectingMqtt ||
      state == WebRtcPlayerState.joining ||
      state == WebRtcPlayerState.waitingPeer ||
      state == WebRtcPlayerState.creatingOffer ||
      state == WebRtcPlayerState.connectingWebRtc ||
      state == WebRtcPlayerState.reconnecting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final failed = state == WebRtcPlayerState.failed;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggleControls,
      child: SizedBox(
        key: const ValueKey('camera-live-player-video'),
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 用播放器 future 作为 Key：每次起流/恢复都会重建全新平台视图，
            // 避免 Flutter 复用旧 AndroidView 导致新播放器容器未绑定而黑屏。
            WebRtcLiveView(
              key: ValueKey(playerIdFuture),
              playerIdFuture: playerIdFuture,
              // 平台视图创建完成前的灰色骨架屏，避免黑屏闪烁。
              placeholder: const ColoredBox(
                color: Color(0xFF111827),
                child: Center(
                  child: ComicIcon(
                    LucideIcons.video,
                    size: 30,
                    color: Color(0x66827A73),
                  ),
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x120F172A),
                    Color(0x00291F1B),
                    Color(0x440F172A),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
            if (_connecting)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MaoqiuButlerOrb(
                      key: ValueKey('camera-live-loader-mascot'),
                      size: 94,
                      animationKeyPrefix: 'camera-live-loader-mascot',
                    ),
                    const SizedBox(height: 10),
                    Text(
                      messages.livePlayerLoadingLabel,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            if (failed)
              // 2026-11-17 用户反馈（附截图）：「播放器的重连按钮和声音按钮重合了」。
              // 失败态原来整块居中，喂食器详情 190dp 的播放区里「重连」胶囊正好压
              // 在底部控制行的「声音」上。现在按控制行实际占高让出底部，再用
              // `FittedBox(scaleDown)` 兜住「两行文案 / 更大字号 / 更矮的小屋播放器」，
              // 任何尺寸下都只等比缩小、不再叠到控制行上。
              //
              // 2026-11-25 用户口径（逐字）：「点一下视频区域，弹出的清晰度、声音和
              // 横屏那一排不应该把视频中间的提示模块挤上去」——底部让位从「控制行
              // 可见时才让」改成**恒定让位**：提示模块在控制行显隐之间不再上下跳，
              // 同时仍压不到控制行（让位高度与控制行同源，天然对齐）。
              LayoutBuilder(
                builder: (context, constraints) {
                  const reservedBottom =
                      _liveControlsRowHeight +
                      _liveControlsBottomInset +
                      _liveFailureControlsGap;
                  // 左右各留 16dp；宽度钉住后 `maxLines: 2` 才会真的换行，
                  // 而不是按无界宽度铺成一行再整体缩小。
                  final contentWidth = math.max(0.0, constraints.maxWidth - 32);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      reservedBottom,
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: contentWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const MaoqiuButlerOrb(
                                key: ValueKey('camera-live-error-mascot'),
                                size: _liveFailureMascotSize,
                                animationKeyPrefix: 'camera-live-error-mascot',
                              ),
                              const SizedBox(height: 6),
                              Text(
                                error ?? messages.liveConnectFailedLabel,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: PetColors.onCoral,
                                  fontSize: PetTextSize.micro,
                                  height: PetTextHeight.title,
                                  letterSpacing: 0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _LivePlayerControlButton(
                                key: const ValueKey('camera-live-retry'),
                                icon: LucideIcons.refreshCw,
                                label: messages.liveReconnectLabel,
                                onTap: onRetry,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (controlsVisible && cameraClarityMenuVisible)
              Positioned(
                key: const ValueKey('camera-live-clarity-menu'),
                left: 18,
                bottom: 68,
                child: CameraQualityMenu(
                  quality: cameraQuality,
                  onSelected: onCameraQualitySelected,
                ),
              ),
            Positioned(
              left: 18,
              right: 18,
              bottom: controlsVisible ? _liveControlsBottomInset : 6,
              child: IgnorePointer(
                ignoring: !controlsVisible,
                child: AnimatedOpacity(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  opacity: controlsVisible ? 1 : 0,
                  child: Row(
                    children: [
                      Expanded(
                        child: DeviceVideoControl(
                          key: const ValueKey('camera-live-control-quality'),
                          index: 0,
                          label: messages.clarityControlLabel,
                          onTap: onCameraClarityToggle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DeviceVideoControl(
                          key: const ValueKey('camera-live-control-sound'),
                          index: 1,
                          label: messages.soundControlLabel,
                          active: soundEnabled,
                          activeColor: Colors.white,
                          soundEnabled: soundEnabled,
                          onTap: onToggleSound,
                        ),
                      ),
                      if (showLandscapeControl) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: DeviceVideoControl(
                            key: const ValueKey(
                              'camera-live-control-landscape',
                            ),
                            index: 2,
                            label: messages.landscapeControlLabel,
                            onTap: onCameraLandscape,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LivePlayerControlButton extends StatelessWidget {
  const _LivePlayerControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: const Color(0x59291912),
        borderRadius: BorderRadius.circular(PetRadius.round),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PetRadius.round),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PetRadius.round),
              border: Border.all(color: const Color(0x59FFFFFF)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ComicIcon(icon, size: 17, color: PetColors.onCoral),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CameraQualityMenu extends ConsumerWidget {
  const CameraQualityMenu({
    super.key,
    required this.quality,
    required this.onSelected,
  });

  final CameraQuality quality;
  final ValueChanged<CameraQuality> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(cameraMessagesProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: 210,
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xE02C2724),
            border: Border.all(color: const Color(0xB8FFFFFF)),
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Color(0x401A1513),
                offset: Offset(0, 12),
                blurRadius: 28,
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final optionWidth = constraints.maxWidth / 3;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    curve: const Cubic(0.22, 0.8, 0.22, 1),
                    top: 0,
                    bottom: 0,
                    left: quality.index * optionWidth,
                    width: optionWidth,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: PetColors.surface,
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x2E000000),
                            offset: Offset(0, 4),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final option in CameraQuality.values)
                        Expanded(
                          child: KeyedSubtree(
                            key: ValueKey('camera-quality-${option.name}'),
                            child: DeviceTapTarget(
                              onTap: () => onSelected(option),
                              semanticLabel: messages.switchQualitySemantic(
                                option.displayLabel(messages.language),
                              ),
                              borderRadius: 9,
                              child: Center(
                                child: Text(
                                  option.displayLabel(messages.language),
                                  textScaler: deviceTextScaler,
                                  style: TextStyle(
                                    color: option == quality
                                        ? const Color(0xFF5F5049)
                                        : const Color(0xC7FFFFFF),
                                    fontSize: PetTextSize.caption,
                                    height: PetTextHeight.body,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class CameraLandscapeView extends ConsumerWidget {
  const CameraLandscapeView({
    super.key,
    required this.type,
    required this.title,
    required this.quality,
    required this.soundEnabled,
    required this.talkActive,
    required this.clarityMenuVisible,
    required this.onBack,
    required this.onClarityToggle,
    required this.onQualitySelected,
    required this.onSoundToggle,
    required this.onTalkToggle,
    this.batteryPercent,
    this.liveStage,
  });

  final DeviceKind type;
  final String title;
  final CameraQuality quality;
  final bool soundEnabled;
  final bool talkActive;
  final bool clarityMenuVisible;
  final VoidCallback onBack;
  final VoidCallback onClarityToggle;
  final ValueChanged<CameraQuality> onQualitySelected;
  final VoidCallback onSoundToggle;
  final VoidCallback onTalkToggle;
  final int? batteryPercent;

  /// 实时画面层；由调用方在开流成功时传入（通常是 `CameraLivePlayerVideo`）。
  ///
  /// 2026-11-11 用户反馈（逐字）：「播放器现在的横屏是一张图片，不是现在的视频流呢」——
  /// 原来这一层固定画 `DeviceLiveImage`（静态实况图），横屏永远是静态图；现在开流成功后
  /// 直接用实时播放器，未开流 / 失败时仍回退静态图。
  final Widget? liveStage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(cameraMessagesProvider);
    return Semantics(
      container: true,
      label: messages.landscapeViewSemantics,
      child: ColoredBox(
        key: const ValueKey('camera-landscape-view'),
        color: const Color(0xFF111827),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 2026-11-11 用户口径（逐字）：「播放视频画面的背景是一张卡通图片，应该
            // 就是黑色的呀」——横屏没有实时图层时也用播放器黑底，不铺静态实况图。
            liveStage ?? const ColoredBox(color: Color(0xFF111827)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x5F0F172A),
                    Color(0x0014110F),
                    Color(0x0014110F),
                    Color(0x650F172A),
                  ],
                  stops: [0, 0.28, 0.68, 1],
                ),
              ),
            ),
            if (clarityMenuVisible)
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('camera-landscape-dismiss-menu'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onClarityToggle,
                ),
              ),
            Positioned(
              // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
              // ——横屏浮层这一行 42dp 高，原 16dp 顶距让标题中心停在 37dp；
              // 补 1dp 到 17，标题 / 返回键与竖屏页头的 38dp 中线对齐。
              top: 17,
              right: 20,
              left: 20,
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 42,
                    // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一
                    // 口径）；压在这层深色相机画面上也仍用同一枚浅色圆钮。
                    child: DeviceTapTarget(
                      onTap: onBack,
                      semanticLabel: messages.backToPortraitLabel,
                      child: const BackArrowIcon(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                        shadows: [
                          Shadow(color: Color(0x94000000), blurRadius: 7),
                        ],
                      ),
                    ),
                  ),
                  if (batteryPercent case final battery?) ...[
                    const SizedBox(width: 12),
                    _CameraLandscapeBattery(batteryPercent: battery),
                  ],
                ],
              ),
            ),
            // 2026-11-25 用户口径（逐字）：「全屏横屏模式下，播放器是不应该有PTZ
            // 的云台控制操作按钮的」——横屏层不再叠云台方向盘；云台只保留在竖屏
            // 实时视频页的「云台」Tab 里。
            if (clarityMenuVisible)
              Positioned(
                key: const ValueKey('camera-landscape-clarity-menu'),
                right: 20,
                bottom: 68,
                child: CameraQualityMenu(
                  quality: quality,
                  onSelected: onQualitySelected,
                ),
              ),
            if (talkActive)
              const Positioned(
                left: 20,
                bottom: 18,
                child: _CameraTalkStatus(),
              ),
            Positioned(
              right: 20,
              bottom: 16,
              child: Row(
                children: [
                  _LandscapeCameraControl(
                    key: const ValueKey('camera-landscape-quality'),
                    semanticLabel: messages.qualitySelectorSemantics(
                      quality.displayLabel(messages.language),
                    ),
                    painter: const DeviceVideoControlPainter(0),
                    onTap: onClarityToggle,
                  ),
                  const SizedBox(width: 8),
                  // 声音键（不是对讲）：清晰度右边这一枚，喂食器横屏照旧保留。
                  _LandscapeCameraControl(
                    key: const ValueKey('camera-landscape-sound'),
                    semanticLabel: soundEnabled
                        ? messages.turnSoundOffSemantics
                        : messages.turnSoundOnSemantics,
                    painter: DeviceVideoControlPainter(
                      1,
                      soundEnabled: soundEnabled,
                    ),
                    onTap: onSoundToggle,
                  ),
                  // 2026-11-27 用户口径（逐字）：「带摄像头喂食器，实时视频画面点击
                  // 横屏后的语音对讲按钮去掉，要分清楚不是声音按钮，是对讲按钮」——
                  // 喂食器横屏只留清晰度 / 声音，语音对讲（麦克风）整枚下线；
                  // 摄像机横屏仍保留对讲，排布维持「声音在左、对讲在右」。
                  if (type != DeviceKind.feeder) ...[
                    const SizedBox(width: 8),
                    _LandscapeCameraControl(
                      key: const ValueKey('camera-landscape-talk'),
                      semanticLabel: talkActive
                          ? messages.stopTalkLabel
                          : messages.startTalkLabel,
                      active: talkActive,
                      painter: const _CameraMicrophonePainter(),
                      onTap: onTalkToggle,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 横屏右上角电池角标：深色半透明胶囊 + 电量百分比。
class _CameraLandscapeBattery extends StatelessWidget {
  const _CameraLandscapeBattery({required this.batteryPercent});

  final int batteryPercent;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('camera-landscape-battery'),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0x5F0F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x3DFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ComicIcon(
            LucideIcons.battery,
            size: 15,
            color: PetColors.onCoral,
          ),
          const SizedBox(width: 5),
          Text(
            '$batteryPercent%',
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _LandscapeCameraControl extends StatefulWidget {
  const _LandscapeCameraControl({
    required this.semanticLabel,
    required this.painter,
    required this.onTap,
    this.active = false,
    super.key,
  });

  final String semanticLabel;
  final CustomPainter painter;
  final VoidCallback onTap;
  final bool active;

  @override
  State<_LandscapeCameraControl> createState() =>
      _LandscapeCameraControlState();
}

class _LandscapeCameraControlState extends State<_LandscapeCameraControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _LandscapeCameraControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _syncPulse();
  }

  void _syncPulse() {
    final shouldAnimate =
        widget.active && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate) {
      if (!_pulseController.isAnimating) {
        unawaited(_pulseController.repeat(reverse: true));
      }
    } else {
      _pulseController
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: DeviceTapTarget(
        onTap: widget.onTap,
        semanticLabel: widget.semanticLabel,
        borderRadius: widget.active ? 22 : 0,
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final progress = _pulseController.value;
            return Transform.scale(
              scale: widget.active ? 1 + 0.06 * progress : 1,
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: widget.active
                      ? const Color(0xE64397F7)
                      : Colors.transparent,
                  shape: BoxShape.circle,
                  // 纯图标媒体控件：形状 / 尺寸 / 激活色不动，只去掉原来那层
                  // 随脉冲放大的珊瑚外发光（扁平口径不许发光重影）。
                ),
                alignment: Alignment.center,
                child: child,
              ),
            );
          },
          child: SizedBox.square(
            dimension: 20,
            child: CustomPaint(painter: widget.painter),
          ),
        ),
      ),
    );
  }
}

class _CameraTalkStatus extends ConsumerWidget {
  const _CameraTalkStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(cameraMessagesProvider);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          key: const ValueKey('camera-landscape-talk-status'),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0x9E1C1816),
            border: Border.all(color: const Color(0x3DFFFFFF)),
            borderRadius: BorderRadius.circular(99),
            boxShadow: const [
              BoxShadow(
                color: Color(0x29000000),
                offset: Offset(0, 6),
                blurRadius: 18,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFFA8966),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Color(0x29FA8966), spreadRadius: 4),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Text(
                messages.talkingNowLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 摄像机详情页视频区的「正在对讲中…」徽标（对应 HTML `.camera-talking-badge`）。
///
/// 白底胶囊 + 红点 + 文案，居中叠在视频画面上；对讲关闭时由调用方移除。
class CameraTalkingBadge extends ConsumerWidget {
  const CameraTalkingBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(cameraMessagesProvider);
    return Container(
      key: const ValueKey('camera-talking-badge'),
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xF0FFFFFF),
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33392B25),
            offset: Offset(0, 8),
            blurRadius: 22,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Color(0xFF4397F7),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x384397F7), spreadRadius: 4)],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            messages.intercomActiveLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFFAF543B),
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

/// 云台方向区域：圆盘按 45° 对角射线划分为上/下/左/右四块楔形区域。
///
/// 按住整块区域时，区域底色与方向图标同步高亮（按住 StartPTZ / 松开
/// StopPTZ），让用户清楚感知点击范围与按键状态。
class _PtzDirectionRegion extends ConsumerStatefulWidget {
  const _PtzDirectionRegion({
    required this.direction,
    required this.onDirectionStart,
    required this.onDirectionStop,
  });

  final CameraPtzDirection direction;
  final ValueChanged<CameraPtzDirection> onDirectionStart;
  final VoidCallback onDirectionStop;

  @override
  ConsumerState<_PtzDirectionRegion> createState() =>
      _PtzDirectionRegionState();
}

class _PtzDirectionRegionState extends ConsumerState<_PtzDirectionRegion> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTapDown() {
    if (_pressed) return;
    _setPressed(true);
    // 按住时只发一次 StartPTZ，按住期间不重复下发。
    widget.onDirectionStart(widget.direction);
  }

  void _handleTapEnd() {
    if (!_pressed) return;
    _setPressed(false);
    // 松开（含手势被取消）立即补发 StopPTZ。
    widget.onDirectionStop();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    // PhysicalShape 按楔形裁剪并做形状级点击判定，只有落在本方向区域内的
    // 按压才会触发；颜色随按压状态变化，形成整块区域的点击反馈。
    // 2026-11-11 用户口径（逐字）：「横屏的上下左右按钮能不能小一点，然后放在
    // 左下角」——方向盘支持自定义尺寸后，四个方向键不能再用 228 的绝对偏移摆位；
    // 改成四边对齐，任意 size 都贴着圆盘边缘。
    final alignment = switch (widget.direction) {
      CameraPtzDirection.up => Alignment.topCenter,
      CameraPtzDirection.down => Alignment.bottomCenter,
      CameraPtzDirection.left => Alignment.centerLeft,
      CameraPtzDirection.right => Alignment.centerRight,
    };
    final keyName = switch (widget.direction) {
      CameraPtzDirection.up => 'camera-ptz-key-up',
      CameraPtzDirection.down => 'camera-ptz-key-down',
      CameraPtzDirection.left => 'camera-ptz-key-left',
      CameraPtzDirection.right => 'camera-ptz-key-right',
    };
    return PhysicalShape(
      clipper: _PtzWedgeClipper(widget.direction),
      clipBehavior: Clip.antiAlias,
      // 2026-11-11 用户口径（逐字）：「按上下左右时，应该只有按钮变颜色，不要其他
      // 效果」——楔形命中区恒为透明，按压不再给整块水洗；反馈只落在箭头本身（见下）。
      color: Colors.transparent,
      elevation: 0,
      child: Semantics(
        button: true,
        label: messages.ptzDirectionSemantics(
          widget.direction.displayLabel(messages.language),
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _handleTapDown(),
          onTapUp: (_) => _handleTapEnd(),
          onTapCancel: _handleTapEnd,
          child: Stack(
            children: [
              Align(
                alignment: alignment,
                child: _PtzDirectionIcon(
                  key: ValueKey(keyName),
                  direction: widget.direction,
                  // 2026-11-11 用户口径（逐字）：「现在按上下左右，应该整个圆形区域都
                  // 变色呀」——按压回执交给整枚圆底：常态 25% 黑，按下转浅珊瑚半透明；
                  // 箭头保持纯白。
                  pressed: _pressed,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 云台方向图标：使用常见的 ^ 键盘方向三角标；56×56 保持原触控热区。
class _PtzDirectionIcon extends StatelessWidget {
  const _PtzDirectionIcon({
    super.key,
    required this.direction,
    required this.color,
    this.pressed = false,
  });

  final CameraPtzDirection direction;
  final Color color;

  /// 是否正被按住：整枚圆底跟着变色（与箭头同一档按压回执）。
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 56,
      child: Center(
        // 2026-11-11 用户口径（逐字）：「按钮最好来个比较透明的圆形背景」——
        // 每枚箭头配一圈 25% 黑度的圆形底（压在视频上像播放器控件），
        // 按压时圆底不变、只有箭头变珊瑚色。
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: pressed
                ? PetColors.playbackAccent.withValues(alpha: 0.72)
                : const Color(0x40000000),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: ComicIcon(
              switch (direction) {
                CameraPtzDirection.up => LucideIcons.chevronUp,
                CameraPtzDirection.down => LucideIcons.chevronDown,
                CameraPtzDirection.left => LucideIcons.chevronLeft,
                CameraPtzDirection.right => LucideIcons.chevronRight,
              },
              size: 34,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// 云台方向区域的楔形裁剪：以圆心为顶点、45° 对角射线为边界，四个区域
/// 互不重叠地铺满整个圆盘。
class _PtzWedgeClipper extends CustomClipper<Path> {
  const _PtzWedgeClipper(this.direction);

  final CameraPtzDirection direction;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final (startAngle, sweepAngle) = switch (direction) {
      CameraPtzDirection.up => (-math.pi / 4, -math.pi / 2),
      CameraPtzDirection.right => (-math.pi / 4, math.pi / 2),
      CameraPtzDirection.down => (math.pi / 4, math.pi / 2),
      CameraPtzDirection.left => (math.pi * 3 / 4, math.pi / 2),
    };
    return Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + math.cos(startAngle) * radius,
        center.dy + math.sin(startAngle) * radius,
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant _PtzWedgeClipper oldClipper) =>
      oldClipper.direction != direction;
}

/// 云台圆形方向盘：四个方向区域（按住 StartPTZ / 松开 StopPTZ）。
///
/// 从原底部弹层（`CameraPtzPanel`）抽离，供实时视频页云台 Tab 使用；
/// 方向键语义不变，画面移动由设备端完成。
class CameraPtzDial extends StatelessWidget {
  const CameraPtzDial({
    super.key,
    required this.onDirectionStart,
    required this.onDirectionStop,
    this.size = 228,
  });

  final ValueChanged<CameraPtzDirection> onDirectionStart;
  final VoidCallback onDirectionStop;

  /// 方向盘的边长（dp），默认 228（实时视频页云台 Tab 的原尺寸）。
  final double size;

  @override
  Widget build(BuildContext context) {
    // 2026-11-11 用户口径（逐字）：「横屏的…左右按钮好丑，不需要圆形卡片，只要留
    // 上下左右按钮就好了」——原来那枚 228dp 的白色圆盘（连落影）整块下线，只保留
    // 四个方向的楔形命中区与箭头本身；尺寸与点击区域不变。
    return SizedBox(
      key: const ValueKey('camera-ptz-dial'),
      width: size,
      height: size,
      child: Stack(
        children: [
          for (final direction in CameraPtzDirection.values)
            Positioned.fill(
              child: _PtzDirectionRegion(
                direction: direction,
                onDirectionStart: onDirectionStart,
                onDirectionStop: onDirectionStop,
              ),
            ),
        ],
      ),
    );
  }
}

class _CameraMicrophonePainter extends CustomPainter {
  const _CameraMicrophonePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 3, 6, 12),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(5, 11)
        ..cubicTo(5, 20.3, 19, 20.3, 19, 11)
        ..moveTo(12, 18)
        ..lineTo(12, 21)
        ..moveTo(8, 21)
        ..lineTo(16, 21),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 摄像机设备设置二级页：按 HTML 原型 1:1 还原（概览卡、状态开关、信息与解绑）。
///
/// 设备名称编辑已接入后端 `UpdateDeviceName`（见 docs/device-settings.md）；
/// 三个开关仍为本地 mock 成功效果；分享设备、解绑设备与设备编号沿用原有真实链路。
class CameraSettingsPage extends ConsumerStatefulWidget {
  const CameraSettingsPage({
    super.key,
    required this.device,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
    required this.onUnbindDevice,
  });

  final DeviceSummary? device;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;
  final Future<bool> Function(DeviceKind type) onUnbindDevice;

  @override
  ConsumerState<CameraSettingsPage> createState() => CameraSettingsPageState();
}

class CameraSettingsPageState extends ConsumerState<CameraSettingsPage> {
  late final TextEditingController _deviceNameController;
  late String _committedDeviceName;
  bool _nameEditorVisible = false;
  bool _unbindVisible = false;
  bool _firmwareVisible = false;
  String? _firmwareVersionOverride;
  bool _savingName = false;
  String? _nameError;

  // 以下两项为 mock 开关状态（docs/device-settings.md），点击只切换本地状态。
  bool _motionDetect = true;
  bool _privacyMode = false;

  String get _deviceName => _committedDeviceName;

  @override
  void initState() {
    super.initState();
    _committedDeviceName = widget.device?.name ?? DeviceKind.camera.name;
    _deviceNameController = TextEditingController(text: _committedDeviceName);
  }

  @override
  void dispose() {
    _deviceNameController.dispose();
    super.dispose();
  }

  void _openNameEditor() {
    _deviceNameController.text = _deviceName;
    setState(() {
      _nameEditorVisible = true;
      _nameError = null;
    });
  }

  /// 保存设备名称：真实链路调用 `UpdateDeviceName`；预览模式（未注入
  /// Repository）保持原有本地展示效果。
  Future<void> _saveName() async {
    final messages = ref.read(deviceMessagesProvider);
    final next = _deviceNameController.text.trim();
    if (next.isEmpty) {
      setState(() => _nameError = messages.deviceNameRequiredNotice);
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库就地提示并留在编辑态，**不发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；服务端
    // `device_rpc` 会用同一套词表独立判定，客户端预检只是即时反馈。
    if (shortNameContainsSensitive(next)) {
      setState(() => _nameError = messages.deviceNameSensitive);
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) {
      _saveNameLocally(next);
      return;
    }
    final device = widget.device;
    final license = device?.license ?? '';
    if (license.isEmpty || !(device?.isOwner ?? true)) {
      widget.onNotice(
        ref
            .read(deviceMessagesProvider)
            .deviceRenameFailureMessage(
              const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
            ),
      );
      return;
    }
    if (_savingName) return;
    setState(() => _savingName = true);
    final result = await repository.updateDeviceName(
      license: license,
      name: next,
    );
    if (!mounted) return;
    setState(() => _savingName = false);
    switch (result) {
      case DeviceSucceeded<DeviceRenameResult>(:final value):
        final changed = value.name != _committedDeviceName;
        _committedDeviceName = value.name;
        _deviceNameController.text = value.name;
        setState(() {
          _nameEditorVisible = false;
          _nameError = null;
        });
        widget.onNotice(
          changed
              ? messages.deviceNameUpdatedNotice
              : messages.deviceNameUnchangedNotice,
        );
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      case DeviceFailed<DeviceRenameResult>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        widget.onNotice(
          ref.read(deviceMessagesProvider).deviceRenameFailureMessage(failure),
        );
    }
  }

  /// 预览/未注入数据源时的本地改名效果（沿用原 mock 语义）。
  void _saveNameLocally(String next) {
    final messages = ref.read(deviceMessagesProvider);
    final clipped = next.characters.take(10).toString();
    final changed = clipped != _committedDeviceName;
    _committedDeviceName = clipped;
    _deviceNameController.text = clipped;
    ref
        .read(deviceListStateProvider.notifier)
        .renameDevice(widget.device?.deviceId ?? '', clipped);
    setState(() {
      _nameEditorVisible = false;
      _nameError = null;
    });
    widget.onNotice(
      changed
          ? messages.deviceNameUpdatedNotice
          : messages.deviceNameUnchangedNotice,
    );
  }

  Future<void> _copyDeviceInfo(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      widget.onNotice(ref.read(deviceMessagesProvider).infoCopiedNotice);
    }
  }

  Future<bool> _confirmUnbind() async {
    final ok = await widget.onUnbindDevice(DeviceKind.camera);
    if (!mounted) return false;
    if (ok) {
      // 解绑成功直接回设备层：设备从列表消失即确认，不再跨页弹成功 toast
      // （2026-12-03 用户口径）。
      widget.onClose();
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    if (_firmwareVisible) {
      return _buildFirmwarePage();
    }
    return Stack(
      key: const ValueKey('camera-settings-page'),
      children: [
        const Positioned.fill(child: PetAppBackground()),
        // 顶部统一使用标准 AppBar 作为标题栏：由 AppBar 自动预留状态栏安全区，
        // 内容滚动区位于标题栏之下，内容不穿过标题。
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeviceSettingsAppBar(
                key: const ValueKey('camera-settings-header'),
                title: messages.settingsTitle,
                onBack: widget.onClose,
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('camera-settings-scroll'),
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    8,
                    18,
                    36 + widget.safeBottom,
                  ),
                  children: [
                    DeviceSettingsOverviewCard(
                      imageAsset: PetAssets.deviceCamera,
                      deviceName: _deviceName,
                      onlineStatus:
                          widget.device?.onlineStatus ??
                          DeviceOnlineStatus.unknown,
                      onEditName: _openNameEditor,
                      onCopy: _copyDeviceInfo,
                      keyPrefix: 'camera',
                      infoRows: [
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceIdLabel,
                          value: _infoLicense,
                        ),
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceModelLabel,
                          value: _infoModelCode,
                        ),
                        if (_infoIccid case final iccid?)
                          DeviceSettingsOverviewInfo(
                            label: messages.iccIdLabel,
                            value: iccid,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DeviceSettingsToggleRow(
                            title: messages.motionDetectionTitle,
                            detail: messages.motionDetectionDetail,
                            value: _motionDetect,
                            onChanged: (value) =>
                                setState(() => _motionDetect = value),
                          ),
                          DeviceSettingsToggleRow(
                            title: messages.privacyModeTitle,
                            detail: messages.privacyModeDetail,
                            value: _privacyMode,
                            last: true,
                            onChanged: (value) =>
                                setState(() => _privacyMode = value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DeviceSettingsInfoRow(
                            label: messages.firmwareVersionLabel,
                            value: _firmwareValue,
                            onTap: () =>
                                setState(() => _firmwareVisible = true),
                          ),
                          DeviceSettingsInfoRow(
                            label: messages.lastSyncLabel,
                            value: _lastSyncedValue,
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsBottomActions(
                      onUnbind: () => setState(() => _unbindVisible = true),
                      leave: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_nameEditorVisible)
          Positioned.fill(
            child: DeviceNameEditor(
              keyPrefix: 'camera',
              controller: _deviceNameController,
              error: _nameError,
              saving: _savingName,
              onCancel: () => setState(() => _nameEditorVisible = false),
              onSave: _saveName,
            ),
          ),
        if (_unbindVisible)
          Positioned.fill(
            child: DeviceUnbindDialog(
              keyPrefix: 'camera',
              deviceName: _deviceName,
              safeBottom: widget.safeBottom,
              leave: false,
              onCancel: () => setState(() => _unbindVisible = false),
              onConfirm: _confirmUnbind,
            ),
          ),
      ],
    );
  }

  String get _firmwareValue {
    final firmwareVersion =
        _firmwareVersionOverride ?? widget.device?.firmwareVersion;
    return (firmwareVersion == null || firmwareVersion.isEmpty)
        ? ref.read(deviceMessagesProvider).firmwareFallbackVersion
        : firmwareVersion;
  }

  void _onFirmwareUpgraded(String version) {
    setState(() => _firmwareVersionOverride = version);
    ref
        .read(deviceListStateProvider.notifier)
        .updateFirmwareVersion(widget.device?.deviceId ?? '', version);
  }

  String get _infoLicense {
    final license = widget.device?.license;
    return (license == null || license.isEmpty) ? 'MQ-2026-0718' : license;
  }

  String get _infoModelCode =>
      widget.device?.productModelOr('MQ-Camera C1') ?? 'MQ-Camera C1';

  String? get _infoIccid {
    final iccid = widget.device?.iccid;
    return (iccid == null || iccid.isEmpty) ? null : iccid;
  }

  Widget _buildFirmwarePage() {
    return FirmwareUpgradePage(
      currentVersion: _firmwareValue,
      license: widget.device?.license ?? '',
      onUpgradeSucceeded: _onFirmwareUpgraded,
      onBack: () => setState(() => _firmwareVisible = false),
    );
  }

  String get _lastSyncedValue {
    final synced = widget.device?.lastSyncedAt;
    if (synced == null) return '—';
    final local = synced.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final messages = ref.read(deviceMessagesProvider);
    if (sameDay) return messages.todayAtTime(time);
    return messages.monthDayAtTime(local.month, local.day, time);
  }
}
