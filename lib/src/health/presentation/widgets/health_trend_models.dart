import 'package:flutter/material.dart';

/// 健康页趋势面板：项圈 / 喂食器 / 摄像头。
enum TrendPanel { collar, feeder, camera }

/// 统计区间：近 7 日 / 近 1 个月 / 近 3 个月。
enum TrendRange { week, month, quarter }

/// 卡片里可用的图表类型。
enum TrendChartKind {
  donut,
  line,
  bars,
  events,
  tank,
  stack,
  videos,
  live,
  map,
  pets,
}

/// 地图示意的三种形态：遛弯轨迹 / 安全围栏 / 最后定位。
enum TrendMapKind { route, fence, lost }

/// 事件圆点的语义色。
enum TrendEventTone { normal, warn, danger }

class TrendLegend {
  const TrendLegend(this.label, this.color);

  final String label;
  final Color color;
}

class TrendEvent {
  const TrendEvent(
    this.time,
    this.text, {
    this.tag,
    this.tone = TrendEventTone.normal,
  });

  final String time;
  final String text;
  final String? tag;
  final TrendEventTone tone;
}

class TrendSegment {
  const TrendSegment(this.label, this.ratio, this.color);

  final String label;
  final double ratio;
  final Color color;
}

class TrendPetShare {
  const TrendPetShare(this.name, this.ratioLabel, this.detail);

  final String name;
  final String ratioLabel;
  final String detail;
}

class TrendVideo {
  const TrendVideo(this.label, this.time);

  final String label;
  final String time;
}

/// 一张趋势卡片里的图表数据。
class TrendChart {
  const TrendChart({
    required this.kind,
    this.color,
    this.secondaryColor,
    this.value,
    this.centerText,
    this.centerLabel,
    this.points = const <double>[],
    this.labels = const <String>[],
    this.monthLabels = const <String>[],
    this.quarterLabels = const <String>[],
    this.goal,
    this.legend = const <TrendLegend>[],
    this.events = const <TrendEvent>[],
    this.tankValue,
    this.tankAxis = const <String>[],
    this.stackSegments = const <TrendSegment>[],
    this.pets = const <TrendPetShare>[],
    this.videos = const <TrendVideo>[],
    this.switchOn,
    this.mapKind,
    this.mapAxis = const <String>[],
    this.locLabel,
    this.locDetail,
  });

  final TrendChartKind kind;
  final Color? color;
  final Color? secondaryColor;

  /// 甜甜圈比例 0~1。
  final double? value;
  final String? centerText;
  final String? centerLabel;

  /// 折线 / 柱状的数据点（0~1）。
  final List<double> points;
  final List<String> labels;
  final List<String> monthLabels;
  final List<String> quarterLabels;

  /// 按统计区间取轴标签；没有对应区间时退回近 7 日。
  List<String> labelsFor(TrendRange range) => switch (range) {
    TrendRange.week => labels,
    TrendRange.month => monthLabels.isEmpty ? labels : monthLabels,
    TrendRange.quarter => quarterLabels.isEmpty ? labels : quarterLabels,
  };

  /// 目标线（0~1）。
  final double? goal;

  final List<TrendLegend> legend;
  final List<TrendEvent> events;

  final double? tankValue;
  final List<String> tankAxis;

  final List<TrendSegment> stackSegments;
  final List<TrendPetShare> pets;
  final List<TrendVideo> videos;
  final bool? switchOn;

  final TrendMapKind? mapKind;
  final List<String> mapAxis;
  final String? locLabel;
  final String? locDetail;
}

/// 一张趋势卡片的完整内容。
class TrendCardData {
  const TrendCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.statValue,
    this.statUnit,
    this.status,
    this.statusGreen = true,
    this.charts = const <TrendChart>[],
    this.note,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? statValue;
  final String? statUnit;
  final String? status;
  final bool statusGreen;
  final List<TrendChart> charts;
  final String? note;
}

/// 一个面板的标题与卡片列表。
class TrendPanelData {
  const TrendPanelData({
    required this.title,
    required this.meta,
    required this.cards,
  });

  final String title;
  final String meta;
  final List<TrendCardData> cards;
}
