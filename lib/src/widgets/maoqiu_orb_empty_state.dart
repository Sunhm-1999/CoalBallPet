import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'maoqiu_butler_orb.dart';

import '../theme/pet_typography.dart';

/// 毛小球空态：毛小球形象压顶 + 一句话（+ 可选第二行说明）。
///
/// 「历史问答」「萌宠擂台 · 开奖榜单」等页面共用同一套版式（AGENTS §56：同构空态
/// 只写一份）：毛小球 84 + 14 间距 + 主文案（13 / 正文黑 `PetColors.text` 居中，
/// 可按页用 [MaoqiuOrbEmptyState.messageFontSize] 放大）+ 可选说明行（12 /
/// textTertiary）。
///
/// 2026-11-11 用户口径（逐字）：「颜色不对吧，应该是黑色的呀，统一这种毛小球的
/// 形象下面的提示文案的颜色」——主文案颜色由原来的次级灰绿
/// （`PetColors.textSecondary`）统一成正文黑 `PetColors.text`，所有毛球空态
/// （快乐时光背景音乐 / 我的相册 / 喂食记录 / 问答历史等）一处生效。
/// 需要更重的标题版式（如知识问答首屏）走各自的空态组件。
class MaoqiuOrbEmptyState extends StatelessWidget {
  const MaoqiuOrbEmptyState({
    required this.message,
    this.hint = '',
    this.orbSize = 84,
    this.messageWeight = PetTextWeight.regular,
    this.messageFontSize = 13,
    this.padding = const EdgeInsets.fromLTRB(24, 0, 24, 32),
    this.keyPrefix = 'maoqiu-empty',
    super.key,
  });

  /// 主文案：毛小球下方那一句结论。
  final String message;

  /// 可选第二行（更弱的补充说明）；为空时整行不渲染。
  final String hint;

  /// 毛小球尺寸。
  final double orbSize;

  /// 主文案字重；缺省 `w400`＝既有口径（历史问答 / 擂台开奖 / 我的相册等
  /// 调用方一律不变）。
  ///
  /// 需要**重一档**的结论句按 §59 参数化，不整份复制也不改动其它调用方：
  /// 例：项圈围栏「还没有已保存的安全围栏」（用户口径 2026-10-14 要加粗）。
  final FontWeight messageWeight;

  /// 主文案字号；缺省 13＝既有口径。
  ///
  /// 需要**更大**的结论句同样按 §59 参数化，例：「我的资产」空态（用户口径
  /// 2026-10-21：「还没有已使用权益的提示文案太小了」）。
  final double messageFontSize;

  /// 生成 `ValueKey` 的前缀，如 `knowledge-qa-history` / `pet-contest-result`。
  final String keyPrefix;

  /// 外层留白；缺省 `fromLTRB(24, 0, 24, 32)`＝既有口径（页面级空态自带左右边距
  /// 与底部呼吸）。
  ///
  /// 放进**已经带内边距的卡片**里时传 [EdgeInsets.zero]，避免与卡片内边距叠加成
  /// 上薄下厚（例：动作学习「严选合作学校」卡，用户口径 2026-10-27）。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MaoqiuButlerOrb(size: orbSize),
            const SizedBox(height: 14),
            Text(
              message,
              key: ValueKey('$keyPrefix-empty-title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: PetColors.text,
                fontSize: messageFontSize,
                height: PetTextHeight.title,
                fontWeight: messageWeight,
              ),
            ),
            if (hint.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                hint,
                key: ValueKey('$keyPrefix-empty-hint'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.textTertiary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
