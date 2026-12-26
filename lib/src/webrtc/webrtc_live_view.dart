import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'webrtc_live_models.dart';

/// 承载原生视频画面的平台视图。
///
/// 画面渲染完全在原生侧完成；Flutter 只负责把平台视图放进页面树。
final class WebRtcLiveView extends StatefulWidget {
  const WebRtcLiveView({
    required this.playerIdFuture,
    this.backgroundColor = const Color(0xFF050505),
    this.placeholder,
    super.key,
  });

  /// 由页面创建的播放器 id 异步结果，创建成功后渲染平台视图。
  final Future<int> playerIdFuture;
  final Color backgroundColor;

  /// 平台视图创建完成前显示的占位内容（骨架屏/静态图），避免黑屏闪烁。
  final Widget? placeholder;

  @override
  State<WebRtcLiveView> createState() => _WebRtcLiveViewState();
}

final class _WebRtcLiveViewState extends State<WebRtcLiveView> {
  bool _viewCreated = false;

  void _onPlatformViewCreated(int _) {
    if (mounted) setState(() => _viewCreated = true);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.backgroundColor,
      child: FutureBuilder<int>(
        future: widget.playerIdFuture,
        builder: (context, snapshot) {
          final playerId = snapshot.data;
          if (playerId == null) {
            return widget.placeholder ?? const SizedBox.expand();
          }
          // playerId 就绪后立即创建平台视图（不能等 onPlatformViewCreated，
          // 否则回调永远不会触发）；占位作为遮罩叠在上方，视图创建后移除。
          return Stack(
            fit: StackFit.expand,
            children: [
              _buildPlatformView(playerId, _onPlatformViewCreated),
              if (!_viewCreated) widget.placeholder ?? const SizedBox.expand(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPlatformView(
    int playerId,
    PlatformViewCreatedCallback onCreated,
  ) {
    final creationParams = <String, Object?>{'playerId': playerId};
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidView(
          viewType: webRtcLiveViewType,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: onCreated,
        );
      case TargetPlatform.iOS:
        return UiKitView(
          viewType: webRtcLiveViewType,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: onCreated,
        );
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return const SizedBox.expand();
    }
  }
}
