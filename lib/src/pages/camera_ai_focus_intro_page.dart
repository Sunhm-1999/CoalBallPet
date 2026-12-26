// 毛球摄像机「自定义关注」介绍页（未开通全能 AI 时）。
//
// 对应 xiaohe 的 AllRoundAiCustomFocusIntroScreen：卖点文案 + 介绍卡 +
// 底部升级按钮 → 全能 AI 购买落地页。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_footer_safe_area.dart';
import 'camera_ai_common.dart';
import 'camera_ai_upgrade_page.dart';
import 'devices_common.dart';
import 'dart:async';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class CameraAiFocusIntroPage extends ConsumerWidget {
  const CameraAiFocusIntroPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(cameraMessagesProvider);
    return CameraAiPageScaffold(
      // 底部「升级开通」条是页面最底一行，底部安全区交由它自己补。
      bodyOwnsBottomInset: true,
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.customFocusTitle,
            backLabel: messages.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 32),
              children: [
                Text(
                  messages.focusIntroTitle,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  messages.focusIntroSubtitle,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.title,
                  ),
                ),
                const SizedBox(height: 22),
                _IntroIllustration(messages: messages),
                const SizedBox(height: 14),
                Text(
                  messages.focusIntroDisclaimer,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.caption,
                  ),
                ),
              ],
            ),
          ),
          _BottomUpgradeBar(
            label: messages.upgradeAiServiceLabel,
            onTap: () {
              unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CameraAiUpgradePage(
                      license: license,
                      deviceId: deviceId,
                      deviceName: deviceName,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _IntroIllustration extends StatelessWidget {
  const _IntroIllustration({required this.messages});

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          const ComicIcon(
            LucideIcons.slidersHorizontal,
            size: 54,
            color: Color(0xFF1978E4),
          ),
          const SizedBox(height: 16),
          Text(
            messages.focusIntroCardBody,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.cardTitle,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          _ExampleChips(examples: messages.focusExampleTags),
        ],
      ),
    );
  }
}

class _ExampleChips extends StatelessWidget {
  const _ExampleChips({required this.examples});

  final List<String> examples;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final example in examples)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F8FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              example,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1978E4),
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}

class _BottomUpgradeBar extends StatelessWidget {
  const _BottomUpgradeBar({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 安全区折进**底色面之内**的内距，近白面铺到屏幕底（见 `CameraAiPageScaffold`）。
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        14 + petFooterSafeBottom(context),
      ),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: CameraAiPrimaryButton(label: label, onTap: onTap),
    );
  }
}
