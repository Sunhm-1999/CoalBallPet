import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_butler_orb.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddPhoneQrPanel extends StatelessWidget {
  const DeviceAddPhoneQrPanel({
    required this.data,
    required this.remainingSeconds,
    required this.expired,
    required this.loading,
    required this.onRefresh,
    this.messages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  /// 二维码内容：Wi-Fi 设备是带 Wi-Fi 参数与安装地区的配网协议串
  /// （`v=1&n=…&p=…&i=…&c=…&z=…`），4G 设备是绑定码本身。
  ///
  /// 由流程 Notifier 算好（`DeviceAddFlowState.phoneQrPayload`），页面不自行拼串。
  final String? data;

  final int remainingSeconds;
  final bool expired;
  final bool loading;
  final VoidCallback onRefresh;

  /// 二维码配网面板文案目录，缺省为中文目录（与改造前逐字一致）；
  /// 调用点按需传入当前语言的 `deviceMessagesProvider`。
  final DeviceMessageCatalog messages;

  String get _countdownLabel {
    if (expired) return messages.addPhoneQrExpiredRefreshHint;
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    final prefix = messages.addPhoneQrCountdownPrefix;
    return '$prefix'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('device-add-phone-qr-panel'),
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 42,
          height: 118,
          child: Center(child: MaoqiuButlerOrb(size: 96)),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 164,
          child: Text(
            messages.addPhoneQrDistanceHint,
            maxLines: 2,
            textAlign: TextAlign.center,
            textScaler: deviceAddTextScaler,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 210,
          height: 244,
          child: Center(
            child: SizedBox(
              key: const ValueKey('device-add-phone-qr'),
              width: 244,
              height: 244,
              child: _qrContent(),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 462,
          child: Center(
            child: Text(
              _countdownLabel,
              key: const ValueKey('device-add-phone-qr-countdown'),
              textScaler: deviceAddTextScaler,
              style: TextStyle(
                color: expired ? PetColors.text : const Color(0xFF4B5563),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 694,
          child: Center(
            child: GestureDetector(
              key: const ValueKey('device-add-phone-qr-refresh'),
              behavior: HitTestBehavior.opaque,
              onTap: loading ? null : onRefresh,
              child: SizedBox(
                height: 44,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 15,
                      height: 15,
                      child: CustomPaint(painter: DeviceAddRefreshPainter()),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      messages.addPhoneQrRefreshLabel,
                      textScaler: deviceAddTextScaler,
                      style: const TextStyle(
                        color: PetColors.coralDeep,
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _qrContent() {
    if (loading) {
      return const DeviceAddPhoneQrFrame(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: PetColors.coralDeep,
          ),
        ),
      );
    }
    final data = this.data;
    if (data == null || expired) {
      return DeviceAddPhoneQrFrame(
        child: Text(
          expired
              ? messages.addPhoneQrExpiredLabel
              : messages.addPhoneQrFailedLabel,
          textScaler: deviceAddTextScaler,
          style: const TextStyle(
            color: PetColors.textWarmMuted,
            fontSize: PetTextSize.body,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      );
    }
    return DeviceAddPhoneQrFrame(
      child: QrImageView(
        key: const ValueKey('device-add-phone-qr-image'),
        data: data,
        version: QrVersions.auto,
        size: 216,
        backgroundColor: Colors.white,
        errorStateBuilder: (context, error) =>
            Text(messages.addPhoneQrFailedLabel),
      ),
    );
  }
}

class DeviceAddPhoneQrFrame extends StatelessWidget {
  const DeviceAddPhoneQrFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}
