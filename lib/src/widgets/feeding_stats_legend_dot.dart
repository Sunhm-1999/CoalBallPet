// 喂养统计里的图例小圆点（喂食记录页概览卡 +「喂养统计」页共用）。
//
// 2026-11-19 两处统计 UI 先后出现同一结构（色点 + 一行灰字），按 §56/§58 收敛为
// 这一份实现；差异只有字号（概览卡 12dp、统计页图例 11dp）与文案，用参数表达。

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';

class FeedingStatsLegendDot extends StatelessWidget {
  const FeedingStatsLegendDot({
    super.key,
    required this.face,
    required this.label,
    this.fontSize = PetTextSize.caption,
    this.ink = PetColors.textWarmMuted,
  });

  /// 圆点颜色（数据序列色）。
  final Color face;

  final String label;

  /// 文案字号：概览卡用 [PetTextSize.caption]，统计页图例用 11。
  final double fontSize;

  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: face, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
          style: TextStyle(
            color: ink,
            fontSize: fontSize,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.medium,
          ),
        ),
      ],
    );
  }
}
