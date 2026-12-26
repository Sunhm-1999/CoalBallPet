import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_network_image.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 「附近门店 / 周边宠物学校」列表行共用的骨架（AGENTS §56/§57）。
///
/// 两处列表的行内容同构：门店图 + 门店名 + 一行补充信息 + 地址 + 右侧箭头，
/// 骨架与视觉只写这一份，差异用构造参数表达：
/// - 护理页「附近门店」的补充信息是距离一行（`meta` 传一个 Text）；
/// - 动作学习页「周边宠物学校」换成「离你最近 / 评分 / 距离」胶囊（`meta` 传一排胶囊）。
///
/// 文案不进本组件（§27）：门店名、地址、评分与距离都由调用方按各自文案目录组装。
class NearbyStoreRow extends StatelessWidget {
  const NearbyStoreRow({
    required this.name,
    required this.address,
    required this.photos,
    required this.semanticLabel,
    required this.onTap,
    this.meta,
    super.key,
  });

  /// 门店展示名（含分店，如「极宠家 · 天元西路店」）。
  final String name;

  /// 完整地址。
  final String address;

  /// 门店相册原图；空列表用门店图标占位。
  final List<String> photos;

  /// 读屏时读出的门店信息（门店名 · 地址）。
  final String semanticLabel;

  /// 名称下方那行补充信息（距离 / 评分胶囊…）；为空时只显示名称与地址。
  final Widget? meta;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.sm,
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(PetSpacing.s3),
        decoration: BoxDecoration(
          color: PetColors.surfaceMuted,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Row(
          children: [
            NearbyStoreThumb(photos: photos),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  ?meta,
                  const SizedBox(height: PetSpacing.s1),
                  Text(
                    address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            const ComicIcon(
              LucideIcons.chevronRight,
              color: PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 门店行的门店图：有高德门店图就展示首图，没有则回退门店图标占位。
///
/// 两种状态都是同一个 56dp 方框，整列行高不因有没有图而变化（AGENTS §22）；
/// 解码宽度只固定一个维度，宽高比由引擎保持（§25）。
class NearbyStoreThumb extends StatelessWidget {
  const NearbyStoreThumb({required this.photos, super.key});

  static const _size = 56.0;

  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    // 固定盒必须包在 PetNetworkImage 外面：占位是 errorBuilder/loadingBuilder 的子节点，
    // 不会继承 Image 的 width/height，不包就会在「加载中/失败」时缩成图标大小（§22）。
    return SizedBox(
      width: _size,
      height: _size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.sm),
        child: PetNetworkImage(
          url: photos.isEmpty ? '' : photos.first,
          decodeWidth: (_size * 2).round(),
          width: _size,
          height: _size,
          fallback: const _NearbyStoreThumbFallback(),
          loadingFallback: const _NearbyStoreThumbFallback(),
        ),
      ),
    );
  }
}

/// 门店图缺失/加载中的占位（与有图时同尺寸）。
class _NearbyStoreThumbFallback extends StatelessWidget {
  const _NearbyStoreThumbFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: PetColors.surface,
      alignment: Alignment.center,
      child: const ComicIcon(
        LucideIcons.store,
        color: PetColors.success,
        size: 22,
      ),
    );
  }
}
