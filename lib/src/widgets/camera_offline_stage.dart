import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'maoqiu_butler_orb.dart';

import '../theme/pet_typography.dart';

/// §56/§58 共享组件：摄像机视频区「设备离线」视觉。
///
/// 实时画面（`camera_live_page.dart`）与卡回看（`camera_card_review_page.dart`）
/// 两处结构完全同构——毛小球形象 + 主文案 +（可选）副文案的居中纵列，
/// 仅文案与动画 key 不同，因此收敛为这一份实现。
///
/// 视觉口径（与卡回看既有实现一致，不新造样式）：
/// - 底色与播放器骨架同色 `0xFF111827`，**不透明**——离线时不允许底层
///   播放器的错误文案/黑帧透出；
/// - 主文案白色 16/w700，副文案白 70%（`0xB3FFFFFF`）12，间距 12 / 6。
///
/// 2026-11-16 用户口径：播放器空态主文案（本组件「暂无回看」、云回看占位
/// 「需要开通云回看」）必须**同一个字体和字号**——主文案因此改用
/// [PetType.bodyLarge]（16），不再写裸 16；云回看占位
/// （`camera_card_review_page.dart` 的 `_CloudUpsellHint`）跟同一档。
///
/// 2026-10-30 用户口径（设备离线态）：「删除设备离线文案下面的小文案」——副文案
/// 因此改为可选，不传时这一行连同它上面的 6dp 间距一起不渲染。
class CameraOfflineStage extends StatelessWidget {
  const CameraOfflineStage({
    super.key,
    required this.title,
    this.subtitle,
    required this.animationKeyPrefix,
    this.mascotSize = 72,
    this.textScaler,
  });

  /// 主文案（设备离线）。
  final String title;

  /// 副文案（该页面场景下的补充说明）；为空 / 不传时不渲染这一行。
  final String? subtitle;

  /// 毛小球动画 key 前缀，保证同一页面多处动画不互相复用状态。
  final String animationKeyPrefix;

  final double mascotSize;

  /// 设备页族统一传 `deviceTextScaler`（不缩放），与既有口径一致。
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) {
    final subtitleText = (subtitle ?? '').trim();
    return ColoredBox(
      color: const Color(0xFF111827),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          MaoqiuButlerOrb(
            size: mascotSize,
            animationKeyPrefix: animationKeyPrefix,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 2,
            textAlign: TextAlign.center,
            textScaler: textScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          if (subtitleText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitleText,
              textAlign: TextAlign.center,
              textScaler: textScaler,
              style: const TextStyle(
                color: Color(0xB3FFFFFF),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
