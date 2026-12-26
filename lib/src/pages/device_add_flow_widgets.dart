import '../theme/pet_tokens.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../widgets/back_arrow.dart';
import '../widgets/device_exit_board_dialog.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddHeader extends StatelessWidget {
  const DeviceAddHeader({
    required this.title,
    required this.onBack,
    this.dark = false,
    super.key,
  });

  final String title;
  final VoidCallback onBack;

  /// 深色画面档（相机预览之上）：**只影响标题字色**（暖白），返回键恒为全 App 统一的
  /// 奶白圆面 + 深墨细箭头（2026-10 用户口径「app所有的返回按钮都用这个」）。
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            key: const ValueKey('device-add-back'),
            behavior: HitTestBehavior.opaque,
            onTap: onBack,
            // 返回键**不随 [dark] 换材质**：全 App 只有这一套——奶白圆面 +
            // 深墨细箭头（2026-10 用户口径「app所有的返回按钮都用这个」）。
            // 压在深色相机画面上时这枚浅色圆面最清楚；[dark] 只决定**标题**字色。
            child: const SizedBox.square(dimension: 42, child: BackArrowIcon()),
          ),
        ),
        Text(
          title,
          key: const ValueKey('device-add-title'),
          textScaler: deviceAddTextScaler,
          style: TextStyle(
            color: dark ? const Color(0xFFF5F8FC) : const Color(0xFF111827),
            fontSize: PetTextSize.pageTitle,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

class DeviceAddPrimaryButton extends StatelessWidget {
  const DeviceAddPrimaryButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
    // 2026-10-15「所有自写珊瑚按钮都按新按钮规范做」）：几何沿用原值——四个调用点
    // 都把它放在 `height: 52` 的 `Positioned` 里（命名页那处用
    // `deviceAddNamingPrimaryButtonHeight`，同为 52），故可见高给 52dp、字号 16 /
    // 白字 w800；圆角并入规范的 [PetRadius.control]。原实现是裸 `GestureDetector`
    // （没有按压缩放），故 `feedback: none` 保留手感；`onTap == null`
    // （发送中 / 绑定中）不再自画珊瑚底，改走共享按钮的米白禁用口径。
    return PetPrimaryActionButton(
      key: ValueKey('device-add-primary-$label'),
      label: label,
      onTap: onTap,
      height: 52,
      fontSize: PetTextSize.bodyLarge / PetType.fixedScale,
      feedback: PetPressFeedback.none,
    );
  }
}

class DeviceAddExitConfirmationOverlay extends StatelessWidget {
  const DeviceAddExitConfirmationOverlay({
    required this.onCancel,
    required this.onConfirm,
    this.messages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// 退出确认弹窗文案目录，缺省为中文目录（与改造前逐字一致）；
  /// 调用点按需传入当前语言的 `deviceMessagesProvider`。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      key: const ValueKey('device-add-exit-confirmation'),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onCancel,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: const ColoredBox(color: Color(0x57372B26)),
              ),
            ),
          ),
          Center(
            child: DeviceExitBoardDialog(
              key: const ValueKey('device-add-exit-dialog'),
              title: messages.deviceAddExitTitle,
              hint: messages.deviceAddExitHint,
              cancelLabel: messages.deviceAddContinueLabel,
              confirmLabel: messages.deviceAddExitConfirmLabel,
              cancelKey: const ValueKey('device-add-exit-cancel'),
              confirmKey: const ValueKey('device-add-exit-confirm'),
              onCancel: onCancel,
              onConfirm: onConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
