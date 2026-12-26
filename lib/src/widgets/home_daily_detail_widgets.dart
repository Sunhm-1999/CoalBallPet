import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_segment_tabs.dart';

import '../theme/pet_typography.dart';

class DailyRangeTabs extends StatelessWidget {
  const DailyRangeTabs({
    required this.selected,
    required this.onSelected,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 2026-11-10 用户口径（逐字）：「进食详情页顶部的今天、昨天、近 7 天的切换模块还
    // 不是那种跟任务中心一样的切换模块，就是那种红色的按钮」——原来这里是自绘的
    // 「暖灰轨道 + 白色选中片 + 珊瑚字」，换成全 App 唯一的分段控件 [PetSegmentTabs]
    // （玻璃轨道 + 发丝边 + 实心珊瑚胶囊选中片，与任务中心分签同源材质，高度 44）。
    // 进食详情与饮水详情共用本组件，两页一起统一；档位值与回调不变，
    // 每档仍保留原来的 `daily-range-<value>` 定位 key。
    // 2026-11-10 用户口径（逐字）：「进食详情的顶部切换按钮的颜色好像和任务中心的
    // 不一样」——直接走分段控件的**任务中心皮肤**具名构造（白轨道 + 薄荷描边 +
    // 14 方角 + 3D 珊瑚底座 + 不裁选中片阴影 + 内衬 3dp），外观与任务中心同一套。
    return PetSegmentTabs<String>.taskCenterSkin(
      key: const ValueKey('daily-detail-tabs'),
      value: selected,
      height: 44,
      tabKeyBuilder: (value) => ValueKey('daily-range-$value'),
      tabs: [
        ('today', messages.todayRangeLabel),
        ('yesterday', messages.yesterdayRangeLabel),
        ('7d', messages.last7DaysLabel),
      ],
      onChanged: onSelected,
    );
  }
}

class DailySummaryGrid extends StatelessWidget {
  const DailySummaryGrid({
    required this.water,
    required this.unit,
    required this.amount,
    required this.count,
    required this.last,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  /// 是否饮水口径（决定「总毫升数 / 总克数」的量词）。
  final bool water;

  final String unit;
  final int? amount;
  final int? count;
  final String last;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final average = amount == null || count == null || count == 0
        ? null
        : (amount! / count!).round();
    final values = [
      (
        messages.totalVolumeCaption(water: water),
        amount == null ? '0 $unit' : '$amount $unit',
      ),
      (
        messages.validCountCaption,
        count == null ? messages.timesCount(0) : messages.timesCount(count!),
      ),
      (
        messages.averagePerTimeCaption,
        average == null ? '0 $unit' : '$average $unit',
      ),
      (messages.latestOnceCaption, last),
    ];
    return Column(
      key: const ValueKey('daily-summary-grid'),
      children: [
        for (var row = 0; row < 2; row++) ...[
          Row(
            children: [
              for (var column = 0; column < 2; column++) ...[
                Expanded(child: DailyStat(values[row * 2 + column])),
                if (column == 0) const SizedBox(width: 8),
              ],
            ],
          ),
          if (row == 0) const SizedBox(height: 7),
        ],
      ],
    );
  }
}

class DailyStat extends StatelessWidget {
  const DailyStat(this.value, {super.key});

