// 宠物头像统一出口。
//
// 收敛「宠物头像 = 服务端签名 `avatarUrl`（加载中 / 失败 / 无头像时用宠物图
// 兜底）」这一同构骨架，供所有「宠物头像 / 头像框」调用处复用（AGENTS §56–58）：
// 首页头部头像（`home-header-avatar-box`）、首页「快乐时光 · 待开启」卡的宠物
// 头像框等，都走这一份实现，不再各写一遍 fallback / loading 口径。
//
// - 取图口径：调用方给 `fit` / `alignment`（头部头像与待开启卡头像框均为
//   `BoxFit.cover` + `Alignment.center`），与首页头部头像逐字一致；
// - 占位口径：首帧到达前用宠物图（[asset]）占位，而不是通用加载动效——
//   于是头像框里**任何时刻看到的都是宠物头像**，不会先出现毛球占位图；
// - `imageKey` 挂在内部 `Image` 上（空 URL 时挂在兜底 `Image.asset` 上），
//   保持既有 key 挂载位置与元素复用行为；
// - `decodeWidth` 一一对应调用处原有的 `cacheWidth`（经 `ResizeImage` 解码，
//   宽高比由引擎保持，不拉伸不裁切）。

import 'package:flutter/widgets.dart';

import '../theme/pet_profile_completion_tokens.dart';
import 'pet_network_image.dart';
import 'pet_signed_url_image.dart';

class PetAvatarImage extends StatelessWidget {
  const PetAvatarImage({
    required this.asset,
    required this.imageKey,
    required this.fit,
    required this.alignment,
    required this.decodeWidth,
    this.networkUrl,
    super.key,
  });

  /// 宠物头像地址（服务端短期签名 URL）；空 / 纯空白时直接用 [asset]。
  final String? networkUrl;

  /// 头像未就绪、取图失败或没有头像时的宠物图（本地素材）。
  final String asset;

  final Key imageKey;
  final BoxFit fit;
  final Alignment alignment;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    return PetNetworkImage(
      url: networkUrl ?? '',
      // 服务端头像 URL 每次都带**不同的签名**（`q-sign-time` 是响应时刻）。不传稳定键
      // 时 Flutter 会把同一张图当成不同 URL：宠物清单每次刷新（含切换形象后的就地
      // 写回）都会把头像重新下载 + 解码一遍，头顶那枚头像就闪一下。去掉签名参数后的
      // 对象键才是「同一张图」的身份（与形象库缩略图同一个出口）。
      cacheIdentity: petStableMediaIdentity(networkUrl ?? ''),
      imageKey: imageKey,
      fit: fit,
      alignment: alignment,
      decodeWidth: decodeWidth,
      fallback: _petAsset(),
      // 加载中占位与兜底同一个展示盒，解码宽度一致：头像框里不会先出现
      // 通用加载动效，首帧到达前就是宠物头像本身。
      loadingFallback: _petAsset(withKey: false),
      keepFallbackUntilFirstFrame: true,
      gaplessPlayback: true,
    );
  }

  Widget _petAsset({bool withKey = true}) {
    return Image.asset(
      asset,
      key: withKey ? imageKey : null,
      fit: fit,
      alignment: alignment,
      cacheWidth: decodeWidth,
    );
  }
}

/// 「继续完善」里的品种头像兜底图。
///
/// 品种头像原图把头部放在上方、身体延伸到底部；直接塞进圆框会裁到耳朵。
/// 这里先缩小留出圆框边距，再把头部中心（约原图高度的 35%）下移到圆心，
/// 让猫 / 狗的头完整露出，同时只保留上方一小截身体。
class PetProfileCompletionAvatarImage extends StatelessWidget {
  const PetProfileCompletionAvatarImage({
    required this.asset,
    required this.imageKey,
    required this.decodeWidth,
    super.key,
  });

  final String asset;
  final Key imageKey;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    return FractionalTranslation(
      translation: const Offset(
        0,
        PetProfileCompletionVisuals.avatarHeadScale *
            (0.5 - PetProfileCompletionVisuals.avatarHeadAnchor),
      ),
      child: Transform.scale(
        scale: PetProfileCompletionVisuals.avatarHeadScale,
        child: Image.asset(
          asset,
          key: imageKey,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          cacheWidth: decodeWidth,
        ),
      ),
    );
  }
}
