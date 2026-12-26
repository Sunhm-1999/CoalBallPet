import 'package:flutter/material.dart';

import '../pet_guide/pet_guide_models.dart';

/// 章节插画不可用时的**兜底块**：该章配色的竖向渐变（不留白块、不留破图）。
///
/// 入口页的 56dp 小图与章节页的 96dp 头图共用这一份——两页各自只负责外面那层底座
/// （尺寸不同），兜底画法必须一致，否则素材缺失时两页读起来像两套设计。
class PetGuideSectionFallback extends StatelessWidget {
  const PetGuideSectionFallback({required this.accent, super.key});

  final PetGuideAccent accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accent.start, accent.end],
        ),
      ),
    );
  }
}
