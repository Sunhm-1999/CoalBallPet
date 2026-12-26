/// 设计阶段用的逐日演示数据：730 天，四台设备字段齐全。
///
/// 取值是纯函数（同一天永远得到同一组数值），因此「首次灌入」「跨天补齐」
/// 「补齐更早的日期」三条路径生成的数据能接上，不会在拼接处出现跳变。
///
/// 曲线里刻意留了三类结构，用来验证报告的三个跨度：
/// 1. 两年里缓慢下降的活动量（2 年报告要能看出长期变化）；
/// 2. 以一年为周期的季节波动 + 以一周为周期的节奏（1 年报告看得出周期）；
/// 3. 四段 3–5 天的活动/进食低谷（其中 3 段够「连续两天低于平时一半」，
///    会在报告里升级为「建议尽快处理」）。
library;

import 'dart:math' as math;

import '../../domain/entities/daily_metrics.dart';

class HealthDemoRecords {
  const HealthDemoRecords();

  /// 演示窗口长度（两年）。
  static const int days = 730;

  /// 从 [today] 往前 730 天到今天，按天升序。
  static List<DailyMetrics> window(DateTime today) {
    final DateTime anchor = DateTime(today.year, today.month, today.day);
    return <DailyMetrics>[
      for (int i = days - 1; i >= 0; i--)
        forDate(anchor.subtract(Duration(days: i)), today: anchor),
    ];
  }

  /// 任意一天的演示记录。
  static DailyMetrics forDate(DateTime day, {required DateTime today}) {
    final DateTime date = DateTime(day.year, day.month, day.day);
    final DateTime anchor = DateTime(today.year, today.month, today.day);
    final int ago = anchor.difference(date).inDays;
    final double recent = (ago.clamp(0, days)) / days;

    // 以「两年前 = 1、今天 = 0」的进度，让活动量缓慢下降约 20%。
    final double base = 84 + 20 * recent;
    final double season = 0.08 * _wave(date, 365, 1.1);
    final double weekly = 0.05 * _wave(date, 7, -0.6);
    final double noise = 0.05 * _signed(date, 1);
    final double episode = _episodeActivity(ago);
    final double active = (base * (1 + season + weekly + noise) * episode)
        .clamp(20, 130);
    final int steps = (active * 118 * (1 + 0.03 * _signed(date, 2)))
        .round()
        .clamp(1200, 16000);
    final double km = double.parse((steps * 0.00062).toStringAsFixed(1));

    final double sleepBase = 488 + 16 * (1 - recent);
    final int sleep = (sleepBase + 20 * season - 12 * _signed(date, 3))
        .round()
        .clamp(360, 600);
    final int awake = _unit(date, 4) > 0.975
        ? 4 + (_unit(date, 5) > 0.5 ? 1 : 0)
        : (3 * _unit(date, 6)).floor();

    final double intake = (46 - 2 * recent) * _episodeIntake(ago);
    final int food = (intake * (1 + 0.04 * _signed(date, 7))).round();
    final int water = ((200 - 8 * recent) * (1 + 0.03 * _signed(date, 8)))
        .round();
    final double speed = (11 + 4 * _signed(date, 9)).clamp(6, 18).toDouble();

    final bool gaitDip = _unit(date, 10) > 0.985;
    final double gait = gaitDip
        ? 85 + 2 * _unit(date, 11)
        : (94 + 3 * _signed(date, 12)).clamp(90, 99).toDouble();

    // 体温：项圈上报，平时 38.1–38.9；低谷期里有两晚会发热到 39.5 以上。
    final double bodyTemp = double.parse(
      (_fever(ago)
              ? 39.6 + 0.2 * _unit(date, 26)
              : 38.45 + 0.2 * _wave(date, 365, 0.4) + 0.12 * _signed(date, 19))
          .toStringAsFixed(1),
    );
    // 体重：手动填写，两年里从 3.08 慢慢降到 2.96。
    final double weight = double.parse(
      (3.08 - 0.12 * (1 - recent) + 0.03 * _signed(date, 20)).toStringAsFixed(
        2,
      ),
    );
    // 活动热量：步数 × 每步消耗（犬约 0.009 千卡/步）。
    final int calories = (steps * 0.009).round();

    return DailyMetrics(
      date: date,
      steps: steps,
      distanceKm: km,
      activityCalories: calories,
      activeMinutes: active.round(),
      foodGrams: food,
      waterMl: water,
      meals: 2 + (_unit(date, 13) > 0.35 ? 1 : 0),
      sleepMinutes: sleep,
      nightAwakeCount: awake,
      feedingSpeed: double.parse(speed.toStringAsFixed(1)),
      waterCount: 5 + (4 * _unit(date, 14)).floor(),
      gaitSymmetry: double.parse(gait.toStringAsFixed(1)),
      litterCount: 2 + (2 * _unit(date, 15)).floor(),
      litterDurationMinutes: 3 + (3 * _unit(date, 16)).floor(),
      urineClumps: 3 + (2 * _unit(date, 17)).floor(),
      stoolCount: 1 + (_unit(date, 18) > 0.5 ? 1 : 0),
      bodyTempC: bodyTemp,
      weightKg: weight,
      vomitCount: _vomit(ago),
      looseStoolCount: _loose(ago, _unit(date, 21)),
      vocalizationCount: _voice(ago, date),
      scratchMinutes: _scratch(ago, date),
    );
  }

