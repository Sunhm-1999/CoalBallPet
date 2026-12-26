import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'comic_icon.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 支付页底部的「我已阅读并同意《…》」协议行（铲屎官中心套餐页 / 毛球增购页共用）。
///
/// 勾选口径：选中态**只体现在勾选框本身**（实心方框 + 珊瑚色），不给整行
/// （含文字）铺底色 —— 此前两处都跟着勾选给整行铺了浅红底（`0xFFFFF0EA`），
/// 看上去像「文字也被选中了」（用户口径 2026-09-21）。
class PaymentAgreementRow extends StatelessWidget {
  const PaymentAgreementRow({
    required this.agreed,
    required this.onAgreed,
    required this.onTerms,
    required this.rowKey,
    required this.termsKey,
    this.height = 34,
    super.key,
  });

  /// 是否已勾选。
  final bool agreed;

  /// 点击勾选区域（含「我已阅读并同意」文案）的回调，入参是取反后的新值。
  final ValueChanged<bool> onAgreed;

  /// 点击《煤球宠物会员协议》的回调。
  final VoidCallback onTerms;

  /// 勾选行的 key：两处页面各自沿用原有 key，既有用例仍能定位。
  final Key rowKey;

  /// 协议链接的 key，同上。
  final Key termsKey;

  /// 勾选行高度（套餐页 34 / 毛球增购页 32）：沿用各自既有取值，不顺手改版式。
  final double height;

  @override
  Widget build(BuildContext context) {
    // 2026-11-23 用户口径（逐字）：「为啥煤球宠物会员协议和左边的文案离那么远，没有接
    // 在一起」——原来这里是「勾选区（自带左右各 8 内衬）+ 链接按钮（自带左右各 6 内衬）」
    // 两段拼出来的，两句之间凭空叠出 14dp，读起来像两个不相干的控件。现在：勾选区只留
    // 左侧 8dp、链接按钮的横向内衬收成 0，于是「我已阅读并同意」与
    // 「《煤球宠物会员协议》」首尾相接，整行读作一句话（中文本来就不带空格）。
    // 点击语义未变：点勾选区切换勾选、点协议名进协议页。
    return Row(
      children: [
        PetPressable(
          key: rowKey,
          onTap: () => onAgreed(!agreed),
          semanticLabel: agreed ? '已同意会员协议' : '同意会员协议',
          borderRadius: 10,
          child: Container(
            height: height,
            // 2026-11-23 用户口径（逐字）：「底部的我已阅读那一行，包括勾选按钮要左对齐」
            // ——勾选区左侧原来留 8dp 内衬，勾选框比上方的金额 / 按钮整体右缩 8dp；
            // 现在左侧内衬归 0，勾选框与页脚内容左缘严格对齐（右侧仍不留内衬，
            // 保持「我已阅读并同意」与《协议》首尾相接）。
            padding: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ComicIcon(
                  agreed ? LucideIcons.squareCheck : LucideIcons.square,
                  size: 20,
                  color: agreed
                      ? const Color(0xFFD46D4F)
                      : const Color(0xFFA08E86),
                ),
                const SizedBox(width: 4),
                const Text(
                  '我已阅读并同意',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: Color(0xFF4F433D),
                    fontSize: PetTextSize.caption,
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(
          key: termsKey,
          onPressed: onTerms,
          style: TextButton.styleFrom(
            // 横向内衬收成 0：链接文字顶端就接在「同意」后面（原来左右各 6 会让它
            // 再往右缩 6dp，与勾选区那 8dp 叠成 14dp 的缝）。
            padding: EdgeInsets.zero,
            // 最小宽度交给文字本身：原来写死的 44 在窄屏上会把链接往右推。
            minimumSize: Size(0, height),
          ),
          child: const Text(
            '《煤球宠物会员协议》',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Color(0xFFB2694A),
              fontSize: PetTextSize.caption,
            ),
          ),
        ),
      ],
    );
  }
}
