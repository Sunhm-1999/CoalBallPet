// 建档页「基础资料」卡右上角那枚**宠物头像缩略图**：用户拍 / 选、并用来识别品种的
// 那张照片（`Image.memory`；没有照片时用当前品种头像兜底）。
//
// 收敛来源（AGENTS §56–§58）：两条建档流程的「基础资料」卡都要在标题右侧挂同一枚
// 头像——新用户建档（`pages/new_user_pet_creation_flow.dart`）与「我的」建档
// （`pages/profile_pet_creation_flow.dart`）——所以在写入第二处之前把它做成共享组件，
// 框体几何、圆角、白边、落影与解码宽度只有这一份定义（token 见
// `PetCreateAvatarStyle`），改一处两条流程同步。
//
// 版式沿革：这枚头像原来挂在立绘卡**左下角**（`_HeroPhoto`，66dp），用户口径
// 2026-10-13 随立绘卡左上角的标签 + 标题一起下线；用户口径 2026-11-06「创建宠物时候
// 的那个头像也没了，头像放在下面的基础资料里」——不回到立绘卡，改挂**基础资料卡标题
// 右侧**，展示盒按「基础资料」这一档收到 52dp（仍是圆角方 + 白相框边 + 暖影的口径）。
//
// 本组件**刻意不订阅 Riverpod**（与 `PetCreateHero` 同一条理由：会被裸 `MaterialApp`
// 的既有测试与出图 harness 直接构造），照片字节与读屏文案都由调用方给进来。

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

class PetPhotoAvatar extends StatelessWidget {
  const PetPhotoAvatar({
    this.photoBytes,
    required this.placeholderAsset,
    this.semanticLabel,
    super.key,
  });

  /// 用户拍 / 选的那张照片（识别所用的原图）；为空时画 [placeholderAsset]。
  final Uint8List? photoBytes;

  /// 没有用户照片时的品种头像占位图，由调用方按当前品种解析。
  final String placeholderAsset;

  /// 读屏语义（「已识别的宠物头像」）；不传时退化成纯装饰件。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final photoBytes = this.photoBytes;
    final label = semanticLabel;
    final box = Container(
      key: const ValueKey('pet-create-avatar'),
      width: PetCreateAvatarStyle.size,
      height: PetCreateAvatarStyle.size,
      decoration: BoxDecoration(
        color: PetCreateAvatarStyle.surface,
        border: Border.all(
          color: PetCreateAvatarStyle.border,
          width: PetCreateAvatarStyle.borderWidth,
        ),
        borderRadius: BorderRadius.circular(PetCreateAvatarStyle.radius),
        boxShadow: const [
          BoxShadow(
            color: PetCreateAvatarStyle.shadow,
            offset: Offset(0, 8),
            blurRadius: 17,
          ),
        ],
      ),
      // 照片按 `cover` 铺满内框：识别用的原图长短边不定，`cover` 是唯一不留白边的口径。
      // `gaplessPlayback` 保留上一帧，重拍 / 换照片时不会先闪一帧空框。
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          PetCreateAvatarStyle.radius - PetCreateAvatarStyle.borderWidth,
        ),
        child: photoBytes == null
            ? Image.asset(
                placeholderAsset,
                key: const ValueKey('pet-create-avatar-fallback'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: PetCreateAvatarStyle.decodeWidth,
              )
            : Image.memory(
                photoBytes,
                key: const ValueKey('pet-create-avatar-photo'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: PetCreateAvatarStyle.decodeWidth,
                gaplessPlayback: true,
              ),
      ),
    );
    if (label == null) return box;
    return Semantics(image: true, label: label, child: box);
  }
}
