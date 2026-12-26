import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 首页满铺照片卡上的**角标**（如「一起长大」照护卡左上角的「任务中心」）。
///
/// 位置上它是**由调用方摆放的浮层**：照护卡按用户口径 2026-10-14 把它压在照片**左上角**
/// （原来那颗逐帧白胶囊下线后让出的位置，见 `HomeCareEntryCard._badgeLayer`）。
///
/// 口径（用户 2026-11-07 第四轮：「任务中心增加胶囊背景，具体的任务描述不要背景」）：
/// - **底衬胶囊挂回来**：半透暖黑玻璃片 [PetColors.homeCareBadgePillSurface] + 一圈发丝白边
///   [PetColors.homeCareBadgePillBorder]、圆角取 [PetRadius.round]，**柔影仍然不加**
///   （底盘已经把字托起来了，再加落影就是两层保护）；
/// - **可读性由胶囊独家负责**：上一轮为「裸字」加的**照片上沿渐隐蒙层随之撤掉**
///   （`HomeCareEntryCard` 里不再有 `home-care-entry-top-scrim`）——同一件事不做两层，
///   照片顶部也不再被无谓压暗。实测六帧最差 4.60:1（医院帧——角标背后是最亮的窗光），
///   既高于大字档 3:1，也高于小字档 4.5:1；
/// - 文字回到 [PetColors.homeCarePhotoInk]（纯白 100%）：80% 那档是给裸字用的，
///   有底盘之后白字不必再让，层级改由**字号**（16 vs 底部那行 14）与**有没有底盘**来说；
/// - 字号 **16（[PetType.body]）、字重 w700**、字距 0.5 均不变（第三轮的专业结论）。
///
/// 几何：[height] 28；胶囊**外框**左缘由调用方给（`HomeCareEntryCard._badgeLeftInset` =
/// 引导带左内缩 18dp），文字在胶囊里再让 [PetSpacing.s3]（12dp）——于是卡面左侧是一条
/// 竖直的内容栏：**角标的胶囊外框**与**底部那句任务描述的文字**同落在 18dp 上，
/// 与 2026-11-05 那条「同一条竖线」对齐口径一致（胶囊是这一栏里的一个块，块边对齐栏边）。
///
/// 角标是**纯展示件**：不带红点、不带数字、不带进度（那是任务卡的语言），
/// 是否出现由调用方按业务状态决定；高低与宽度只由 [label] 决定，卡面其余几何
/// 一行不动。
class HomeEntryBadge extends StatelessWidget {
  const HomeEntryBadge({required this.label, this.semanticLabel, super.key});

  /// 角标上的短标签（如「任务中心」）。
  final String label;

  /// 无障碍读出的完整含义；不给时读 [label] 本身。
  final String? semanticLabel;

  /// 角标**胶囊**的高度。
  ///
  /// 用户口径 2026-11-07 第三轮：字号由 20 收到 16（[PetType.body]），高度由 36 收到 26；
  /// 同日第四轮底衬胶囊挂回来后，高度回到 **28**——16 号字 × 行高 1.2 ≈ 19dp，上下各留
  /// 约 4.5dp 的竖向内距，胶囊才不像「把字裹紧了」。它同时决定这一层浮层占多高、文字落在
  /// 照片上沿往下多少（`_badgeTopInset` + 高度之半），卡上其余几何不必跟着动。
  ///
  /// 这个高度是**整颗的几何**（胶囊就是它，圆角取半高即 [PetRadius.round] 的整圆端）。
  static const double height = 28;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // 角标不是按钮：它是「这张卡是干什么的」的标注，读出来即可，不给 button 语义。
      label: semanticLabel ?? label,
      child: SizedBox(
        key: const ValueKey('home-entry-badge'),
        // 高度由这一层定死（胶囊随之为整高），宽度按内容收缩。
        height: height,
        child: Container(
          // 横向内距 [PetSpacing.s3]：文字与白边之间的气口。它同时是「胶囊外框落在 18dp、
          // 文字落在 30dp」的那段差——**栏边对齐**（见类注释），不是文字对文字。
          padding: const EdgeInsets.symmetric(horizontal: _paddingX),
          decoration: BoxDecoration(
            color: PetColors.homeCareBadgePillSurface,
            border: Border.all(color: PetColors.homeCareBadgePillBorder),
            borderRadius: BorderRadius.circular(PetRadius.round),
          ),
          child: Center(
            child: Text(
              label,
              key: const ValueKey('home-entry-badge-label'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              // 压在照片上的角标与卡面其余层同口径：字号不随系统字体缩放（几何固定），
              // 因此窄屏大字号下也不会把角标撑破。
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                // 有底盘之后白字不必再让：纯白 + 胶囊底，实测六帧最差 4.60:1。
                color: PetColors.homeCarePhotoInk,
                fontSize: PetTextSize.body,
                letterSpacing: _letterSpacing,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
                // 不加柔影：底盘已经把这行字托起来了（见类注释）。
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 胶囊的横向内距：文字与那圈发丝白边之间的气口。
///
/// 历史沿革：7.5 → [PetSpacing.s3]（12，用户口径 2026-11-07 上一轮）；面片下线那两轮它
/// 曾整条下线（那时光剩一行字），用户口径 2026-11-07 第四轮胶囊挂回来后按原值恢复——
/// 「任务中心」四个字按 16 号约 64dp，加 2×12 内距 = 88dp 胶囊；320dp 窄屏卡宽 280dp，
/// 左内缩 18dp 之后右边还余约 174dp，宽度不是本层的约束。
const double _paddingX = PetSpacing.s3;

/// 字距 0.5：设计稿 1dp，当年按窄屏收了一档（每个字省 0.5dp，四个字省 1.5dp）。
///
/// 用户口径 2026-11-07 前两轮放大字号时**一字未动**；第三轮字号收到 16 之后它继续留着
/// ——16 号这一档把字距拉开一点，读起来才像**标注**而不是小标题（英文口径同一条理由）。
const double _letterSpacing = 0.5;
