import '../home/home_models.dart';

/// 「记数据」的四项：步数 / 饮食 / 饮水 / 睡眠。
///
/// 用户口径 2026-11-25：在 App 右侧增加一枚类似华为运动健康「记数据」的浮动按钮，
/// 点开后的四个选项就是这四项；点某一项进入该项的详情页（与「每日必做」详情页
/// 同一套版式：hero 进度 + 今天的记录 + 底部记录按钮）。
///
/// 这四项**不是**设备自动采集的数据：它们只收用户在本机手动记下的数值，因此
/// 不新增服务端契约、也不和「每日必做」/项圈 / 喂食器 / 饮水机的统计混算。
enum HealthRecordKind { steps, food, water, sleep }

/// 一笔手动记下的数据。
///
/// [amount] 以 [HealthRecordKind] 对应的展示单位计（步 / 克 / 毫升 / 小时）；
/// 睡眠允许 0.5 小时这样的半档，其余三项都是整数。时间取**记下这一刻**的本地时间，
/// 详情页按自然日过滤「今天的记录」。
final class HealthRecordEntry {
  const HealthRecordEntry({required this.amount, required this.at});

  final double amount;
  final DateTime at;

  /// 去重键：恢复本地缓存时与本次会话里已经记下的那几笔合并，同一条不重复。
  String get id => '${at.microsecondsSinceEpoch}:$amount';

  /// 落盘形态：`a` = 数值，`t` = 毫秒时间戳（本地时间）。
  Map<String, Object?> toJson() => <String, Object?>{
    'a': amount,
    't': at.millisecondsSinceEpoch,
  };

  /// 读取一笔落盘记录；字段缺失 / 不是正数 / 时间无法解析时返回 null（坏行跳过，
  /// 不阻断整份缓存）。
  static HealthRecordEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawAmount = raw['a'];
    final rawAt = raw['t'];
    final amount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse('${rawAmount ?? ''}');
    final millis = rawAt is int ? rawAt : int.tryParse('${rawAt ?? ''}');
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        millis == null ||
        millis <= 0) {
      return null;
    }
    return HealthRecordEntry(
      amount: amount,
      at: DateTime.fromMillisecondsSinceEpoch(millis),
    );
  }
}

/// 某一项今天的参考目标。
///
/// 这些数字是**陪伴型参考目标**，不是医学处方：步数按「日常活动量」、饮食与饮水按
/// 常见家养猫狗的日均摄入量、睡眠按成年猫狗常见时长取整。目标允许后续按用户设置
/// 覆盖（步数已优先取首页项圈卡下发的 `goalSteps`，见
/// [healthRecordTargetFor]）；四项都只影响详情页进度条，不影响记录本身。
double healthRecordTarget(HealthRecordKind kind, HomePetSpecies species) {
  final cat = species == HomePetSpecies.cat;
  final unknown = species == HomePetSpecies.unknown;
  return switch (kind) {
    HealthRecordKind.steps => cat ? 6000 : (unknown ? 8000 : 10000),
    HealthRecordKind.food => cat ? 80 : (unknown ? 150 : 200),
    HealthRecordKind.water => cat ? 250 : (unknown ? 600 : 1000),
    HealthRecordKind.sleep => cat ? 14 : 12,
  };
}

/// 详情页实际使用的目标：步数优先用首页项圈卡下发的 `goalSteps`（与运动健康页
/// 同一个目标口径），其余三项按物种的参考目标。
double healthRecordTargetFor({
  required HealthRecordKind kind,
  required HomePetSpecies species,
  int? stepGoal,
}) {
  if (kind == HealthRecordKind.steps && stepGoal != null && stepGoal > 0) {
    return stepGoal.toDouble();
  }
  return healthRecordTarget(kind, species);
}

/// 单笔录入的上限：防手滑多打一个 0。超过时录入层给错误提示、不让保存。
double healthRecordAmountMax(HealthRecordKind kind) => switch (kind) {
  HealthRecordKind.steps => 50000,
  HealthRecordKind.food => 2000,
  HealthRecordKind.water => 10000,
  HealthRecordKind.sleep => 24,
};

/// 录入层「快速填写」的三个档位（点一下把该数值填进输入框，可连点累加）。
List<double> healthRecordQuickValues(HealthRecordKind kind) => switch (kind) {
  HealthRecordKind.steps => const <double>[1000, 3000, 5000],
  HealthRecordKind.food => const <double>[50, 100, 200],
  HealthRecordKind.water => const <double>[100, 250, 500],
  HealthRecordKind.sleep => const <double>[1, 2, 4],
};

/// 这一项是否允许小数（目前只有睡眠按 0.5 小时记）。
bool healthRecordAllowsDecimal(HealthRecordKind kind) =>
    kind == HealthRecordKind.sleep;

/// 数值的展示口径：整数不带小数点，半档保留一位（`1.5`）。
String healthRecordAmountText(double amount) {
  if (!amount.isFinite) return '0';
  final rounded = amount.roundToDouble();
  if ((amount - rounded).abs() < 0.0001) return rounded.toStringAsFixed(0);
  return amount.toStringAsFixed(1);
}

/// 两个时间是否落在同一个**本地自然日**（跨天即「今天」重新开始）。
bool healthRecordSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// 从一笔笔记录里筛出 [day] 当天的部分（保持传入顺序）。
List<HealthRecordEntry> healthRecordEntriesOn(
  List<HealthRecordEntry> entries,
  DateTime day,
) => <HealthRecordEntry>[
  for (final entry in entries)
    if (healthRecordSameDay(entry.at, day)) entry,
];

/// [day] 当天某一项的累计值。
double healthRecordTotalOn(List<HealthRecordEntry> entries, DateTime day) {
  var total = 0.0;
  for (final entry in entries) {
    if (healthRecordSameDay(entry.at, day)) total += entry.amount;
  }
  return total;
}
