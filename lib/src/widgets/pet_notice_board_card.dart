import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_flat_button.dart';

/// 告示牌贴纸提示卡：一只/两只萌宠探出「白色告示牌」，标题、正文与按钮都落在牌面里。
///
/// 2026-11-20 用户口径（附素材）：「点相册弹出的那条提示框那么丑，改为使用这一个提示
/// 卡片，然后对应的标题，文案和按钮要在合适的位置，合适的大小」——当前用于
/// `showPetAlbumPermissionGuide`（相册权限被拒的说明弹窗）。
///
/// 素材 [PetAssets.petNoticeBoardCard] 是 640×693 的透明 PNG（原始 1254×1254，
/// 按 alpha 包围盒裁掉四周空白）。白板实测位置：x 0.06–0.94 / y 0.30–0.94；
/// 内容区收在 0.12–0.88 / 0.33–0.94，避开四个圆角。
class PetNoticeBoardCard extends StatelessWidget {
  const PetNoticeBoardCard({
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    super.key,
  });

  final String title;
  final String message;
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// 卡片宽度（dp）：280——2026-11-20 用户口径「卡片有点大」，从 320 收到这一档，
  /// 360dp 窄屏上仍留 40dp 边距、牌面里的正文也能放下两行。
  static const double cardWidth = 280;

  /// 素材宽高比（高 / 宽）：640×693。
  static const double cardAspect = 693 / 640;

  @override
  Widget build(BuildContext context) {
    const height = cardWidth * cardAspect;
    return Center(
      child: SizedBox(
        width: cardWidth,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                PetAssets.petNoticeBoardCard,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                cacheWidth: (cardWidth * 3).round(),
                excludeFromSemantics: true,
              ),
            ),
            Positioned(
              left: cardWidth * 0.12,
              right: cardWidth * 0.12,
              // 2026-11-20 用户口径：「取消和去开启的按钮下面的空白太多了」→「不够」——
              // 内容区底部贴到牌面下沿上一圈白边（0.10），并改成**贴底对齐**
              //（`end`）：整组文案与按钮跟着往下坐，不再在内容区里上下居中留空。
              top: height * 0.36,
              bottom: height * 0.10,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  // 2026-11-20 用户口径（逐字）：「下面的小文案距离上面的标题和下面按钮
                  // 的间距要一样」——标题与正文、正文与按钮**同一条 24dp 间距**；这一组
                  // 是贴底排的，间距取 24 时标题落点与之前调好的位置几乎不变（总高 48
                  // vs 原来的 33+16=49）。
                  const SizedBox(height: 24),
                  Flexible(
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // 等分可用宽度：卡片收窄后按钮跟着缩，不再用写死的 104。
                      Expanded(
                        child: PetFlatButton(
                          key: const ValueKey('pet-notice-card-cancel'),
                          label: cancelLabel,
                          tone: PetFlatButtonTone.secondary,
                          height: PetSizes.controlSmall,
                          fontSize: PetTextSize.label,
                          onTap: onCancel,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PetFlatButton(
                          key: const ValueKey('pet-notice-card-confirm'),
                          label: confirmLabel,
                          height: PetSizes.controlSmall,
                          fontSize: PetTextSize.label,
                          onTap: onConfirm,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
