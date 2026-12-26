import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_network_image.dart';
import 'cloud_service_page.dart';
import 'devices_common.dart';
import 'devices_message_detail_widgets.dart';

import '../theme/pet_typography.dart';

/// 设备「今日动态」消息详情层。
///
/// 摄像头动态带云回看视频地址时直接展示播放器；未开通云回看时展示
/// 开通引导与激活流程。其余设备类型保留原图片/视频切换交互。
///
/// 展示文案由本层自己按当前语言取（`deviceMessagesProvider`），
/// 调用方无需额外传参。
class DeviceMessageDetailLayer extends ConsumerStatefulWidget {
  const DeviceMessageDetailLayer({
    super.key,
    required this.type,
    required this.time,
    required this.title,
    required this.avatar,
    required this.detail,
    required this.cloudPlaybackActive,
    this.license,
    required this.imageUrl,
    required this.videoUrl,
    required this.onBack,
    required this.onCloudActivated,
    required this.onNotice,
  });

  final DeviceKind type;
  final String time;
  final String title;
  final String? avatar;
  final String detail;
  final bool cloudPlaybackActive;

  /// 当前设备 license（可选）：开通云回看时把目标设备默认锁到这台设备，
  /// 带摄像头的喂食器同样适用。
  final String? license;
  final String? imageUrl;
  final String? videoUrl;
  final VoidCallback onBack;
  final ValueChanged<int> onCloudActivated;
  final ValueChanged<String> onNotice;

  @override
  ConsumerState<DeviceMessageDetailLayer> createState() =>
      DeviceMessageDetailLayerState();
}

