// 喂食器共享状态类型与常量。
//
// 国际化口径（2026-10，SPEC §2.3「常量数据表」/§1.3「值不翻译」）：
//   * [feederWeekDays] 的 `id` 是值（计划落库的星期 id），`label` 只用于展示；
//     英文标签见 [feederWeekDaysEn]，由 [feederWeekDaysFor] 按语言选表。
//   * [FeederPlan.title]、[FeederShareMember.name] 是**用户数据/服务端字段**
//     （`schedule.name` 原样回传、成员名就是身份），任何语言下都不翻译。
//   * 其余演示数据（设备兜底名、动态、记录、成员加入时间）给英文并列表。

import '../config/app_config.dart';
import 'devices_common_types.dart';

const feederWeekDays = <({String id, String label})>[
  (id: 'mon', label: '周一'),
  (id: 'tue', label: '周二'),
  (id: 'wed', label: '周三'),
  (id: 'thu', label: '周四'),
  (id: 'fri', label: '周五'),
  (id: 'sat', label: '周六'),
  (id: 'sun', label: '周日'),
];

/// 英文星期标签：与 [feederWeekDays] **同 id、同序、同长度**，只换展示名。
const feederWeekDaysEn = <({String id, String label})>[
  (id: 'mon', label: 'Mon'),
  (id: 'tue', label: 'Tue'),
  (id: 'wed', label: 'Wed'),
  (id: 'thu', label: 'Thu'),
  (id: 'fri', label: 'Fri'),
  (id: 'sat', label: 'Sat'),
  (id: 'sun', label: 'Sun'),
];

/// 按语言取星期表；`id` 是值，任何语言下都不变。
List<({String id, String label})> feederWeekDaysFor(AppLanguage language) =>
    language == AppLanguage.english ? feederWeekDaysEn : feederWeekDays;

typedef FeederEvent = ({
  String time,
  String title,
  String detail,
  String? avatar,
});

typedef FeederRecord = ({
  String type,
  String time,
  String title,
  int amount,
  String detail,
});

final class FeederPlan {
  FeederPlan({
    required this.id,
    required Set<String> days,
    required this.time,
    required this.title,
    required this.portions,
    this.enabled = true,
  }) : days = Set.unmodifiable(days);

  final String id;
  final Set<String> days;
  final String time;
  final String title;
  final int portions;
  final bool enabled;

  FeederPlan copyWith({
    Set<String>? days,
    String? time,
    String? title,
    int? portions,
    bool? enabled,
  }) {
    return FeederPlan(
      id: id,
      days: days ?? this.days,
      time: time ?? this.time,
      title: title ?? this.title,
      portions: portions ?? this.portions,
      enabled: enabled ?? this.enabled,
    );
  }
}

final class FeederShareMember {
  const FeederShareMember({
    required this.mark,
    required this.name,
    required this.detail,
  });

  final String mark;
  final String name;
  final String detail;
}

final class FeederUiState {
  FeederUiState({
    String? deviceName,
    this.todayFeedCount = 3,
    this.childLock = false,
    this.language = AppLanguage.chinese,
    List<FeederEvent>? events,
    List<FeederRecord>? records,
    List<FeederPlan>? plans,
    List<FeederShareMember>? shareMembers,
  }) : deviceName = deviceName ?? DeviceKind.feeder.displayName(language),
       events = List.unmodifiable(events ?? _defaultEventsFor(language)),
       records = List.unmodifiable(records ?? _defaultRecordsFor(language)),
       plans = List.unmodifiable(plans ?? _defaultPlans),
       shareMembers = List.unmodifiable(
         shareMembers ?? _defaultShareMembersFor(language),
       );

  final String deviceName;
  final int todayFeedCount;
  final bool childLock;

  /// 演示数据（兜底设备名 / 动态 / 记录 / 成员加入时间）按此语言取；
  /// 缺省 [AppLanguage.chinese]，默认输出与改造前逐字一致。
  final AppLanguage language;

  final List<FeederEvent> events;
  final List<FeederRecord> records;
  final List<FeederPlan> plans;
  final List<FeederShareMember> shareMembers;

  static final List<FeederEvent> _defaultEvents = [
    // Temporarily hide this eating event. Keep it here for later restoration.
    // (time: '08:20', title: '毛球来到食盆旁', detail: '', avatar: 'dog'),
    (
      time: '08:21',
      title: '本次进食完成',
      detail: '用时 48 秒，本次进食约 45 g，进食速度正常。',
      avatar: null,
    ),
    (
      time: '07:52',
      title: '早餐计划已出粮',
      detail: '01 仓出粮 45 g，喂食计划执行完成。',
      avatar: null,
    ),
    (
      time: '昨天',
      title: '晚餐计划已出粮',
      detail: '01 仓出粮 55 g，设备出粮状态正常。',
      avatar: null,
    ),
  ];