  final (String, String) value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.$1,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value.$2,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              fontSize: PetTextSize.cardTitle,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class DailyEventRow extends StatelessWidget {
  const DailyEventRow({
    required this.time,
    required this.amount,
    required this.device,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String time;
  final String amount;
  final String device;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      // 2026-11-10 用户口径（逐字）：「进食详情页去除每两条数据之间的白色横线」——
      // 原来每条事件行底部都画一条 1dp 暖白分隔线（`0xFFEEE4DE`），整块下线；
      // 行高 58、左右/上下内边距与左右两栏布局不变。
      child: Row(
        children: [
          SizedBox(
            width: 45,
            child: Text(
              time,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  amount,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  messages.deviceEventLabel(device),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF97877F),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Text(
            messages.validTagLabel,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: Color(0xFF61836A),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class VoiceMetaGrid extends StatelessWidget {
  const VoiceMetaGrid({required this.values, super.key});

  final List<(String, String)> values;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < 3; row++) ...[
          Row(
            children: [
              for (var column = 0; column < 2; column++) ...[
                Expanded(child: VoiceMeta(values[row * 2 + column])),
                if (column == 0) const SizedBox(width: 8),
              ],
            ],
          ),
          if (row < 2) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class VoiceMeta extends StatelessWidget {
  const VoiceMeta(this.value, {super.key});

  final (String, String) value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF6F3),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.$1,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFF96877F),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class DailySectionTitle extends StatelessWidget {
  const DailySectionTitle({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      key: const ValueKey('daily-detail-section-title'),
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        fontSize: PetTextSize.cardTitle,
        height: PetTextHeight.body,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

class DailyTrendPainter extends CustomPainter {
  const DailyTrendPainter({
    required this.water,
    required this.values,
    this.messages = const HomeMessageCatalog.chinese(),
  });

  final bool water;
  final List<int> values;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  void paint(Canvas canvas, Size size) {
    const designSize = Size(320, 100);
    final fitted = applyBoxFit(BoxFit.contain, designSize, size);
    final output = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    final scale = output.width / designSize.width;
    canvas
      ..save()
      ..translate(output.left, output.top)
      ..scale(scale);

    final grid = Paint()
      ..color = const Color(0xFFEEE5DF)
      ..strokeWidth = 1;
    for (final y in const [20.0, 52.0, 84.0]) {
      canvas.drawLine(Offset(8, y), Offset(312, y), grid);
    }
    final trendColor = water
        ? const Color(0xFF69A8BA)
        : const Color(0xFFCF8150);
    if (values.length == 1) {
      canvas.drawCircle(const Offset(308, 46), 4, Paint()..color = trendColor);
    } else if (values.length > 1) {
      final minimum = values.reduce(math.min);
      final maximum = values.reduce(math.max);
      final span = math.max(1, maximum - minimum);
      final path = Path();
      for (var index = 0; index < values.length; index++) {
        final point = Offset(
          12 + (index / (values.length - 1)) * 296,
          22 + (1 - (values[index] - minimum) / span) * 48,
        );
        if (index == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = trendColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    const labelStyle = TextStyle(
      color: Color(0xFF9A8A82),
      fontSize: PetTextSize.caption,
      fontFamily: PetFonts.sans,
    );
    final leftLabel = TextPainter(
      text: TextSpan(text: messages.sevenDaysAgoLabel, style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: PetType.fixedTextScaler,
    )..layout();
    leftLabel.paint(
      canvas,
      Offset(
        8,
        97 - leftLabel.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    final rightLabel = TextPainter(
      text: TextSpan(text: messages.todayRangeLabel, style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: PetType.fixedTextScaler,
    )..layout();
    rightLabel.paint(
      canvas,
      Offset(
        286,
        97 -
            rightLabel.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DailyTrendPainter oldDelegate) =>
      water != oldDelegate.water ||
      values != oldDelegate.values ||
      messages != oldDelegate.messages;
}

class AudioGlyphPainter extends CustomPainter {
  const AudioGlyphPainter({required this.playing, this.color = Colors.white});

  final bool playing;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (playing) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * .31, size.height * .27, 4, 16),
          const Radius.circular(1),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * .57, size.height * .27, 4, 16),
          const Radius.circular(1),
        ),
        paint,
      );
      return;
    }
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .42, size.height * .31)
        ..lineTo(size.width * .69, size.height * .5)
        ..lineTo(size.width * .42, size.height * .69)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant AudioGlyphPainter oldDelegate) =>
      playing != oldDelegate.playing || color != oldDelegate.color;
}
