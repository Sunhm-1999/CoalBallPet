// 猫砂盆共享状态类型。
//
// 国际化口径（2026-10，SPEC §1.3「值不翻译」）：[LitterCleaningPlan.title] 是
// 服务端 `schedule.name`（新建时原样落库、保存时原样回传），属于**值**，
// 任何语言下都不翻译；只有兜底设备名按语言取（见 [LitterUiState.language]）。

import '../config/app_config.dart';
import 'devices_common_types.dart';

final class LitterCleaningPlan {
  LitterCleaningPlan({
    required this.id,
    required Set<String> days,
    required this.time,
    required this.title,
    required this.delay,
    required this.enabled,
  }) : days = Set.unmodifiable(days);

  final String id;
  final Set<String> days;
  final String time;
  final String title;
  final int delay;
  final bool enabled;

  LitterCleaningPlan copyWith({
    Set<String>? days,
    String? time,
    String? title,
    int? delay,
    bool? enabled,
  }) {
    return LitterCleaningPlan(
      id: id,
      days: days ?? this.days,
      time: time ?? this.time,
      title: title ?? this.title,
      delay: delay ?? this.delay,
      enabled: enabled ?? this.enabled,
    );
  }
}

final class LitterUiState {
  LitterUiState({
    String? deviceName,
    this.language = AppLanguage.chinese,
    List<LitterCleaningPlan>? cleaningPlans,
  }) : deviceName = deviceName ?? DeviceKind.litter.displayName(language),
       cleaningPlans = List.unmodifiable(
         cleaningPlans ?? _defaultCleaningPlans,
       );

  final String deviceName;

  /// 兜底设备名的语言；缺省 [AppLanguage.chinese]，默认输出与改造前逐字一致。
  final AppLanguage language;

  final List<LitterCleaningPlan> cleaningPlans;

  static final List<LitterCleaningPlan> _defaultCleaningPlans = [
    LitterCleaningPlan(
      id: 'morning-clean',
      days: {'mon', 'wed', 'fri'},
      time: '09:30',
      // 计划标题是服务端 `schedule.name`（新建时原样落库），属于值，不翻译。
      title: '上午清理',
      delay: 5,
      enabled: true,
    ),
    LitterCleaningPlan(
      id: 'quiet-night',
      days: {'mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'},
      time: '23:30',
      title: '夜间静音清理',
      delay: 10,
      enabled: false,
    ),
  ];

  LitterUiState copyWith({
    String? deviceName,
    List<LitterCleaningPlan>? cleaningPlans,
  }) {
    return LitterUiState(
      deviceName: deviceName ?? this.deviceName,
      language: language,
      cleaningPlans: cleaningPlans ?? this.cleaningPlans,
    );
  }
}
