import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 全 App 唯一的**「毛球」图标**（虚拟货币那一枚）：彩色绒毛毛线球素材。
///
/// 用户口径 2026-10-16（附素材图）：「将 app 里面所有的毛球图标换成这个，删除旧的」——
/// 原来那枚自绘的 `FurballCoinPainter`（圆底 + 明暗槽 + 四根彩色线）与它的两个兼容别名
/// `YarnPainter`（`profile_painters.dart`）、`YarnBallPainter`（`new_user_home_header.dart`）
/// **整块删除**，全 App 改走这一份素材（首页余额胶囊、我的页毛球统计、签到、福利中心、
/// 毛球明细、任务奖励条、注册礼飞入动画等原本的调用点全部替换）。
///
/// 为什么包成 widget 而不是保留 painter 接口：素材是位图，`CustomPainter` 得自己管
/// `ui.Image` 的异步加载与重绘通知；包一层 [Image.asset] 交给 Flutter 的图片缓存即可，
/// 调用点只要把 `CustomPaint(painter: …)` 换成 `FurballIcon()`，
/// 尺寸仍由外层原有的 `SizedBox` 决定。
class FurballIcon extends StatelessWidget {
  const FurballIcon({this.size, super.key});

  /// 显式边长；为空时铺满父约束（调用点通常已经包在 `SizedBox` 里）。
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      PetAssets.furballIcon,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      // 图标只作装饰：读屏读的是它旁边那串数字或文案，不必再报一次图片。
      excludeFromSemantics: true,
    );
  }
}
