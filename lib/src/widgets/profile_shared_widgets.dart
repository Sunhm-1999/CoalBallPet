import 'package:flutter/material.dart';

import '../theme/pet_typography.dart';
import 'pet_footer_safe_area.dart';

class ProfileTextScaleScope extends StatelessWidget {
  const ProfileTextScaleScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final platformTextScaler = MediaQueryData.fromView(
      View.of(context),
    ).textScaler;
    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: platformTextScaler),
      child: child,
    );
  }
}

class ProfileConfirmActionButton extends StatelessWidget {
  const ProfileConfirmActionButton({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    super.key,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          height: 45,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: foregroundColor,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    );
  }
}

class BottomActionFooter extends StatelessWidget {
  const BottomActionFooter({
    required this.safeBottom,
    required this.child,
    this.height = 84,
    this.borderRadius,
    super.key,
  });

  final double safeBottom;
  final Widget child;

  /// 底部模块的**基准高度**（不含 [safeBottom]）。
  ///
  /// 默认 84 = 上 14 + 主按钮 50 + 下 20，即最初「只放一颗主行动按钮」时的几何；
  /// 注销账号页要在按钮下面再带一行协议勾选，由该页传入更高的值（用户口径 2026-10-15）。
  final double height;

  /// 底部模块的圆角；**非空时只圆上面两角，并去掉上边缘那条灰线**。
  ///
  /// 默认 null = 原来那套「直角 + 上边缘 0xFFE5E7EB 分隔线」，其余调用方逐像素不变
  /// （用户口径 2026-10-15：注销账号页底部模块要圆角、且不要上边缘灰线）。
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius;
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）：页脚高度与下内距同时用
    // 折算后的值，按钮仍在手势区之外，但下面不再多出一整段白色。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      key: const ValueKey('profile-fixed-footer'),
      height: height + footerSafeBottom,
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + footerSafeBottom),
      decoration: BoxDecoration(
        color: const Color(0xF7FFFFFF),
        borderRadius: radius,
        // 圆角与「只上边缘的 Border」不能共存（BoxDecoration 会断言），
        // 所以给圆角时这条灰线一并去掉。
        border: radius == null
            ? const Border(top: BorderSide(color: Color(0xFFE5E7EB)))
            : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0F172A),
            offset: Offset(0, -8),
            blurRadius: 20,
          ),
        ],
      ),
      child: child,
    );
  }
}
