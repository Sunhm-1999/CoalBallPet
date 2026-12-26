// 「虚拟体验」摄像机实时监控页：账号还没有摄像机时的演示页。
//
// 首页宠物卡设备条的摄像机格（设备条默认隐藏，见 `debugShowHomePetEquipmentStrip`）
// 在账号没有摄像机时，引导层的主按钮「虚拟体验」
// 进入本页（此前落的是「消息」列表页，用户口径 2026-10-10 要求改成监控页）。
//
// 版式复用设备页摄像机的实时监控：画面区 + 「设备 / 语音对讲 / 云台 / 功能」
// 四个 Tab（复用共享组件 `CameraLivePage`，不另起一套）。差别只在数据与链路：
//   1. 画面是随包原型实况图（`DeviceLiveImage`），不建立 WebRTC 会话；
//   2. 对讲 / 清晰度 / 声音留本地演示态，云台、横屏、回看只提示「演示态不可用」；
//   3. 不请求事件、AI、回看、套餐等任何真实接口，也不写回业务状态；
//   4. 「消息」入口交回调用方（账号没有摄像机时首页注入的是内置演示消息的预览
//      链路），因此本页只声明回调，不自己挑数据源。

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/device_messages.dart';
import '../widgets/device_demo_notice_banner.dart';
import '../widgets/furball_toast.dart';
import 'camera_ai_common.dart';
import 'camera_live_page.dart';
import 'devices_camera_pages.dart';
import 'devices_common_display.dart';
import 'devices_common_types.dart';
import '../theme/pet_tokens.dart';

/// 「虚拟体验」摄像机监控页（演示态，未接入摄像机）。
class CameraVirtualLivePage extends ConsumerStatefulWidget {
  const CameraVirtualLivePage({required this.onMessagesTap, super.key});

  /// 设备 Tab「消息」入口回调。
  ///
  /// 由调用方决定落到哪个消息页：账号没有摄像机时，首页注入的是内置演示消息的
  /// 预览链路（`CameraMessagesPage` + `CameraPreviewSources`），本页不感知数据源。
  final VoidCallback onMessagesTap;

  @override
  ConsumerState<CameraVirtualLivePage> createState() =>
      _CameraVirtualLivePageState();
}

class _CameraVirtualLivePageState extends ConsumerState<CameraVirtualLivePage> {
  /// 本地演示态：对讲、声音、清晰度都只改本地状态 + 提示，不落到设备。
  bool _talkActive = false;
  bool _soundEnabled = true;
  bool _clarityMenuVisible = false;
  CameraQuality _quality = CameraQuality.hd;

  CameraMessageCatalog get _cameraMessages => ref.read(cameraMessagesProvider);

  DeviceMessageCatalog get _deviceMessages => ref.read(deviceMessagesProvider);

