import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'webrtc_playback_models.dart';

/// 承载原生点播视频画面的平台视图。
///
/// 与实时直播视图相互独立：使用独立的平台视图类型
/// `webrtc_playback_player/view`，画面渲染完全在原生侧完成。
final class WebRtcPlaybackView extends StatefulWidget {
  const WebRtcPlaybackView({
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
  State<WebRtcPlaybackView> createState() => _WebRtcPlaybackViewState();
}

final class _WebRtcPlaybackViewState extends State<WebRtcPlaybackView> {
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
          viewType: webRtcPlaybackViewType,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: onCreated,
        );
      case TargetPlatform.iOS:
        return UiKitView(
          viewType: webRtcPlaybackViewType,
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
