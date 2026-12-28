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
  static const calories = Color(0xFFE14F36);
  static const distance = Color(0xFFF6D04B);
  static const activeHours = Color(0xFF487CF3);
  static const feeding = PetColors.iconFaceAmber;
  static const water = PetColors.iconFaceSky;
  static const sleep = PetColors.iconFaceViolet;
  static const weight = PetColors.iconFaceGreen;
  static const temperature = PetColors.iconFaceCoral;
  static const toilet = PetColors.iconFaceSky;
  static const camera = PetColors.iconFaceViolet;
  static const gait = PetColors.coral;
}

abstract final class HealthDashboardSpacing {
  static const radiusFull = PetRadius.round;
  static const heroRadius = 28.0;
  static const domainCardRadius = 24.0;
  static const domainCardGap = 12.0;
  static const domainCardMinHeight = 244.0;
  static const domainCardTextGrowth = 320.0;
  static const domainCardPadding = 14.0;
}

/// 健康首屏「三环 / 花瓣」镜头的切换与入场节奏。
///
/// 参考视频的节奏是“旧镜头直接撤下，新镜头按自己的形态入场”：三环由进度弧
/// 生长，花瓣由整组放大到花心补齐。自动交替间隔固定为一拍，手动切换后重新计时。
abstract final class HealthDashboardMotion {
  /// 三环进度弧从起点生长到实际比例的时长。
  static const ringReveal = PetMotion.feedback;

  /// 花瓣底层放大、花心补齐与图标出现的一次完整入场。
  static const petalReveal = Duration(milliseconds: 620);

  /// 花瓣整组入场的起始缩放。
  static const petalStartScale = 0.30;

  /// 数值百分比映射到的加深花瓣最大缩放，保留外圈浅色底。
  static const petalOverlayMaxScale = 0.82;

  /// 花心与图标相对整段花瓣入场的进度区间。
  static const petalCoreStart = 0.32;
  static const petalIconStart = 0.42;
  static const petalIconEnd = 0.92;

  /// 三环与花瓣自动交替的停留节拍。
  static const lensAutoSwitchInterval = Duration(milliseconds: 1500);

  static const entryCurve = Curves.easeOutCubic;
  static const exitCurve = Curves.easeInCubic;
}
