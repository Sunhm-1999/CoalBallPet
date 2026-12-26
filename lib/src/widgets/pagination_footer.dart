import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 分页列表页脚（「加载更多」这一处的唯一实现）。
///
/// 三态：
/// - [loading]：与页面首屏同源的珊瑚小转圈，高度与文案态一致（不跳版）；
/// - 未加载完：[label]（如「加载更多」）可点，作为触底自动加载之外的显式入口；
/// - 上一页失败：调用方把 [label] 换成重试文案（如「加载更多失败，点击重试」）。
///
/// 触底自动加载（`extentAfter < 200` 的滚动监听）留在各页面自己挂：
/// 列表滚动宿主不同（`ListView` / `SingleChildScrollView`），无法在本组件内统一。
class PaginationFooter extends StatelessWidget {
  const PaginationFooter({
    required this.loading,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  /// 页脚可见高度（= 触控区最小高度，见 AGENTS §22）。
  static const double height = 44;

  final bool loading;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(
        height: height,
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: PetColors.coral,
            ),
          ),
        ),
      );
    }
    return PetPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: SizedBox(
        height: height,
        child: Center(
          child: Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ),
      ),
    );
  }
}
