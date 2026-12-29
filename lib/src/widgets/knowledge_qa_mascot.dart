import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 养宠问答的 AI 形象：戴博士帽、眼镜并抱着笔记本电脑的黑猫。
///
/// 透明底素材已按 alpha 包围盒裁切并保留少量透明留白；首页入口卡与问答页空态
/// 共用同一份实现。形象只作装饰，语义由所在卡片或页面文案承担。
class KnowledgeQaMascot extends StatelessWidget {
  const KnowledgeQaMascot({this.size = 88, super.key});

  /// 撑满父级给出的空间；更高 / 更窄的容器里仍按素材比例等比完整显示。
  const KnowledgeQaMascot.expand({super.key}) : size = null;

  /// 显示高度（dp）；为 null 时撑满父级约束。
  final double? size;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      PetAssets.knowledgeQaMascot,
      width: size,
      height: size,
      cacheWidth: size == null ? null : (size! * 4).round(),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    if (size == null) {
      return SizedBox.expand(child: image);
    }
    return image;
  }
}
