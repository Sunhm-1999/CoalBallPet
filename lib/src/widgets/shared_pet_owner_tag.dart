import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 「××分享的宠物」这枚**分享来源小标**：青灰、12dp、w700，挂在宠物名右侧。
///
/// 为什么单独成组件（AGENTS §57/§58）：这句话出现在两处弹层——毛球小屋的「切换宠物」
/// 与「能不能吃」的「换宠物」。2026-10-20 用户口径：「能不能吃里面的换宠物弹窗里面的由谁
/// 分享的这种样式跟切换宠物弹窗里面的不一样，特别是颜色，统一跟切换宠物一样的：
/// xxx分享的宠物」——两处原先一处是名字右侧的独立小标（青灰）、一处拼进了副标题
/// （普通灰），现在把「样式」收到这一份：颜色 [PetColors.sharedPetTag]、字号
/// [PetType.caption]、w700、单行省略，调用方只给文案。
class SharedPetOwnerTag extends StatelessWidget {
  const SharedPetOwnerTag({required this.text, super.key});

  /// 完整文案，如「小明分享的宠物」（由各页文案目录给出，组件不拼字符串）。
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.sharedPetTag,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}