class DeviceMessageDetailLayerState
    extends ConsumerState<DeviceMessageDetailLayer> {
  bool _showVideo = false;
  bool _videoPlaying = false;

  /// 开通页 push 中的防重复标记。
  ///
  /// 原浮层实现靠 `setState` 立即把 UI 换成浮层来隐式防重复；改成路由 push 后
  /// 同一帧内的快速连点会压入两个开通页，这里显式挡住（与卡回看页的入口行为一致）。
  bool _cloudServiceOpening = false;

  /// 当前云回看开通状态：设备套餐台账是唯一真实来源（开通成功后本层即时生效），
  /// 台账未就绪（预览 / 演示）时回退入口传入的状态。
  ///
  /// 只能在 build 链路里取（内部 watch）。
  bool get _cloudPlaybackActive {
    final ledger = ref.watch(
      deviceServicePackageStateProvider(widget.license ?? ''),
    );
    return ledger.ledger?.hasCloudPlayback ?? widget.cloudPlaybackActive;
  }

  @override
  void initState() {
    super.initState();
    // 摄像头动态详情默认展示云回看播放器并处于播放中。
    if (widget.type == DeviceKind.camera) {
      _showVideo = true;
      _videoPlaying = true;
    }
  }

  /// 打开「云存储权益开通页」。
  ///
  /// 此前这里是页内浮层的**假实现**：确认后只跑一个 650ms 定时器就地回报激活
  /// 成功，无仓库、无网络、无真实扣费，却与真实开通页共用同一套 UI 组件——真机上
  /// 表现为「显示价格 + 确认支付，但什么都没发生」。现统一 push 真实的
  /// [CloudServicePage]（走仓库与服务端扣费），页内浮层实现整体删除。
  Future<void> _openCloudService() async {
    if (_cloudServiceOpening) return;
    _cloudServiceOpening = true;
    setState(() => _videoPlaying = false);
    try {
      final activated = await Navigator.of(context).push<bool>(
        petSlideRoute<bool>(
          pageBuilder: (_) => CloudServicePage(
            preferredLicense: widget.license,
            onCloudActivated: widget.onCloudActivated,
            onNotice: widget.onNotice,
          ),
        ),
      );
      if (activated == true && mounted) {
        // 开通成功：回到视频详情并停在未播放状态，设备套餐台账由入口页刷新。
        setState(() {
          _showVideo = true;
          _videoPlaying = false;
        });
      }
    } finally {
      _cloudServiceOpening = false;
    }
  }

  void _handleBack() {
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.type == DeviceKind.camera) {
      return _buildCameraMessageDetail(context);
    }
    return Stack(
      children: [
        const Positioned.fill(child: PetAppBackground()),
        Positioned(
          top: PetSizes.pageHeaderHeight,
          right: 0,
          bottom: 0,
          left: 0,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stageHeight = constraints.maxWidth * 9 / 16;
              final contentHeight = stageHeight + 114;
              final cardHeight = math.max(
                math.min(
                  constraints.maxHeight - PetSizes.pageHeaderHeight,
                  680.0,
                ),
                contentHeight,
              );
              return SingleChildScrollView(
                key: const ValueKey('devices-message-detail-scroll'),
                primary: false,
                clipBehavior: Clip.hardEdge,
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 34),
                child: Transform.translate(
                  offset: const Offset(0, -36),
                  child: SizedBox(
                    height: cardHeight,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: stageHeight,
                          child: OverflowBox(
                            minWidth: constraints.maxWidth,
                            maxWidth: constraints.maxWidth,
                            minHeight: stageHeight,
                            maxHeight: stageHeight,
                            child: SizedBox(
                              key: const ValueKey(
                                'devices-message-detail-media',
                              ),
                              width: constraints.maxWidth,
                              height: stageHeight,
                              child: _buildNonCameraMessageMedia(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        DeviceMessageMediaTabs(
                          showVideo: _showVideo,
                          onSelected: (showVideo) {
                            if (_showVideo == showVideo) return;
                            setState(() {
                              _showVideo = showVideo;
                              _videoPlaying = false;
                            });
                          },
                        ),
                        const SizedBox(height: 20),
                        DeviceMessageDetailInfo(
                          time: widget.time,
                          title: widget.title,
                          avatar: widget.avatar,
                          // 今日吃播接的是真实平台事件：事件带 AI 分析正文时
                          // 在详情里展示（原来非摄像头类型不展示 detail）。
                          description:
                              widget.type == DeviceKind.feeder &&
                                  widget.detail.trim().isNotEmpty
                              ? widget.detail.trim()
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: SizedBox(
            key: const ValueKey('devices-message-detail-header'),
            height: PetSizes.pageHeaderHeight,
            child: Padding(
              padding: devicePageHeaderPadding(context),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DeviceMessageBackButton(
                        onTap: _handleBack,
                        semanticLabel: ref
                            .watch(deviceMessagesProvider)
                            .messageDetailBackSemantics,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      // 标题按设备种类映射（`DeviceKind` 定义在 devices_common_types）。
                      widget.type.messageDetailTitle(
                        ref.watch(deviceMessagesProvider).language,
                      ),
                      textAlign: TextAlign.center,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        // 2026-11-12：页头标题统一 20。
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 非摄像头设备（当前是喂食器「今日吃播」）的详情媒体。
  ///
  /// 吃到真实事件时展示事件自带的云抓图 / 云视频；没有地址时保持原来的
  /// 设备实拍图与「图片 / 视频」切换口径。
  Widget _buildNonCameraMessageMedia() {
    if (_showVideo) {
      final videoUrl = widget.videoUrl?.trim() ?? '';
      if (videoUrl.isNotEmpty) {
        // 未开通云回看：即使事件带着云视频地址也只给抓图，不建播放器
        // （用户口径 2026-11-17：没有云回看就不应该有播放器，只是一张图片）。
        if (!_cloudPlaybackActive) return _buildMessageImage();
        final imageUrl = widget.imageUrl?.trim() ?? '';
        return DeviceMessageCloudVideoPreview(
          type: widget.type,
          videoUrl: videoUrl,
          imageUrl: imageUrl.isEmpty ? null : imageUrl,
          playing: _videoPlaying,
          onToggle: () => setState(() => _videoPlaying = !_videoPlaying),
        );
      }
      return _cloudPlaybackActive
          ? DeviceMessageVideoPreview(
              type: widget.type,
              playing: _videoPlaying,
              onToggle: () => setState(() => _videoPlaying = !_videoPlaying),
            )
          : DeviceMessageCloudPreview(
              type: widget.type,
              onActivate: _openCloudService,
            );
    }
    return _buildMessageImage();
  }

  /// 事件抓图（未开通云回看 / 图片分签的统一媒体）。
  Widget _buildMessageImage() {
    final imageUrl = widget.imageUrl?.trim() ?? '';
    if (imageUrl.isEmpty) return DeviceMessageMediaImage(type: widget.type);
    return ClipRect(
      child: PetNetworkImage(
        url: imageUrl,
        decodeWidth: 1080,
        fallback: DeviceMessageMediaImage(type: widget.type),
        loadingFallback: DeviceMessageMediaImage(type: widget.type),
      ),
    );
  }

  Widget _buildCameraMessageMedia() {
    final videoUrl = widget.videoUrl?.trim() ?? '';
    if (videoUrl.isNotEmpty) {
      // 云回看未开通时只展示抓图，下方已有开通引导；不建播放器（同一用户口径）。
      if (!_cloudPlaybackActive) return _buildMessageImage();
      return DeviceMessageCloudVideoPreview(
        type: widget.type,
        videoUrl: videoUrl,
        imageUrl: widget.imageUrl,
        playing: _videoPlaying,
        onToggle: () => setState(() => _videoPlaying = !_videoPlaying),
      );
    }
    return _cloudPlaybackActive
        ? DeviceMessageVideoPreview(
            type: widget.type,
            playing: _videoPlaying,
            onToggle: () => setState(() => _videoPlaying = !_videoPlaying),
          )
        : DeviceMessageCloudPreview(
            type: widget.type,
            onActivate: _openCloudService,
            showInlineCta: false,
          );
  }

  Widget _buildCameraMessageDetail(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: PetAppBackground()),
        Positioned(
          top: PetSizes.pageHeaderHeight,
          right: 0,
          bottom: 0,
          left: 0,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stageHeight = constraints.maxWidth * 9 / 16;
              return SingleChildScrollView(
                key: const ValueKey('devices-message-detail-scroll'),
                primary: false,
                clipBehavior: Clip.hardEdge,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      key: const ValueKey('devices-message-detail-media'),
                      height: stageHeight,
                      child: _buildCameraMessageMedia(),
                    ),
                    const SizedBox(height: 18),
                    DeviceMessageDetailInfo(
                      time: widget.time,
                      title: widget.title,
                      avatar: widget.avatar,
                      description: widget.detail.trim().isEmpty
                          ? ref
                                .watch(deviceMessagesProvider)
                                .messageDetailFallbackDescription
                          : widget.detail.trim(),
                    ),
                    const SizedBox(height: 16),
                    if (_cloudPlaybackActive)
                      const DeviceMessageCloudActiveNote()
                    else
                      DeviceMessageCloudUpsell(onActivate: _openCloudService),
                  ],
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: SizedBox(
            key: const ValueKey('devices-message-detail-header'),
            height: PetSizes.pageHeaderHeight,
            child: Padding(
              padding: devicePageHeaderPadding(context),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DeviceMessageBackButton(
                        onTap: _handleBack,
                        semanticLabel: '返回设备详情',
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      DeviceKind.camera.messageDetailTitle(
                        ref.watch(deviceMessagesProvider).language,
                      ),
                      textAlign: TextAlign.center,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        // 2026-11-12：页头标题统一 20。
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