  void _showNotice(String message) {
    if (!mounted) return;
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 2200),
    );
  }

  /// 演示态没有真实设备：需要真实链路的能力（云台 / 横屏 / 回看）只提示。
  void _notifyDemoUnavailable() =>
      _showNotice(_cameraMessages.demoUnavailableHint);

  void _toggleTalk() {
    final active = !_talkActive;
    setState(() => _talkActive = active);
    _showNotice(
      active
          ? _deviceMessages.cameraTalkConnectedNotice
          : _deviceMessages.cameraTalkEndedNotice,
    );
  }

  void _toggleSound() {
    final enabled = !_soundEnabled;
    setState(() => _soundEnabled = enabled);
    _showNotice(
      enabled
          ? _deviceMessages.cameraSoundEnabledNotice
          : _deviceMessages.cameraSoundDisabledNotice,
    );
  }

  void _toggleClarityMenu() {
    setState(() => _clarityMenuVisible = !_clarityMenuVisible);
  }

  void _selectQuality(CameraQuality quality) {
    setState(() {
      _quality = quality;
      _clarityMenuVisible = false;
    });
    _showNotice(
      _deviceMessages.cameraQualitySwitched(
        quality.displayLabel(ref.read(appLanguageProvider)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final deviceMessages = ref.watch(deviceMessagesProvider);
    final title = ref.watch(homeMessagesProvider).cameraDeviceName;
    return CameraAiPageScaffold(
      // 本页底部是 `CameraLivePage` 那条贴底的 `PetBottomNavBar(dockedStyle: true)`：
      // 栏面自己铺到屏幕底（docked 栏高 + 安全区折算），所以骨架不再吃底部安全区，
      // 否则栏面停在安全区上沿、下面漏一条极光底（2026-11-19 吸底条适配复核）。
      bodyOwnsBottomInset: true,
      // 与设备页摄像机的实时监控同口径：宽屏把内容限宽在 600 后居中，
      // 背景仍整屏铺开（见 `devices_page.dart` 的 `shellWidth`）。
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: math.min(constraints.maxWidth, PetLayout.contentMaxWidth),
            height: constraints.maxHeight,
            child: Column(
              key: const ValueKey('camera-virtual-live-page'),
              children: [
                CameraAiHeader(
                  title: title,
                  backLabel: messages.backLabel,
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                DeviceDemoNoticeBanner(
                  language: ref.watch(appLanguageProvider),
                ),
                Expanded(
                  child: CameraLivePage(
                    stage: _buildStage(deviceMessages),
                    // 演示态没有设备摘要：不显示电量胶囊，也不显示离线遮罩。
                    cameraDevice: null,
                    talkActive: _talkActive,
                    onTalkToggle: _toggleTalk,
                    // 回看 / 分享直播 / 云台都要真实设备与直播会话，演示态只提示。
                    onCardReview: _notifyDemoUnavailable,
                    onMessagesTap: widget.onMessagesTap,
                    onShareLive: _notifyDemoUnavailable,
                    onPtzStart: (_) => _notifyDemoUnavailable(),
                    onPtzStop: () {},
                    onQualitySelected: _selectQuality,
                    cameraQuality: _quality,
                    onNotice: _showNotice,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 画面区：原型实况图 + 底部三条控制（清晰度 / 声音 / 横屏），
  /// 与设备页摄像机的视频区同版式（同一套 `DeviceVideoControl` 与
  /// `CameraQualityMenu`），只是不接真实码流。
  Widget _buildStage(DeviceMessageCatalog messages) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DeviceLiveImage(
          type: DeviceKind.camera,
          detail: true,
          cameraQuality: _quality,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x120F172A), Color(0x00291F1B), Color(0x260F172A)],
              stops: [0, 0.38, 1],
            ),
          ),
        ),
        if (_talkActive)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 60,
            child: IgnorePointer(child: Center(child: CameraTalkingBadge())),
          ),
        Positioned(
          right: 18,
          bottom: 14,
          left: 18,
          child: Row(
            children: [
              Expanded(
                child: DeviceVideoControl(
                  key: const ValueKey('camera-virtual-control-quality'),
                  index: 0,
                  label: messages.clarityControlLabel,
                  onTap: _toggleClarityMenu,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DeviceVideoControl(
                  key: const ValueKey('camera-virtual-control-sound'),
                  index: 1,
                  label: messages.soundControlLabel,
                  active: _soundEnabled,
                  activeColor: Colors.white,
                  soundEnabled: _soundEnabled,
                  onTap: _toggleSound,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DeviceVideoControl(
                  key: const ValueKey('camera-virtual-control-landscape'),
                  index: 2,
                  label: messages.landscapeControlLabel,
                  onTap: _notifyDemoUnavailable,
                ),
              ),
            ],
          ),
        ),
        if (_clarityMenuVisible)
          Positioned(
            key: const ValueKey('camera-virtual-clarity-menu'),
            left: 18,
            bottom: 68,
            child: CameraQualityMenu(
              quality: _quality,
              onSelected: _selectQuality,
            ),
          ),
      ],
    );
  }
}
