import '../orders/orders_models.dart';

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

/// 明细原因码 → （图标字 / 标题）。
///
/// 中文口径逐字保持原样；[english] 为 true 时走英文表（图标字取英文标题的
/// 首字母，圆形徽章里仍是单字符，布局不受影响）。默认 false 保持原中文口径。
(String, String) ledgerReason(String reasonCode, {bool english = false}) {
  if (english) {
    return switch (reasonCode) {
      'FURBALL_MEMBERSHIP_MONTHLY' => ('M', 'Monthly membership points'),
      'FURBALL_AI_HEALTH_QA' => ('Q', 'AI health Q&A'),
      'FURBALL_DEVICE_RECOGNITION' => ('R', 'Device recognition'),
      'FURBALL_DAILY_CHECKIN' => ('C', 'Daily check-in'),
      'FURBALL_DAILY_CHECKIN_MAKEUP' => ('B', 'Check-in makeup'),
      'FURBALL_POINT_PURCHASE' => ('T', 'Points top-up'),
      'FURBALL_CLOUD_PLAYBACK' => ('P', 'Cloud playback'),
      'FURBALL_INVITE_REWARD' => ('I', 'Invite reward'),
      'FURBALL_PET_REPORT' => ('D', 'Pet report'),
      'FURBALL_TASK_REWARD' => ('K', 'Task reward'),
      'FURBALL_STORE_TASK_REWARD' => ('S', 'Store task reward'),
      'FURBALL_REGISTRATION_GIFT' => ('G', 'Sign-up gift'),
      'FURBALL_EXCHANGE_REDEEM' => ('X', 'Benefit redemption'),
      _ => ('•', 'Points activity'),
    };
  }
  return switch (reasonCode) {
    'FURBALL_MEMBERSHIP_MONTHLY' => ('会', '会员每月发放'),
    'FURBALL_AI_HEALTH_QA' => ('问', 'AI 健康问答'),
    'FURBALL_DEVICE_RECOGNITION' => ('识', '设备智能识别'),
    'FURBALL_DAILY_CHECKIN' => ('签', '每日签到'),
    'FURBALL_DAILY_CHECKIN_MAKEUP' => ('补', '补签'),
    'FURBALL_POINT_PURCHASE' => ('购', '增购毛球'),
    'FURBALL_CLOUD_PLAYBACK' => ('看', '云回看服务'),
    'FURBALL_INVITE_REWARD' => ('邀', '邀请好友奖励'),
    'FURBALL_PET_REPORT' => ('报', '宠物报告解读'),
    'FURBALL_TASK_REWARD' => ('签', '任务奖励'),
    'FURBALL_STORE_TASK_REWARD' => ('店', '门店任务奖励'),
    'FURBALL_REGISTRATION_GIFT' => ('礼', '注册礼'),
    'FURBALL_EXCHANGE_REDEEM' => ('兑', '权益兑换'),
    _ => ('点', '毛球变动'),
  };
}

(String, String, String, String, bool) ledgerEntryFor(
  OrdersWalletTransaction transaction, {
  bool english = false,
}) {
  final (glyph, title) = ledgerReason(transaction.reasonCode, english: english);
  final sign = transaction.isCredit ? '+' : '-';
  return (
    glyph,
    title,
    formatLedgerTime(transaction.occurredAt),
    '$sign${formatProfilePoints(transaction.amount, english: english)}',
    transaction.isCredit,
  );
}

/// 台账 / 明细类页面的时刻格式：`2026-08-15 14:07`（**到分**）。
///
/// 消费方是「毛球明细」那一族的行（见 [ledgerEntryFor]）：一屏几十行、每行右栏只有
/// 一行宽，秒位会把行撑宽并压掉读数本身的份量。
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
