import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'agreement_link_text.dart';
import 'comic_icon.dart';
import 'furball_toast.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 支付条上的**服务协议勾选行**（专属形象付费面使用；AGENTS §56/§58）。
///
/// 骨架：方框勾选框（勾选 = 珊瑚实心）+ 一行协议文案，整行按 44dp 触控高度铺开、
/// 读屏标签随勾选态切换。差异只有 [label] / [semanticLabel] / [rowKey] 三个参数。
///
/// **可选链接**（[linkText] + [onLinkTap]，2026-11-28 用户口径「协议点不开」）：两项都
/// 给了、且 [linkText] 确实在 [label] 里出现时，那一小段渲染成**行内可点链接**
/// （珊瑚色 + 下划线 + 提一档字重），点它回调 [onLinkTap]、**不切换勾选**；行内其余部分
/// 仍然切换勾选。行内富文本与链接识别器的生命周期收敛在
/// `widgets/agreement_link_text.dart`（§58），这里只摆布局、给样式。
/// 不给这两项（默认）＝整行文案纯文本、整行可点。
///
/// ⚠ 与 `widgets/payment_agreement_row.dart` 的 [PaymentAgreementRow] **不是同一个组件**，
/// 不合并：那一份是**会员协议**专用的横向两段式（「我已阅读并同意」与「《煤球宠物会员协议》」
/// 各占一个固定宽度的控件），这一份是「单行富文本（整行省略）+ 整行可点」的骨架。
class PaymentServiceAgreementRow extends StatelessWidget {
  const PaymentServiceAgreementRow({
    required this.agreed,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    required this.rowKey,
    this.linkText,
    this.onLinkTap,
    super.key,
  });

  /// 是否已勾选。
  final bool agreed;

  /// 协议文案（如「阅读并同意《服务协议》」），由各 feature 的文案目录给（§27）。
  final String label;

  /// [label] 里要渲染成**链接**的那一段原文（如「《服务协议》」/「Service Agreement」）。
  ///
  /// 中英各一份，必须与 [label] 里逐字一致（找不到就退化成纯文本，不会画出半个链接）。
  final String? linkText;

  /// 点协议链接：打开协议页面。为空 = 不渲染链接。
  final VoidCallback? onLinkTap;

  /// 勾选框的读屏标签（勾选态 / 未勾选态各一句，同样由调用方的目录给）。
  final String semanticLabel;

  /// 整行点击：取反勾选态由调用方决定（保持各处原有写法，行为不变）。
  final VoidCallback onTap;

  /// 勾选行的 key（沿用各调用点原有 key，既有用例仍能定位）。
  final Key rowKey;

  /// 协议文案样式：与改动前逐字相同（链接段在这基础上提字重、加珊瑚色）。
  static const _labelStyle = TextStyle(
    color: PetColors.textSecondary,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.title,
  );

  /// 链接段样式。
  ///
  /// 2026-11-10 用户口径（逐字）：「底部的服务协议不要下划线」——链接段只保留珊瑚色
  /// 与加重字重，`decoration` / `decorationColor` 一并下线（点击区域与开协议行为不变）。
  static const _linkStyle = TextStyle(
    color: PetColors.coral,
    fontSize: PetTextSize.caption,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.heavy,
  );

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: rowKey,
      onTap: onTap,
      semanticLabel: semanticLabel,
      borderRadius: PetRadius.xs,
      // 可见几何只有一行文字，但整行按 44dp 触控高度铺开。
      child: SizedBox(
        height: PetSizes.touchTarget,
        child: Row(
          children: [
            ComicIcon(
              agreed ? LucideIcons.squareCheck : LucideIcons.square,
              size: 20,
              color: agreed ? PetColors.coral : PetColors.textTertiary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: AgreementLinkText(
                text: label,
                style: _labelStyle,
                linkStyle: _linkStyle,
                linkText: linkText,
                onLinkTap: onLinkTap,
                textScaler: PetType.fixedTextScaler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 未勾选协议就点渠道按钮：**先提示、不放行**（返回 false 时调用方必须直接返回）。
///
/// 这是「没勾选也能下单」这条漏洞的**唯一拦截实现**：渠道按钮的点击兜底、付费前置校验
/// 都不许在调用点再写一遍，
/// 也不许放松成透传。
bool requireServiceAgreement(
  BuildContext context, {
  required bool agreed,
  required String hint,
}) {
  if (agreed) return true;
  showFurballToast(context, message: hint);
  return false;
}
