import '../config/app_config.dart';
import 'health_record_models.dart';

/// 「记数据」的文案目录（中文 / 英文）。
///
/// 与全 App 其它 feature 同一口径（AGENTS §27）：页面与组件不写死用户可见文案，
/// 统一从这里取字；英文与中文逐条对应，不出现只剩中文的兜底。
final class HealthRecordMessages {
  const HealthRecordMessages(this.language);

  const HealthRecordMessages.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 右侧浮动按钮 / 底部弹层标题。
  String get entryLabel => _english ? 'Log data' : '记数据';

  /// 四个选项与详情页标题。
  String kindTitle(HealthRecordKind kind) => switch (kind) {
    HealthRecordKind.steps => _english ? 'Steps' : '记步数',
    HealthRecordKind.food => _english ? 'Food' : '记饮食',
    HealthRecordKind.water => _english ? 'Water' : '记饮水',
    HealthRecordKind.sleep => _english ? 'Sleep' : '记睡眠',
  };

  /// 详情页 hero 里的一句话说明：告诉用户「这一项记什么、怎么估」。
  String kindDescription(HealthRecordKind kind) => switch (kind) {
    HealthRecordKind.steps =>
      _english
          ? 'No collar around? Log how many steps your pet walked today.'
          : '项圈不在身边时，也可以把今天走的步数记在这里。',
    HealthRecordKind.food =>
      _english
          ? 'Log how much your pet ate today in grams.'
          : '记下今天吃了多少克，按粮袋上的建议量估一估就好。',
    HealthRecordKind.water =>
      _english
          ? 'Log how much your pet drank today in millilitres.'
          : '记下今天喝了多少毫升，按水碗刻度估一估就好。',
    HealthRecordKind.sleep =>
      _english
          ? 'Log how long your pet slept today, in hours.'
          : '记下今天睡了多久，按小时记，半小时就记 0.5。',
  };

  /// 数值单位（跟在数字后面）。
  String unit(HealthRecordKind kind) => switch (kind) {
    HealthRecordKind.steps => _english ? 'steps' : '步',
    HealthRecordKind.food => _english ? 'g' : '克',
    HealthRecordKind.water => _english ? 'ml' : '毫升',
    HealthRecordKind.sleep => _english ? 'h' : '小时',
  };

  /// hero 里的目标说明：`目标 10000 步`。
  String targetLabel(HealthRecordKind kind, String target) =>
      _english ? 'Goal $target ${unit(kind)}' : '目标 $target ${unit(kind)}';

  /// hero 里的今日进度：`今天 0 / 10000 步`。
  String todayProgressLabel(
    HealthRecordKind kind,
    String today,
    String target,
  ) => _english
      ? 'Today $today / $target ${unit(kind)}'
      : '今天 $today / $target ${unit(kind)}';

  /// 「今天的记录」卡标题。
  String get todayRecordsTitle => _english ? "Today's records" : '今天的记录';

  /// 一条记录左上的来源说明（本功能只有手动记录的记录）。
  String get manualSourceLabel => _english ? 'Manual' : '手动记录';

  /// 空态：今天还没有任何记录。
  String get emptyRecordsLabel => _english ? 'Nothing logged yet' : '今天还没记过';

  /// 详情页底部主按钮 / 记录流提交按钮。
  String get recordAction => _english ? 'Record' : '记录';

  /// 录入弹层里的数量标题。
  String get amountLabel => _english ? 'Amount' : '记多少';

  /// 录入弹层里的快速填写标题。
  String get quickFillLabel => _english ? 'Quick fill' : '快速填写';

  /// 录入弹层里的一行今日汇总：`今天已记 0 步`。
  String todayTotalLabel(HealthRecordKind kind, String today) => _english
      ? 'Logged today: $today ${unit(kind)}'
      : '今天已记 $today ${unit(kind)}';

  /// 数值非法时的提示。
  String invalidAmount(String max) =>
      _english ? 'Enter a number between 0 and $max' : '请输入 0 到 $max 之间的数字';

  /// 关闭键的读屏文案。
  String get closeSemantic => _english ? 'Close' : '关闭';

  /// 返回键的读屏文案。
  String get backSemantic => _english ? 'Back' : '返回';
}
