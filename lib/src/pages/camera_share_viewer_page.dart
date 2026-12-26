import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../webrtc/webrtc_live_models.dart';
import '../webrtc/webrtc_live_view.dart';
import '../webrtc/webrtc_share_models.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/camera_share_invalid_page.dart';
import '../widgets/pet_app_background.dart';
import 'devices_camera_live_provider.dart';

import '../theme/pet_typography.dart';

const _webRtcShareFallbackUserId = String.fromEnvironment(
  'WEBRTC_DEVICE_TOKEN_USER_ID',
  defaultValue: '15662166152',
);

/// 直播分享观看页：观众用自己的账号以 `Mode="relay"` 独立起会话播放。
///
/// 分享链接只携带设备身份，绝不使用房主的 SessionID/AccessToken；服务端
/// 复用同一路发布会话。发布会话回收/直播结束时进入明确的结束态并可返回。
final class CameraShareViewerPage extends ConsumerStatefulWidget {
  const CameraShareViewerPage({super.key, this.payload});

  final WebRtcLiveSharePayload? payload;

  @override
  ConsumerState<CameraShareViewerPage> createState() =>
      _CameraShareViewerPageState();
}

final class _CameraShareViewerPageState
    extends ConsumerState<CameraShareViewerPage> {
  final Object _scopeKey = Object();
  bool _startScheduled = false;
  WebRtcStartRequest? _lastRequest;
  late final DeviceCameraLiveControllerNotifier _notifier;

  /// 分享观看的埋点一次性开关（首帧/失效页只报一次）。
  bool _firstFrameTracked = false;
  bool _invalidTracked = false;
  DateTime? _openedAt;

  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  /// 分享观看域事件入口（04-A §25）。
  void _trackShare(
    String eventKey, {
    required AnalyticsEtype etype,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: etype,
          pageId: AnalyticsPageId.liveShareViewer,
          flowId: AnalyticsFlowId.liveShare,
          params: params,
        );
  }

  /// 分享失效/未登录页曝光（只报一次）。
  void _trackInvalid(String reason) {
    if (_invalidTracked) return;
    _invalidTracked = true;
    _trackShare(
      AnalyticsEventKey.invalidView,
      etype: AnalyticsEtype.page,
      params: <String, Object?>{'reason': reason},
    );
  }

  int get _costMs {
    final openedAt = _openedAt;
    return openedAt == null
        ? 0
        : DateTime.now().difference(openedAt).inMilliseconds;
  }

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    _notifier = ref.read(deviceCameraLiveStateProvider(_scopeKey).notifier);
    // 分享链接被打开（04-A §25 `link_open`）。
    _trackShare(
      AnalyticsEventKey.linkOpen,
      etype: AnalyticsEtype.step,
      params: const <String, Object?>{'source': 'deeplink', 'kind': 'live'},
    );
    if (widget.payload == null) {
      _trackInvalid('invalid_payload');
    }
    // 观众首帧（04-A §25 `viewer_first_frame`）。
    ref.listenManual<WebRtcPlayerState>(
      deviceCameraLiveStateProvider(_scopeKey).select((s) => s.playerState),
      (previous, next) {
        if (next != WebRtcPlayerState.playing || _firstFrameTracked) return;
        _firstFrameTracked = true;
        _trackShare(
          AnalyticsEventKey.viewerFirstFrame,
          etype: AnalyticsEtype.step,
          params: <String, Object?>{'costMs': _costMs},
        );
      },
    );
  }

  @override
  void dispose() {
    // 观众退出（04-A §25 `viewer_leave`）。
    _trackShare(
      AnalyticsEventKey.viewerLeave,
      etype: AnalyticsEtype.step,
      params: <String, Object?>{'durationMs': _costMs},
    );
    unawaited(_notifier.disposePlayer());
    super.dispose();
  }

  void _scheduleStart(WebRtcLiveSharePayload payload) {
    if (_startScheduled) return;
    _startScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_start(payload));
    });
  }

  Future<void> _start(WebRtcLiveSharePayload payload) async {
    final user = ref.read(resolvedUserProfileProvider);
    final request = WebRtcStartRequest(
      companyId: payload.device.companyId,
      productId: payload.device.productId,
      license: payload.device.license,
      userId: user?.userId ?? _webRtcShareFallbackUserId,
      camId: payload.device.camId,
      streamId: payload.device.streamId,
      audio: true,
      timeoutMs: 10000,
      mode: webRtcModeRelay,
    );
    _lastRequest = request;
    final startedAt = DateTime.now();
    await _notifier.start(
      baseUrl: ref.read(appConfigProvider).gatewayBaseUrl,
      request: request,
      deviceId: 'share:${payload.device.license}',
      // 观众不能回退 p2p 直连（会打扰设备），relay 失败直接提示。
      allowP2pFallback: false,
    );
    // 观众起会话（04-A §25 `viewer_join_result`；起流成功即视为会话已建）。
    _trackShare(
      AnalyticsEventKey.viewerJoinResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': true,
        'mode': webRtcModeRelay,
        'costMs': DateTime.now().difference(startedAt).inMilliseconds,
      },
    );
  }

  void _retry() {
    final payload = widget.payload;
    final request = _lastRequest;
    if (payload == null || request == null) return;
    unawaited(_start(payload));
  }

  void _goBack() {
    unawaited(Navigator.of(context).maybePop());
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.payload;
    final safeTop = MediaQuery.paddingOf(context).top;
    if (payload == null) {
      return CameraShareInvalidPage(
        message: _messages.relayShareInvalid,
        messages: _messages,
        onBack: _goBack,
      );
    }
    final session = ref.watch(
      deviceCameraLiveStateProvider(
        _scopeKey,
      ).select((s) => (s: s.playerState, error: s.error, active: s.active)),
    );
    final user = ref.watch(resolvedUserProfileProvider);
    if (user == null) {
      return CameraShareInvalidPage(
        message: _messages.relayShareNeedLogin,
        messages: _messages,
        onBack: _goBack,
        onLogin: () => Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/auth', (_) => false),
      );
    }
    _scheduleStart(payload);
    final connecting = _isConnecting(session.s);
    final playerIdFuture = ref.watch(
      deviceCameraLiveStateProvider(_scopeKey).select((s) => s.playerIdFuture),
    );
    final video = playerIdFuture == null
        ? const ColoredBox(
            color: Color(0xFF111827),
            child: Center(
              child: ComicIcon(
                LucideIcons.video,
                size: 30,
                color: Color(0x66827A73),
              ),
            ),
          )
        : WebRtcLiveView(
            key: ValueKey(playerIdFuture),
            playerIdFuture: playerIdFuture,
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
          );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: PetAppBackground()),
          Positioned(
            top: safeTop,
            right: 0,
            left: 0,
            height: PetSizes.pageHeaderHeight,
            child: _ViewerHeader(
              title: _messages.relayShareViewerTitle,
              onBack: _goBack,
            ),
          ),
          Positioned(
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: 0,
            left: 0,
            child: Column(
              children: [
                SizedBox(
                  height: 260,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      video,
                      if (connecting)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const MaoqiuButlerOrb(
                                key: ValueKey('share-live-loader-mascot'),
                                size: 84,
                                animationKeyPrefix: 'share-live-loader-mascot',
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _messages.relayConnecting,
                                style: const TextStyle(
                                  color: PetColors.onCoral,
                                  fontSize: PetTextSize.caption,
                                  height: PetTextHeight.title,
                                  fontWeight: PetTextWeight.medium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (session.s == WebRtcPlayerState.playing)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: _RelayChip(
                            label: ref
                                .watch(cameraMessagesProvider)
                                .shareViewTitle,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _buildStatusArea(session)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isConnecting(WebRtcPlayerState state) {
    return switch (state) {
      WebRtcPlayerState.idle ||
      WebRtcPlayerState.creatingSession ||
      WebRtcPlayerState.connectingMqtt ||
      WebRtcPlayerState.joining ||
      WebRtcPlayerState.waitingPeer ||
      WebRtcPlayerState.creatingOffer ||
      WebRtcPlayerState.connectingWebRtc ||
      WebRtcPlayerState.reconnecting => true,
      _ => false,
    };
  }

  Widget _buildStatusArea(
    ({WebRtcPlayerState s, String? error, bool active}) session,
  ) {
    final failed = session.s == WebRtcPlayerState.failed;
    final stopped = session.s == WebRtcPlayerState.stopped;
    if (failed || stopped) {
      final message = stopped
          ? _messages.relayLiveEnded
          : session.error ?? _messages.relayLiveEnded;
      return _ViewerStatusCard(
        icon: LucideIcons.videoOff,
        title: message,
        messages: _messages,
        onRetry: failed ? _retry : null,
        onBack: _goBack,
      );
    }
    return _ViewerStatusCard(
      icon: LucideIcons.eye,
      title: _messages.relayWatchingHint,
      messages: _messages,
    );
  }
}

/// 观众页头部：返回 + 标题。
final class _ViewerHeader extends StatelessWidget {
  const _ViewerHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 42,
            // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一口径），
            // 这里只保留点击与 42dp 版位。
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: const BackArrowIcon(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.pageTitle,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// relay 观看标识：提示当前为平台汇聚观看。
final class _RelayChip extends StatelessWidget {
  const _RelayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xB3111827),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.medium,
        ),
      ),
    );
  }
}

/// 观众页状态卡：加载/失败/结束/常规说明共用。
final class _ViewerStatusCard extends StatelessWidget {
  const _ViewerStatusCard({
    required this.icon,
    required this.title,
    required this.messages,
    this.onRetry,
    this.onBack,
  });

  final IconData icon;
  final String title;
  final DeviceMessageCatalog messages;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Center(
        child: Container(
          key: const ValueKey('share-viewer-status'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 8),
                blurRadius: 20,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ComicIcon(icon, size: 34, color: const Color(0xFF1978E4)),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF1F2937),
                  fontSize: PetTextSize.cardTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  key: const ValueKey('share-viewer-retry'),
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1978E4),
                    side: const BorderSide(color: Color(0xFFE8B9AC)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(messages.shareRetryLabel),
                ),
              ],
              if (onBack != null) ...[
                const SizedBox(height: 10),
                TextButton(
                  key: const ValueKey('share-viewer-back'),
                  onPressed: onBack,
                  child: Text(messages.shareBackLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
