import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import 'new_user_picker_widgets.dart';

enum PetCreationPickerMode { age, weight }

/// 添加爱宠首屏的月龄选择。
///
/// 前三项对应快速选项；[custom] 是用户手填的月数（实际值在
/// `PetCreationFlowState.petAgeMonths`）。
enum PetAgeChoice { threeMonths, sixMonths, forgotten, custom }

/// 月龄选择是否可以用于继续填写。
///
/// 「忘记了」是明确选过的有效选项；手填月数必须大于 0。
bool petAgeSelectionIsValid(PetAgeChoice? choice, int? months) =>
    switch (choice) {
      null => false,
      PetAgeChoice.threeMonths ||
      PetAgeChoice.sixMonths ||
      PetAgeChoice.forgotten => true,
      PetAgeChoice.custom => (months ?? 0) > 0,
    };

enum PetCreationStage { type, breed, profile, celebrating }

enum PetCreationSubmitState { idle, submitting, failure, success }

enum PetCreationPhotoSource { camera, album }

PetBirthMonth defaultPetBirthMonth(DateTime now) {
  return PetBirthMonth(now.year - 1, now.month);
}

String petBirthMonthLabel(
  PetBirthMonth birthMonth,
  DateTime now,
  AppLanguage language,
) {
  final messages = FirstUseMessageCatalog(language);
  return messages.petBirthMonth(
    birthMonth.year,
    birthMonth.month,
    petAgeText(birthMonth, now, language),
  );
}
