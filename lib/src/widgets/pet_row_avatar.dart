import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_avatar_image.dart';

/// 「宠物列表行」里的头像：与毛球小屋「切换宠物」弹窗里的那枚**同一套视觉**
/// （48dp 方块、白 3dp 描边、极淡落影、圆角 16），缺头像时回落爪印。
///
/// 2026-11-24 用户口径（逐字）：「换宠物的弹窗里面的每一条宠物数据卡片的大小和
/// 里面的内容的大小要和切换宠物的保持一致」——之前各弹层自己写了一个带 2dp 边、
/// `Clip.antiAlias` 的圆角块，裁切后可见画面比切换宠物那枚小一圈；这里统一成一份，
/// 尺寸差异只走 [size]。
class PetRowAvatar extends StatelessWidget {
  const PetRowAvatar({
    required this.size,
    this.asset,
    this.networkUrl,
    this.imageKey,
    this.paw = false,
    super.key,
  });

  final double size;

  /// 兜底素材（服务端头像为空时用）。
  final String? asset;

  /// 服务端头像地址。
  final String? networkUrl;

  final Key? imageKey;

  /// true = 不显示头像，画一枚爪印（通用 / 未知宠物）。
  final bool paw;

  @override
  Widget build(BuildContext context) {
    final radius = size * (16 / 48);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: PetColors.surface, width: size * (3 / 48)),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x130F172A),
              offset: Offset(0, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius * (13 / 16)),
          child: paw
              ? ColoredBox(
                  color: PetColors.peach,
                  child: Center(
                    child: ComicIcon(
                      LucideIcons.pawPrint,
                      size: size * 0.5,
                      color: PetColors.coralDeep,
                    ),
                  ),
                )
              : PetAvatarImage(
                  imageKey:
                      imageKey ?? ValueKey<String>('pet-row-avatar-$size'),
                  asset: asset ?? PetAssets.petSamoyed,
                  networkUrl: networkUrl,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  decodeWidth: (size * 2).round(),
                ),
        ),
      ),
    );
  }
}