  /// 四段低谷：第 1 段只掉到 0.62（够「留意」不够「急症」），
  /// 其余三段掉到 0.45 并持续 3–5 天（连续两天低于平时一半 → 急症口径）。
  static double _episodeActivity(int ago) {
    if (ago >= 4 && ago <= 5) return 0.62;
    if (ago >= 36 && ago <= 39) return 0.45;
    if (ago >= 198 && ago <= 201) return 0.44;
    if (ago >= 560 && ago <= 564) return 0.45;
    return 1;
  }

  /// 发热那几晚：连续两天以上才会被报告升级为「建议尽快处理」。
  static bool _fever(int ago) => ago == 37 || ago == 38 || ago == 199;

  /// 呕吐次数：低谷期里有几次，平时为 0。
  static int _vomit(int ago) {
    if (ago == 37) return 2;
    if (ago == 199 || ago == 561) return 1;
    return 0;
  }

  /// 软便次数：低谷期里偶发，平时约 2% 的日子有一次。
  static int _loose(int ago, double roll) {
    if (ago == 36 || ago == 38 || ago == 199) return 1;
    return roll > 0.98 ? 1 : 0;
  }

  /// 叫声：平时 0–3 次；第 75–77 天独处时间变长，叫声涨到 10 次以上。
  static int _voice(int ago, DateTime date) {
    if (ago >= 75 && ago <= 77) return 10 + (2 * _unit(date, 22)).floor();
    return (3 * _unit(date, 23)).floor();
  }

  /// 抓挠：平时 6–18 分钟；第 150–153 天皮肤痒，涨到 38 分钟以上。
  static int _scratch(int ago, DateTime date) {
    if (ago >= 150 && ago <= 153) return 38 + (8 * _unit(date, 24)).floor();
    return (6 + 12 * _unit(date, 25)).floor();
  }

  /// 活动低谷同期进食也降（少吃 30–40%），报告里的「吃动双降」才有依据。
  static double _episodeIntake(int ago) {
    if (ago >= 4 && ago <= 5) return 0.78;
    if (ago >= 36 && ago <= 39) return 0.62;
    if (ago >= 198 && ago <= 201) return 0.6;
    if (ago >= 560 && ago <= 564) return 0.62;
    return 1;
  }

  static double _wave(DateTime day, double periodDays, double phase) =>
      math.sin(2 * math.pi * _dayIndex(day) / periodDays + phase);

  static int _dayIndex(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// [0, 1) 的确定性伪随机。
  static double _unit(DateTime day, int salt) {
    int x = day.year * 372 + day.month * 31 + day.day;
    x = (x * 73856093) ^ (salt * 19349663);
    x = (x ^ (x >> 13)) * 1274126177;
    return (x & 0x7fffffff) % 100000 / 100000;
  }

  /// [-1, 1) 的确定性伪随机。
  static double _signed(DateTime day, int salt) => _unit(day, salt) * 2 - 1;
}
