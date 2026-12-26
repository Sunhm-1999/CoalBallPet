import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../webrtc/webrtc_playback_models.dart';
import '../webrtc/webrtc_playback_view.dart';
import '../webrtc/webrtc_live_models.dart'
    show WebRtcRelayErrorKind, classifyWebRtcRelayError;
import '../webrtc/webrtc_share_models.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/camera_share_invalid_page.dart';
import '../widgets/pet_app_background.dart';
import 'camera_playback_controller_notifier.dart';
import 'camera_record_controller_notifier.dart';

import '../theme/pet_typography.dart';

const _webRtcPlaybackShareFallbackUserId = String.fromEnvironment(
  'WEBRTC_DEVICE_TOKEN_USER_ID',
  defaultValue: '15662166152',
);

/// 点播分享观看页：观众以自己的账号 `Mode="relay"` 起会话，只读跟随房主。
///
/// 控制权策略默认「仅房主可控」：观众页不暴露 pause/seek/stop，只展示
/// 回放状态与跟随提示；后续策略确认后再按需放开。
final class CameraPlaybackShareViewerPage extends ConsumerStatefulWidget {
  const CameraPlaybackShareViewerPage({super.key, this.payload});

  final WebRtcPlaybackSharePayload? payload;

  @override
  ConsumerState<CameraPlaybackShareViewerPage> createState() =>
      _CameraPlaybackShareViewerPageState();
}

final class _CameraPlaybackShareViewerPageState
    extends ConsumerState<CameraPlaybackShareViewerPage> {
  bool _startScheduled = false;
  late final CameraPlaybackControllerNotifier _notifier;

  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  CameraRecordArgs get _args {
    final device = widget.payload?.device;
    return (license: device?.license ?? '', cameraId: device?.camId ?? 0);
  }

  @override
  void initState() {
    super.initState();
    _notifier = ref.read(cameraPlaybackStateProvider(_args).notifier);
  }

  @override
  void dispose() {
    unawaited(_notifier.disposePlayer());
    super.dispose();
  }

  void _scheduleStart(WebRtcPlaybackSharePayload payload) {
    if (_startScheduled) return;
    _startScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_start(payload));
    });
  }

  Future<void> _start(WebRtcPlaybackSharePayload payload) async {
    final user = ref.read(resolvedUserProfileProvider);
    final request = WebRtcPlaybackStartRequest(
      companyId: payload.device.companyId,
      productId: payload.device.productId,
      license: payload.device.license,
      userId: user?.userId ?? _webRtcPlaybackShareFallbackUserId,
      camId: payload.device.camId,
      streamId: payload.device.streamId,
      audio: true,
      timeoutMs: 10000,
      mode: webRtcPlaybackModeRelay,
    );
    await _notifier.connect(
      baseUrl: ref.read(appConfigProvider).gatewayBaseUrl,
      request: request,
    );
    // 起播目标暂存：WebRTC 就绪后由控制器自动冲刷（Action=start）。
    await _notifier.startPlayback(startUtcMs: payload.startUtcMs ?? 0);
  }

  void _retry() {
    final payload = widget.payload;
    if (payload == null) return;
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
    final state = ref.watch(
      cameraPlaybackStateProvider(_args).select(
        (s) =>
            (phase: s.phase, error: s.error, playerIdFuture: s.playerIdFuture),
      ),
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
    final connecting =
        state.phase == CameraPlaybackPhase.connecting ||
        state.phase == CameraPlaybackPhase.idle;
    final playerIdFuture = state.playerIdFuture;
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
        : WebRtcPlaybackView(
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
            child: _ShareHeader(
              title: _messages.relayPlaybackShareViewerTitle,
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
                                key: ValueKey('share-playback-loader-mascot'),
                                size: 84,
                                animationKeyPrefix:
                                    'share-playback-loader-mascot',
                              ),
                              const SizedBox(height: 10),
                              Text(
                                ref
                                    .watch(cameraMessagesProvider)
                                    .shareConnectingPlaybackLabel,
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
                    ],
                  ),
                ),
                Expanded(child: _buildStatusArea(state)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusArea(
    ({CameraPlaybackPhase phase, String? error, Future<int>? playerIdFuture})
    state,
  ) {
    final failed = state.phase == CameraPlaybackPhase.failed;
    final ended =
        state.phase == CameraPlaybackPhase.ended ||
        state.phase == CameraPlaybackPhase.stopped;
    if (failed || ended) {
      final kind = classifyWebRtcRelayError(message: state.error);
      final message = switch (kind) {
        WebRtcRelayErrorKind.upgrade => _messages.relayServiceUnavailable,
        WebRtcRelayErrorKind.full => _messages.relayViewerFull,
        _ =>
          ended ? _messages.relayPlaybackEnded : _messages.relayPlaybackEnded,
      };
      return _ShareStatusCard(
        icon: LucideIcons.videoOff,
        title: message,
        messages: _messages,
        onRetry: failed ? _retry : null,
        onBack: _goBack,
      );
    }
    return _ShareStatusCard(
      icon: LucideIcons.signpost,
      title: _messages.relayFollowingHost,
      messages: _messages,
    );
  }
}

final class _ShareHeader extends StatelessWidget {
  const _ShareHeader({required this.title, required this.onBack});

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

final class _ShareStatusCard extends StatelessWidget {
  const _ShareStatusCard({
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
          key: const ValueKey('share-playback-status'),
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
                  key: const ValueKey('share-playback-retry'),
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
                  key: const ValueKey('share-playback-back'),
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
