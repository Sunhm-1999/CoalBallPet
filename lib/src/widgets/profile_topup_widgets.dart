import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_pressable.dart';
import 'profile_painters.dart';

import '../theme/pet_typography.dart';

/// 增购毛球页脚只排一行支付按钮（微信支付+支付宝并排）时的高度（逻辑像素，不含底部安全区）。
// 高度跟着金额字号走：金额按套餐卡口径放大到 22 后，左边那列变高，
// 132 会把页脚 Column 撑出「bottom overflowed」（用户 2026-09-23）。
const double profileTopUpFooterHeight = 152;

/// 增购毛球页脚在 Apple 模式（非 iOS 同时展示钱包渠道）下的高度（逻辑像素，不含底部安全区）：
/// 第一行微信支付+支付宝并排，第二行追加 App Store 直付按钮；
/// 使用该常量的页面需同时把 ProfileUtilityPage.footerHeight 传成同一值。
const double profileTopUpFooterDualHeight = 206;

/// 支付渠道按钮（微信 / 支付宝 / App Store）：底栏、卡片窄栏与「增购毛球」页脚共用。
///
/// **点击动效**（用户口径 2026-11-02）：按下时按钮**往下压**（`PetPressable` 的
/// `subtle`：缩到 0.985 + 下沉 4.5% 高度），**没有** Material `FilledButton` 那层
/// 「点一下白闪」的 overlay。原来用的是 `FilledButton`，`splashColor`/`highlightColor`
/// 虽被主题关掉，但 M3 的 `overlayColor`（`Colors.white` 10%）仍然会在按下时压在
/// 绿/蓝色面上——就是用户看到的「点一下白色闪一下」。
///
/// [pending] 标记「这一枚正在下单」：置灰的**只有它**（用户口径 2026-11-02——改造前
/// 由调用方传一个全局 `submitting`，一次点击会让同排的所有渠道一起变成禁用底色，
/// 读起来像「两个按钮同时被点了」）。禁用/在飞态由 [onTap] 为 null + [pending]
/// 一起表达，不依赖 `FilledButton` 的 `onPressed == null`。
class ProfileTopUpPaymentButton extends StatelessWidget {
  const ProfileTopUpPaymentButton({
    required this.label,
    required this.color,
    required this.method,
    required this.onTap,
    this.pending = false,
    super.key,
  });

  final String label;
  final Color color;
  final String method;
  final VoidCallback? onTap;

  /// 该渠道正在下单（只影响观感，见类注释）。
  final bool pending;

  /// 可见高度与圆角：与改造前的 `FilledButton` 逐值一致（46 / 13）。
  static const double height = 46;
  static const double radius = 13;

  @override
  Widget build(BuildContext context) {
    return PetPaymentButtonFace(
      label: label,
      color: color,
      pending: pending,
      disabled: onTap == null,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 19,
        child: CustomPaint(
          painter: method == 'wechat'
              ? const WechatPayPainter()
              : method == 'alipay'
              ? const AlipayPayPainter()
              : const ApplePayPainter(),
        ),
      ),
    );
  }
}

/// 支付按钮的**共用按钮面**：微信 / 支付宝 / App Store 三枚渠道按钮共用同一份
/// 几何、材质与点击动效（AGENTS §56/§58：同一结构只留一份实现）。
///
/// 职责：
/// - **几何**：46 高 / 圆角 13 / 横向内边距 6 —— 与改造前的 `FilledButton` 逐值一致；
/// - **材质**：渠道路由 [color] 给定的实色平底（各渠道的品牌色不收敛）；
/// - **点击动效**：`PetPressable`（默认 `subtle`）的「往下压」，**不用** M3 overlay；
/// - **禁用观感**：`disabled` 或 [pending] 时整块压到 45% 不透明度（原来的禁用底色来自
///   `FilledButton` 的 `onPressed == null`，换成自绘后这一个态由这里给出）；
/// - **在飞观感**：`pending` 时把渠道图标换成 14dp 转圈（占同一个 19dp 图标位，
///   几何不变）——光靠变淡用户读不出「正在支付中」。
class PetPaymentButtonFace extends StatelessWidget {
  const PetPaymentButtonFace({
    required this.label,
    required this.color,
    required this.child,
    required this.onTap,
    this.pending = false,
    this.disabled = false,
    this.height = ProfileTopUpPaymentButton.height,
    this.radius = ProfileTopUpPaymentButton.radius,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 6),
    this.iconGap = 5,
    super.key,
  });

  /// 按钮文案。
  final String label;

  /// 实色平底（渠道品牌色）。
  final Color color;

  /// 渠道图标（`pending` 时被转圈替换）。
  final Widget child;

  /// 点击回调；为 null 表示不可点（禁用 / 在飞期间被拦）。
  final VoidCallback? onTap;

  /// 正在下单（转圈 + 变淡）。
  final bool pending;

  /// 禁用（不转圈，只变淡）。
  final bool disabled;

  final double height;
  final double radius;

  /// 面片左右内边距与图标-文案间距。
  ///
  /// 2026-10-27 用户口径：「铲屎官中心，选择套餐页面底部的微信支付，微信支付文案都没
  /// 显示完整」——会员中心页脚把微信 / 支付宝两枚**各占一半宽**并排，单枚只有约
  /// 84dp：12 + 图标 18 + 5 + 「微信支付」48 = 83dp，正好卡在截断临界点上。这里把
  /// 这两项开放给调用方，会员中心传更紧的一档（4 / 4）就能放下四个字；
  /// 默认值保持原样，充值页等其它调用点逐像素不变。
  final EdgeInsetsGeometry contentPadding;
  final double iconGap;

  @override
  Widget build(BuildContext context) {
    // 在飞的那一枚用转圈表达「进行中」，底面不再压淡（压淡了转圈也跟着糊）；
    // 变淡只留给「不可点」的禁用态。
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: height,
      child: PetPressable(
        onTap: onTap,
        borderRadius: radius,
        semanticLabel: label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: AnimatedOpacity(
            opacity: disabled ? 0.45 : 1,
            duration: reduceMotion ? Duration.zero : PetMotion.instant,
            curve: Curves.easeOut,
            child: Padding(
              padding: contentPadding,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (pending)
                    const SizedBox.square(
                      dimension: 19,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: PetColors.onCoral,
                          ),
                        ),
                      ),
                    )
                  else
                    child,
                  SizedBox(width: iconGap),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
