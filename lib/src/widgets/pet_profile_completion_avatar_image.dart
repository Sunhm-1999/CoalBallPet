import 'package:flutter/widgets.dart';

import '../theme/pet_profile_completion_tokens.dart';

/// 「继续完善」里的品种头像兜底图。
///
/// 品种头像原图把头部放在上方、身体延伸到底部；直接塞进圆框会裁到耳朵。
/// 这里先缩小留出圆框边距，再把头部中心（约原图高度的 27%）下移到圆心，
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
