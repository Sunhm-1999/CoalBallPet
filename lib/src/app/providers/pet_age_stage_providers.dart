import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/pet_age_stage_store.dart';
import 'device_ui_providers.dart';

/// 宠物年龄阶段的**本机兜底**存储（过渡期，见 [PetAgeStageStore]）。
///
/// 服务端 `pet` 档案上还没有 `ageStage` 字段；建档成功后由
/// `PetCreationFlowControllerNotifier` 写入，首页仓储在解析宠物列表时合并进来。
/// 测试 / 预览可 override 成内存实现；未 override 时读写真实 `shared_preferences`，
/// 失败只会丢这一份兜底，不影响主流程。
final petAgeStageStoreProvider = Provider<PetAgeStageStore>(
  (ref) =>
      SharedPreferencesPetAgeStageStore(ref.watch(sharedPreferencesProvider)),
);