  /// 演示动态的英文文案：与 [_defaultEvents] **同序、同结构字段**（时刻 / 头像
  /// 一致），只换展示用的标题与明细。
  static final List<FeederEvent> _defaultEventsEn = [
    (
      time: '08:21',
      title: 'This meal is finished',
      detail:
          'Took 48 seconds, about 45 g this time. Eating speed looks normal.',
      avatar: null,
    ),
    (
      time: '07:52',
      title: 'Breakfast plan dispensed',
      detail: 'Bin 01 dispensed 45 g. The feeding plan finished running.',
      avatar: null,
    ),
    (
      time: 'Yesterday',
      title: 'Dinner plan dispensed',
      detail: 'Bin 01 dispensed 55 g. The feeder is working normally.',
      avatar: null,
    ),
  ];

  static final List<FeederRecord> _defaultRecords = [
    (
      type: 'plan',
      time: '今天 07:52',
      title: '早餐计划',
      amount: 45,
      detail: '01 仓 · 自动喂食成功',
    ),
    (
      type: 'manual',
      time: '昨天 20:16',
      title: '手动加餐',
      amount: 20,
      detail: '01 仓 · App 远程喂食',
    ),
    (
      type: 'plan',
      time: '昨天 18:30',
      title: '晚餐计划',
      amount: 55,
      detail: '01 仓 · 自动喂食成功',
    ),
    (
      type: 'plan',
      time: '昨天 07:50',
      title: '早餐计划',
      amount: 45,
      detail: '01 仓 · 自动喂食成功',
    ),
    (
      type: 'manual',
      time: '周日 15:24',
      title: '手动加餐',
      amount: 15,
      detail: '01 仓 · App 远程喂食',
    ),
  ];

  /// 演示喂食记录的英文文案：`type` / `amount` 是结构字段，保持与中文表一致。
  static final List<FeederRecord> _defaultRecordsEn = [
    (
      type: 'plan',
      time: 'Today 07:52',
      title: 'Breakfast plan',
      amount: 45,
      detail: 'Bin 01 · Scheduled feeding done',
    ),
    (
      type: 'manual',
      time: 'Yesterday 20:16',
      title: 'Extra meal',
      amount: 20,
      detail: 'Bin 01 · Fed from the app',
    ),
    (
      type: 'plan',
      time: 'Yesterday 18:30',
      title: 'Dinner plan',
      amount: 55,
      detail: 'Bin 01 · Scheduled feeding done',
    ),
    (
      type: 'plan',
      time: 'Yesterday 07:50',
      title: 'Breakfast plan',
      amount: 45,
      detail: 'Bin 01 · Scheduled feeding done',
    ),
    (
      type: 'manual',
      time: 'Sun 15:24',
      title: 'Extra meal',
      amount: 15,
      detail: 'Bin 01 · Fed from the app',
    ),
  ];

  /// 计划标题是服务端 `schedule.name`（新建时原样落库），因此不随语言改变。
  static final List<FeederPlan> _defaultPlans = [
    FeederPlan(
      id: 'breakfast',
      days: feederWeekDays.map((day) => day.id).toSet(),
      time: '07:50',
      title: '早餐',
      portions: 9,
    ),
    FeederPlan(
      id: 'dinner',
      days: feederWeekDays.map((day) => day.id).toSet(),
      time: '18:30',
      title: '晚餐',
      portions: 10,
    ),
  ];

  static final List<FeederShareMember> _defaultShareMembers = [
    const FeederShareMember(mark: '林', name: '林知夏', detail: '家人 · 7月18日加入'),
    const FeederShareMember(mark: '妈', name: '妈妈', detail: '家人 · 7月20日加入'),
  ];

  /// 演示共享成员的英文文案：`mark` / `name` 是**用户数据**（成员名即身份，
  /// `removeShareMember` 按它匹配），任何语言下都不翻译；只换加入时间。
  static final List<FeederShareMember> _defaultShareMembersEn = [
    const FeederShareMember(
      mark: '林',
      name: '林知夏',
      detail: 'Family · Joined Jul 18',
    ),
    const FeederShareMember(
      mark: '妈',
      name: '妈妈',
      detail: 'Family · Joined Jul 20',
    ),
  ];

  static List<FeederEvent> _defaultEventsFor(AppLanguage language) =>
      language == AppLanguage.english ? _defaultEventsEn : _defaultEvents;

  static List<FeederRecord> _defaultRecordsFor(AppLanguage language) =>
      language == AppLanguage.english ? _defaultRecordsEn : _defaultRecords;

  static List<FeederShareMember> _defaultShareMembersFor(
    AppLanguage language,
  ) => language == AppLanguage.english
      ? _defaultShareMembersEn
      : _defaultShareMembers;

  FeederUiState copyWith({
    String? deviceName,
    int? todayFeedCount,
    bool? childLock,
    List<FeederEvent>? events,
    List<FeederRecord>? records,
    List<FeederPlan>? plans,
    List<FeederShareMember>? shareMembers,
  }) {
    return FeederUiState(
      deviceName: deviceName ?? this.deviceName,
      todayFeedCount: todayFeedCount ?? this.todayFeedCount,
      childLock: childLock ?? this.childLock,
      language: language,
      events: events ?? this.events,
      records: records ?? this.records,
      plans: plans ?? this.plans,
      shareMembers: shareMembers ?? this.shareMembers,
    );
  }
}
