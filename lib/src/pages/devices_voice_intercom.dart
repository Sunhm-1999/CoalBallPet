import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

final class VoiceIntercomState {
  const VoiceIntercomState({
    this.mode = 'live',
    this.live = false,
    this.style = '毛小球',
    this.magicPlaying = false,
  });

  final String mode;
  final bool live;
  final String style;
  final bool magicPlaying;

  VoiceIntercomState copyWith({
    String? mode,
    bool? live,
    String? style,
    bool? magicPlaying,
  }) {
    return VoiceIntercomState(
      mode: mode ?? this.mode,
      live: live ?? this.live,
      style: style ?? this.style,
      magicPlaying: magicPlaying ?? this.magicPlaying,
    );
  }
}

final class VoiceIntercomControllerNotifier
    extends Notifier<VoiceIntercomState> {
  @override
  VoiceIntercomState build() => const VoiceIntercomState();

  void selectMode(String mode) {
    state = state.copyWith(mode: mode, live: false);
  }

  void setLive(bool value) {
    state = state.copyWith(live: value);
  }

  void selectStyle(String style) {
    state = state.copyWith(style: style);
  }

  void setMagicPlaying(bool value) {
    state = state.copyWith(magicPlaying: value);
  }
}

final voiceIntercomStateProvider = NotifierProvider.autoDispose
    .family<VoiceIntercomControllerNotifier, VoiceIntercomState, Object>(
      (_) => VoiceIntercomControllerNotifier(),
    );

/// 语音互动二级页（相机/项圈共用）：实时语音传声 + 毛球魔音播放。
class VoiceIntercomPage extends ConsumerStatefulWidget {
  const VoiceIntercomPage({
    super.key,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
  });

  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;

  @override
  ConsumerState<VoiceIntercomPage> createState() => _VoiceIntercomPageState();
}

class _VoiceIntercomPageState extends ConsumerState<VoiceIntercomPage> {
  final Object _scopeKey = Object();
  Timer? _timer;
  late final TextEditingController _magicTextController;

  @override
  void initState() {
    super.initState();
    _magicTextController = TextEditingController(
      text: ref.read(deviceMessagesProvider).voiceMagicDefaultText,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _magicTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(voiceIntercomStateProvider(_scopeKey));
    final notifier = ref.read(voiceIntercomStateProvider(_scopeKey).notifier);
    final messages = ref.watch(deviceMessagesProvider);
    return DeviceFeatureModalShell(
      safeBottom: widget.safeBottom,
      onClose: widget.onClose,
      title: messages.voiceIntercomTitle,
      child: Column(
        children: [
          _FeedDeviceRow(
            type: DeviceKind.feeder,
            voice: true,
            messages: messages,
          ),
          const SizedBox(height: 16),
          Container(
            height: 50,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1ECE8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: DeviceSegmentButton(
                    label: messages.voiceLiveTabLabel,
                    selected: state.mode == 'live',
                    onTap: () => notifier.selectMode('live'),
                  ),
                ),
                Expanded(
                  child: DeviceSegmentButton(
                    label: messages.voiceMagicTabLabel,
                    selected: state.mode == 'magic',
                    onTap: () => notifier.selectMode('magic'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (state.mode == 'live') ...[
            Text(
              messages.voiceLiveHint,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () {
                final next = !state.live;
                notifier.setLive(next);
                widget.onNotice(
                  next
                      ? messages.voiceLiveOnNotice
                      : messages.voiceLiveOffNotice,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 106,
                height: 106,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFAAA7F), Color(0xFFEA7253)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(
                        0xFF4397F7,
                      ).withValues(alpha: state.live ? 0.2 : 0.1),
                      spreadRadius: state.live ? 22 : 12,
                    ),
                    const BoxShadow(
                      color: Color(0x38C15735),
                      offset: Offset(0, 12),
                      blurRadius: 26,
                    ),
                  ],
                ),
                child: const CustomPaint(painter: _MicrophonePainter()),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              state.live
                  ? messages.voiceLivePlayingHint
                  : messages.voiceLiveIdleHint,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
              ),
            ),
            if (state.live) ...[
              const SizedBox(height: 7),
              _OnlineLabel(label: messages.voiceFeederPlayingLabel),
            ],
          ] else ...[
            Text(
              messages.voiceMagicHint,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final style in const ['毛小球', '奶萌', '搞怪']) ...[
                  if (style != '毛小球') const SizedBox(width: 8),
                  Expanded(
                    child: DeviceChoiceButton(
                      // 音色名是值，展示按语言取。
                      label: messages.voiceStyleLabel(style),
                      selected: state.style == style,
                      onTap: () => notifier.selectStyle(style),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            DeviceFeatureTextField(
              controller: _magicTextController,
              label: messages.voiceMagicContentLabel,
            ),
            DeviceFeaturePrimaryButton(
              label: state.magicPlaying
                  ? messages.voiceMagicGeneratingLabel
                  : messages.voiceMagicPlayLabel,
              onTap: state.magicPlaying
                  ? null
                  : () {
                      if (_magicTextController.text.trim().isEmpty) {
                        widget.onNotice(messages.voiceMagicEmptyNotice);
                        return;
                      }
                      notifier.setMagicPlaying(true);
                      _timer?.cancel();
                      _timer = Timer(const Duration(milliseconds: 1400), () {
                        if (!mounted) return;
                        ref
                            .read(
                              voiceIntercomStateProvider(_scopeKey).notifier,
                            )
                            .setMagicPlaying(false);
                        widget.onNotice(messages.voiceMagicPlayedNotice);
                      });
                    },
            ),
            const SizedBox(height: 8),
            Text(
              state.magicPlaying
                  ? messages.voiceMagicPlayingStatus(
                      state.style,
                      _magicTextController.text,
                    )
                  : messages.voiceMagicCurrentStyle(state.style),
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeedDeviceRow extends StatelessWidget {
  const _FeedDeviceRow({
    required this.type,
    this.voice = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceKind type;
  final bool voice;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFEEF0F4)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F7FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: CustomPaint(painter: DeviceProductPainter(type)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  voice
                      ? messages.voiceFeederSpeakerLabel
                      : type.displayName(messages.language),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  voice
                      ? messages.voiceFeederSpeakerStatus
                      : type == DeviceKind.water
                      ? messages.voiceWaterDeviceStatus
                      : messages.voiceFeederDeviceStatus,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF8E7C73),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.single,
                  ),
                ),
              ],
            ),
          ),
          Text(
            voice ? messages.voiceAvailableLabel : messages.voiceOnlineLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF16A34A),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlineLabel extends StatelessWidget {
  const _OnlineLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFF66A277),
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(dimension: 7),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: Color(0xFF66A277),
            fontSize: PetTextSize.micro,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

class _MicrophonePainter extends CustomPainter {
  const _MicrophonePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = size.center(Offset.zero);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center - const Offset(0, 2),
          width: 15,
          height: 25,
        ),
        const Radius.circular(8),
      ),
      paint,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: center + const Offset(0, 8),
        width: 28,
        height: 24,
      ),
      0.15,
      2.84,
      false,
      paint,
    );
    canvas.drawLine(
      center + const Offset(0, 20),
      center + const Offset(0, 30),
      paint,
    );
    canvas.drawLine(
      center + const Offset(-8, 30),
      center + const Offset(8, 30),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _MicrophonePainter oldDelegate) => false;
}
