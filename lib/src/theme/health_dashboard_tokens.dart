import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 健康概览（视频参考版）专用 token。
///
/// 旧 `health_report_tokens.dart` 仍在其他健康报告链路里使用；这套新组件
/// 单独开一份，避免把本次 UI 的取值混进原有报告主题。
abstract final class HealthDashboardColors {
  static const surface = PetColors.surface;
  static const border = PetColors.surfaceBorder;
  static List<BoxShadow> get homeCardShadowSoft => PetShadows.xs;
  static const actionText = PetColors.coralDeep;

  /// 健康页首屏的浅蓝画布（顶部淡蓝、向下收进中性底色）。
  static const pageBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[PetColors.peach, PetColors.canvas, PetColors.canvas],
    stops: <double>[0, 0.46, 1],
  );

  /// 健康指标分类色：只用于区分领域，不代表正常 / 关注 / 异常。
  static const move = PetColors.coral;
  static const distance = PetColors.iconFaceSky;
  static const activeMinutes = PetColors.iconFaceAmber;
  static const feeding = PetColors.iconFaceAmber;
  static const water = PetColors.iconFaceSky;
  static const sleep = PetColors.iconFaceViolet;
  static const weight = PetColors.iconFaceGreen;
  static const temperature = PetColors.iconFaceCoral;
  static const toilet = PetColors.iconFaceSky;
  static const camera = PetColors.iconFaceViolet;
  static const gait = PetColors.coral;

  /// 展开态主卡的半透明底：花瓣仍压在画布上，但和下方内容分层。
  static const heroSurface = Color(0xB8FFFFFF);
}

abstract final class HealthDashboardSpacing {
  static const radiusFull = PetRadius.round;
  static const heroRadius = 28.0;
  static const domainCardRadius = 24.0;
  static const domainCardGap = 12.0;
  static const domainCardMinHeight = 244.0;
  static const domainCardTextGrowth = 320.0;
  static const domainCardPadding = 14.0;
  static const heroCollapsedHeight = 62.0;
}
