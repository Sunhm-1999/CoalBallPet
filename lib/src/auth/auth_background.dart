import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 进入 App 的欢迎 / 登录注册页背景：铺满全屏的淡紫渐变图。
///
/// 欢迎页、登录表单页与启动判断期间的留白共用这一层，不再使用照片轮播或浅蓝渐变。
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AuthCleanStyle.backdropBase,
      child: Image.asset(
        PetAssets.authBackground,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
  }
}
