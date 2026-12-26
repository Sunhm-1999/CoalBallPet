import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_avatar_frame.dart';
import 'pet_network_image.dart';

/// 底部导航那枚**跟随选中的宠物头像**（36dp 圆角方框 + 抛光定向光边）。
///
/// 收敛背景（AGENTS §56/§58）：一级底栏（`PetBottomNavBar`）与设备详情底栏
/// （`DeviceDetailMenu`，项圈详情页的固定 tab 栏）用的是**同一枚**头像——尺寸 /
/// 边光 / 网络头像回落与解码口径只有这一份实现。原先它是 `pet_bottom_nav.dart` 里的
/// 私有 `_PairAvatar`；第二个使用方出现后按「同构结构先收敛再谈第二处」上移到本文件。
///
/// [keyPrefix] 让两条底栏各自持有不重名的 `ValueKey`
/// （`<prefix>-photo` / `-frame` / `-background` / `-image`）：这两条栏有可能同时存在于
/// 同一棵 widget 树里（设备详情层盖在主 Tab 外壳之上），同名 key 会让 `find.byKey`
/// 一次命中两枚。
class NavPetAvatar extends StatelessWidget {
  const NavPetAvatar({
    this.petImage = PetAssets.petSamoyed,
    this.networkUrl,
    this.highlighted = true,
    this.keyPrefix = 'home-nav-pet',
    super.key,
  });

  /// 网络头像缺失 / 加载中 / 解码失败时的本地素材。
  final String petImage;

  /// 服务端头像地址；为空时直接用 [petImage]。
  final String? networkUrl;

  /// 是否点亮边光：选中「宠物那一项」时为 1，停在别的项时收暗一档（0.62）。
  /// 项圈详情底栏没有「宠物项」，两处调用都传 `true`。
  final bool highlighted;

  /// 内部 `ValueKey` 前缀（见类文档）。
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final url = networkUrl?.trim();
    return SizedBox(
      key: ValueKey<String>('$keyPrefix-photo'),
      width: 36,
      height: 36,
      child: PetAvatarFrame(
        key: ValueKey<String>('$keyPrefix-frame'),
        // 与顶栏同一档材质（2026-10-13 第四轮：**抛光定向光边**）：环带仍是那条
        // 蜜金→珊瑚品牌渐变并向外溢出 1dp，**图位仍是 32**；外沿改成两段定向光
        // （顶部靠右向左渐隐 + 左侧上段向下渐隐），其余边只留极弱暗边。
        style: PetAvatarFrameStyle.polished,
        size: 36,
        radius: 12,
        inset: 2,
        imageRadius: 9,
        // 不传 tint（这一档的外发光是品牌色），边光随选中点亮 / 收暗。
        edgeLight: highlighted ? 1 : 0.62,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              key: ValueKey<String>('$keyPrefix-background'),
              color: PetColors.onCoral,
            ),
            PetNetworkImage(
              url: url ?? '',
              imageKey: ValueKey<String>('$keyPrefix-image'),
              fallback: Image.asset(
                petImage,
                key: ValueKey<String>('$keyPrefix-image'),
                fit: BoxFit.cover,
                cacheWidth: 108,
              ),
              // 加载中占位：与上面的 fallback 及 decodeWidth 同口径（108）。
              // 原先未指定 cacheWidth，会为 32dp 的头像白解一次原图
              // （pet-samoyed.png 509×1100≈2.1MB / pet-cat.jpg 700×980≈2.6MB）。
              loadingFallback: Image.asset(
                petImage,
                fit: BoxFit.cover,
                cacheWidth: 108,
              ),
              keepFallbackUntilFirstFrame: true,
              decodeWidth: 108,
              gaplessPlayback: true,
            ),
          ],
        ),
      ),
    );
  }
}
