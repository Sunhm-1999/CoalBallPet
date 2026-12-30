/// 毛球数量展示格式：不带千分位分隔符（如 1280）；达到 1 万后按万显示，
/// 整万不带小数（如 10000 → 1万），非整万固定两位小数
/// （如 11000 → 1.10万、113200 → 11.32万）。
///
/// [english] 为 true 时改用英文数量级后缀「K」（10000 → 10K、
/// 113200 → 113.2K），阈值与中文一致（同样在 10000 起换档）。
/// 默认 false 保持原中文口径，未接入语言的调用方行为不变。
String formatProfilePoints(int points, {bool english = false}) {
  if (points < 10000) return points.toString();
  if (!english) {
    if (points % 10000 == 0) return '${points ~/ 10000}万';
    return '${(points / 10000).toStringAsFixed(2)}万';
  }
  final thousands = (points / 1000).toStringAsFixed(1);
  final trimmed = thousands.endsWith('.0')
      ? thousands.substring(0, thousands.length - 2)
      : thousands;
  return '${trimmed}K';
}

String profilePointsText(int? points, {bool english = false}) =>
    points == null ? '0' : formatProfilePoints(points, english: english);

String formatProfilePriceMinor(int minor) {
  if (minor % 100 == 0) return '￥${minor ~/ 100}';
  return '￥${(minor / 100).toStringAsFixed(2)}';
}

/// 订单列表卡片的时刻格式：`2026-08-15 14:07`（**到分**）。
///
/// 一屏几十行、每行右栏只有一行宽，秒位会把行撑宽并压掉读数本身的份量。
String formatLedgerTime(DateTime date) {
  final local = date.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// **单据上的时刻**（订单详情等一次只讲一笔的单据页）：`2026-08-15 14:07:32`，
/// **到秒**。
///
/// 用户口径（本次任务）：「下单时间不要把秒去掉，保留时分秒」——单据页一屏只有一行
/// 时间，秒位是这一笔订单唯一能与服务端台账、客服记录逐字对上的那一格，去掉之后
/// 「14:07 下的单」在一分钟里可能有好几笔，对不上账；明细列表那种一屏几十行的场景
/// 才需要 [formatLedgerTime] 的到分口径，两者不要合并。
String formatLedgerTimestamp(DateTime date) {
  final local = date.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}
