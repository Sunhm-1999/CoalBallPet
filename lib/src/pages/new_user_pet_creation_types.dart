import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import 'new_user_picker_widgets.dart';

enum PetCreationPickerMode { age, ageStage, weight }

enum PetCreationStage {
  type,
  breed,
  camera,
  cameraConfirm,
  recognizing,
  profile,
  celebrating,
}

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
