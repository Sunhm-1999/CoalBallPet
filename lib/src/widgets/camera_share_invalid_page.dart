// §56/§58 共享组件：摄像机直播分享页与卡回看分享页的「分享链接无效 / 未登录」
// 提示页，原先两处各有一份逐字相同的私有实现（`_InvalidSharePage`），收敛到此处
// （改一处即影响两个分享入口）。视觉/布局/文案/语义逐字不变。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_action_button.dart';
import 'pet_pressable.dart';
import 'pet_app_background.dart';

import '../theme/pet_typography.dart';

/// 分享链接无效 / 未登录提示页（两个分享入口共用）。
final class CameraShareInvalidPage extends StatelessWidget {
  const CameraShareInvalidPage({
    super.key,
    required this.message,
    required this.messages,
    required this.onBack,
    this.onLogin,
  });

  final String message;
  final DeviceMessageCatalog messages;
  final VoidCallback onBack;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: PetAppBackground()),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ComicIcon(
                    LucideIcons.unlink,
                    size: 44,
                    color: Color(0xFF1978E4),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF1F2937),
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
                  // 用户口径 2026-10-15）：几何沿用原语义——原 M3 `FilledButton`
                  // 在居中列里按内容宽收缩（可见高 40、触控区 48），这里并入按钮规范
                  // 的 [PetSizes.controlMedium] 48dp 与 [PetRadius.control] 圆角；
                  // 外面这层 `Row`（min）给面片无界主轴，保持「按内容宽收缩」不变通栏。
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PetPrimaryActionButton(
                        label: onLogin == null
                            ? messages.shareBackLabel
                            : messages.shareLoginLabel,
                        onTap: onLogin ?? onBack,
                        height: PetSizes.controlMedium,
                        fontSize: PetTextSize.button,
                        feedback: PetPressFeedback.none,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
