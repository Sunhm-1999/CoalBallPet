import '../config/app_config.dart';
import 'first_use_messages.dart';

/// 「继续完善」头像来源与证件领取结果的补充文案。
///
/// 复用 [FirstUseMessageCatalog] 的语言口径，文案与现有 first-use 目录同源，
/// 不改动其它流程已经在用的消息定义。
extension PetProfileCompletionMessages on FirstUseMessageCatalog {
  String get petBirthDatePickerTitle =>
      language == AppLanguage.english ? 'Choose birthday' : '选择生日';
  String petBirthDayWheelLabel(int day) =>
      language == AppLanguage.english ? '$day' : '$day日';
  String get petAvatarTakePhotoAction =>
      language == AppLanguage.english ? 'Take a photo' : '拍一张照';
  String get petIdentityClaimedTitle =>
      language == AppLanguage.english ? 'Congratulations!' : '恭喜！';
  String get petIdentityClaimedMessage => language == AppLanguage.english
      ? 'Pet ID claimed successfully!'
      : '成功领取身份证啦～';
  String get petIdentityClaimedConfirm =>
      language == AppLanguage.english ? 'OK' : '好的';
}
