import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 小号状态徽标（执行结论 / 同步状态）。
///
/// 喂食记录卡的「已跳过 / 失败 / 未知」与「今日吃播」计划行的执行状态共用同一
/// 几何：横向 [PetSpacing.s1] / 纵向 [PetSpacing.s1] / 2 内边距、[PetRadius.xs]
/// 圆角、[PetType.micro] 字号 + `height 1.2` + `w800`。颜色由调用方按语义传入，
/// 不在组件里猜状态。
class PetStatusChip extends StatelessWidget {
  const PetStatusChip({
    super.key,
    required this.label,
    required this.face,
    required this.ink,
  });

  final String label;
  final Color face;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1,
        vertical: PetSpacing.s1 / 2,
      ),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(PetRadius.xs),
      ),
      child: Text(
        label,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: ink,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}
