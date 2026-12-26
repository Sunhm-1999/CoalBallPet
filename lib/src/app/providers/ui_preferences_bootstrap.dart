// 启动后异步恢复本地 UI 偏好（§7.1「prefs 后置」）。
//
// 首帧前不再串行等待 shared_preferences：各偏好 Provider 先以默认值上屏
// （边框样式=自动、点赞统计=空表），prefs 就绪后由
// [restoreUiPreferences] 原位写回。恢复只写内存不落盘，且用户在恢复到达前
// 的主动选择优先（见各 Notifier 的 restore 实现）。
//
// 与恢复前行为一致的地方：默认值与「未持久化过」的取值完全相同，
// 且恢复在冷启动最前面几帧内完成（远早于启动页/隐私弹窗 3.25s 结束、
// 首页与设备页实际渲染的时刻），实际渲染读到的仍是本地持久化值。

import 'package:shared_preferences/shared_preferences.dart';

import '../../home/home_pet_interaction_reward.dart';
import '../../home/home_pet_like_notifier.dart';
import 'device_ui_providers.dart';
import 'new_user_registration_providers.dart';
import 'pet_guide_providers.dart';
import 'session_providers.dart';

/// 把本地 UI 偏好写回内存态 Provider（启动后调用，不阻塞首帧）。
///
/// [preferences] 为 shared_preferences 实例的 Future：插件不可用或读取失败时
/// 静默跳过，保持默认值（与预览/测试环境现有语义一致）。
Future<void> restoreUiPreferences({
  required Future<SharedPreferences> preferences,
  required CameraCardBorderStyleNotifier borderStyle,
  required HomePetLikeStatsNotifier petLikeStats,
  required HomePetInteractionRewardNotifier interactionReward,
  required NewUserRegistrationGuideNotifier registrationGuide,
  required AccountPhoneNotifier accountPhone,

  /// 新手指南的**已读标记**（按物种）。
  ///
  /// 可选是为了兼容没有传入指南已读状态的调用方。
  PetGuideSeenNotifier? petGuideSeen,
}) async {
  final SharedPreferences prefs;
  try {
    prefs = await preferences;
  } on Object {
    return;
  }
  borderStyle.restore(cameraCardBorderStyleFromPrefs(prefs));
  petLikeStats.restore(loadHomePetLikeStats(prefs));
  interactionReward.restore(loadHomePetInteractionRewards(prefs));
  registrationGuide.restore(loadNewUserRegistrationGuideSeen(prefs));
  accountPhone.restore(loadAccountPhone(prefs));
  petGuideSeen?.restore(loadPetGuideSeenSpecies(prefs));
}
