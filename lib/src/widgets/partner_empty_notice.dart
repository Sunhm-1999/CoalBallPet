import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 「暂无合作门店 / 暂无合作学校」这类**空名单提示块**（AGENTS §56 / §57）。
///
/// 原本只在护理详情「严选合作门店」卡里（2026-10-08 用户口径：把「暂无合作门店」那行字
/// 改成浅桃底、桃色描边的独立提示块）；动作学习「严选合作学校」卡要的是同一块东西，
/// 于是收敛成这一份唯一实现，两处只传图标与两条文案。
///
/// 骨架（两处完全一致，颜色 / 圆角 / 描边 / 内边距 / 字重都取自同一份 token）：
/// 浅桃底 [PetColors.surfaceMuted] + 桃色描边 [PetColors.peach] 圆角块 =
/// 左侧桃底圆形图标（珊瑚色）+ 粗体标题 + 一行说明。
class PartnerEmptyNotice extends StatelessWidget {
  const PartnerEmptyNotice({
    required this.icon,
    required this.title,
    required this.hint,
    this.panelKey,
    super.key,
  });

  /// 左侧圆形底上的图标（门店 = storefront，学校 = 学位帽）。
  final IconData icon;

  /// 粗体标题（「暂无合作门店」/「暂无合作学校」）。
  final String title;

  /// 标题下那行说明（定位进度 / 排序口径 / 门店来源…）。
  final String hint;

  /// 落在内层色块上的 key。
  ///
  /// 两处调用方各自沿用历史 key（`pet-care-partner-stores-empty` /
  /// `pet-learning-nearby-schools-empty`），既有断言继续按 `Container` 取尺寸与描边，
  /// 因此 key 挂在内层色块上、不挂在这个 Widget 上。
  final Key? panelKey;

  /// 圆底直径与图标边长：沿用 2026-10-08 护理页那版实测值（36dp 圆底 + 20dp 图标），
  /// 收敛时不改像素。
  static const _discSize = 36.0;
  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: panelKey,
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.peach),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: _discSize,
            height: _discSize,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: PetColors.peach,
              shape: BoxShape.circle,
            ),
            child: ComicIcon(icon, size: _iconSize, color: PetColors.coral),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  hint,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
