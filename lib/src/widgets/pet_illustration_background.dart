import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 全 App 统一页面底：中性浅灰纯色画布。
///
/// 2026-12-23 起改为「清白」主题：不再绘制草坪插画、极光光斑或背景模糊。
/// 背景由主题 token 统一给色，页面只负责内容；旧调用方保留类名和参数，
/// 迁移期不用逐个改调用点。
class PetIllustrationBackground extends StatelessWidget {
  const PetIllustrationBackground({
    super.key,
    this.paintBaseWhileLoading = true,
  });

  /// 历史参数，保留给既有调用方；纯色底没有加载态。
  final bool paintBaseWhileLoading;

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(color: PetColors.canvas);
  }
}
