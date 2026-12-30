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

  /// 花瓣镜头专用配色：对齐华为运动健康的浅色花瓣（浅桃 / 薄荷青 / 丁香紫）。
  ///
  /// 外层底色直接取参考图的浅色色号；内层填充只比底色略深，仍能看出按数值
  /// 填充的范围，又不会回到高饱和色块。领域图标和领域卡继续用上面的分类色。
  static const petalFeedingBase = Color(0xFFF2E3D0);
  static const petalFeedingFill = Color(0xFFF29B42);
  static const petalWaterBase = Color(0xFFDCEEED);
  static const petalWaterFill = Color(0xFFBFE3DF);
  static const petalSleepBase = Color(0xFFE0D7F6);
  static const petalSleepFill = Color(0xFFD2C7F3);
}

abstract final class HealthDashboardSpacing {
  static const radiusFull = PetRadius.round;
  static const heroRadius = 28.0;
  static const domainCardRadius = PetRadius.card;
  static const domainCardGap = 12.0;

  /// 数据卡高度约为卡片宽度的 0.97，对齐华为健康参考图的近正方形卡片。
  static const domainCardHeightRatio = 0.97;
  static const domainCardMinHeight = 132.0;
  static const domainCardTextGrowth = 320.0;
  static const domainCardPadding = 14.0;
  static const domainCardVisualWidth = 150.0;
  static const domainCardVisualHeight = 56.0;

  /// 设备推荐占位卡比数据卡多标题、说明和入口，沿用完整高度，不参与压缩。
  static const domainPromoCardMinHeight = 244.0;
  static const domainPromoCardTextGrowth = 320.0;
}

/// 健康首屏「三环 / 花瓣」镜头的切换与入场节奏。
///
/// 参考视频的节奏是“旧镜头直接撤下，新镜头按自己的形态入场”：三环由进度弧
/// 生长，花瓣由整组放大到花心补齐。镜头只在用户主动切换时变化。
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

  static const entryCurve = Curves.easeOutCubic;
  static const exitCurve = Curves.easeInCubic;
}
