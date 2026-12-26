import 'analytics_event.dart';
import 'analytics_registry.dart';

/// 事件级采样（docs/埋点方案/06 §7.2）。
///
/// 规则（不可乱改，否则漏斗分子分母对不上）：
///   - `result` / `submit` / `click` / `step` / `page`：100%；
///   - `view`（元素曝光）：默认 50%，按 `(clientId, 日期, eventKey)` 稳定哈希，
///     保证同一用户同一天行为一致，报表可按采样率还原绝对量。
final class AnalyticsSampler {
  const AnalyticsSampler({
    this.viewRate = 0.5,
    this.pageRate = 1,
    this.clickRate = 1,
    this.submitRate = 1,
    this.resultRate = 1,
    this.stepRate = 1,
  });

  /// 元素曝光采样率。
  final double viewRate;

  /// 页面曝光采样率。
  final double pageRate;

  /// 点击采样率。
  final double clickRate;

  /// 提交采样率。
  final double submitRate;

  /// 结果采样率。
  final double resultRate;

  /// 阶段采样率。
  final double stepRate;

  /// 判断一条事件是否保留。
  bool shouldSample({
    required AnalyticsEtype etype,
    required String clientId,
    required String eventKey,
    required DateTime occurredAt,
  }) {
    final double rate = switch (etype) {
      AnalyticsEtype.view => viewRate,
      AnalyticsEtype.page => pageRate,
      AnalyticsEtype.click => clickRate,
      AnalyticsEtype.submit => submitRate,
      AnalyticsEtype.result => resultRate,
      AnalyticsEtype.step => stepRate,
    };
    if (rate >= 1) return true;
    if (rate <= 0) return false;
    final String day =
        '${occurredAt.toUtc().year.toString().padLeft(4, '0')}'
        '${occurredAt.toUtc().month.toString().padLeft(2, '0')}'
        '${occurredAt.toUtc().day.toString().padLeft(2, '0')}';
    final int hash = _stableHash('$clientId|$day|$eventKey');
    final int threshold = (rate * 0xFFFFFFFF).round();
    return hash < threshold;
  }

  /// FNV-1a 32 位哈希：跨版本稳定（`String.hashCode` 不保证稳定，报表会对不上）。
  static int _stableHash(String value) {
    int hash = 0x811C9DC5;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}

/// 注册表声明的事件分型；未登记时返回 null（调用方按命名兜底）。
AnalyticsEtype? analyticsEtypeForEventKey(String eventKey) {
  final String? wire = analyticsEtypeByEventKey[eventKey];
  if (wire == null) return null;
  for (final AnalyticsEtype etype in AnalyticsEtype.values) {
    if (etype.wireName == wire) return etype;
  }
  return null;
}

/// 按事件名推断分型（注册表缺项时的兜底，与 `02` §3.2 动作词表一致）。
AnalyticsEtype inferAnalyticsEtype(String eventKey) {
  if (eventKey == 'page_view' || eventKey == 'page_leave') {
    return AnalyticsEtype.page;
  }
  if (eventKey.endsWith('_result')) return AnalyticsEtype.result;
  if (eventKey.endsWith('_view')) return AnalyticsEtype.view;
  if (eventKey.endsWith('_click')) return AnalyticsEtype.click;
  if (eventKey.endsWith('_submit')) return AnalyticsEtype.submit;
  return AnalyticsEtype.step;
}

/// 生成触发 ID：微秒时间戳-进程序号（沿用既有口径，天然唯一）。
String composeAnalyticsTriggerId(DateTime now, int sequence) =>
    '${now.toUtc().microsecondsSinceEpoch}-$sequence';

/// 客户端侧失败码归类（docs/埋点方案/02 §7 的映射表由业务层完成，这里只提供常量）。
abstract final class AnalyticsClientCodes {
  /// 请求超时（不证明没有网络）。
  static const String timeout = 'CLIENT_TIMEOUT';

  /// 连接层失败。
  static const String offline = 'CLIENT_OFFLINE';

  /// 用户主动取消。
  static const String canceled = 'CLIENT_CANCELED';

  /// 响应解析失败。
  static const String contract = 'CLIENT_CONTRACT';

  /// 平台不支持。
  static const String unsupported = 'CLIENT_UNSUPPORTED';

  /// 兜底未知失败。
  static const String unknown = 'CLIENT_UNKNOWN';

  /// 会话已过期 / 刷新令牌失效（本地 `refreshExpiresAt` 已过或服务端判定无效）。
  ///
  /// 与传输层失败区分：`CLIENT_TIMEOUT` / `CLIENT_OFFLINE` 只说明这一次请求没成，
  /// 不代表登录态失效；而会话恢复走到过期时，用户需要重新登录。
  static const String sessionExpired = 'SESSION_EXPIRED';

  /// 生成本次尝试的短哈希（用于 `payAttemptId` 这类链路 ID）。
  ///
  /// 用两轮 FNV-1a 拼出 16 位十六进制：同一输入恒定输出（同一次尝试的事件才能串成一条链路），
  /// 且不依赖 `Random` 的可变种子。
  static String shortHash(String value) {
    final String first = AnalyticsSampler._stableHash(
      value,
    ).toRadixString(16).padLeft(8, '0');
    final String second = AnalyticsSampler._stableHash(
      '$value#salt',
    ).toRadixString(16).padLeft(8, '0');
    return '$first$second';
  }
}
