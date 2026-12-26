import '../config/app_config.dart';

enum PetSex {
  unknown('PET_SEX_UNSPECIFIED', '', ''),
  male('PET_SEX_MALE', '弟弟', '♂'),
  female('PET_SEX_FEMALE', '妹妹', '♀');

  const PetSex(this.wireValue, this.label, this.symbol);

  /// 接口入参 / 落库值，任何语言下都不翻译。
  final String wireValue;

  /// 中文展示标签（默认口径）。**displayLabel 才是展示入口**。
  final String label;

  final String symbol;

  bool get isKnown => this != PetSex.unknown;

  /// 展示用性别标签：英文沿用 `pet_archive_messages.dart` 的既有译法
  /// （弟弟 → Boy / 妹妹 → Girl）；[PetSex.unknown] 没有标签。
  String displayLabel(AppLanguage language) => switch (this) {
    PetSex.unknown => label,
    PetSex.male => language == AppLanguage.english ? 'Boy' : '弟弟',
    PetSex.female => language == AppLanguage.english ? 'Girl' : '妹妹',
  };

  static PetSex fromWireValue(String value) => switch (value) {
    'PET_SEX_UNSPECIFIED' => PetSex.unknown,
    'PET_SEX_MALE' => PetSex.male,
    'PET_SEX_FEMALE' => PetSex.female,
    _ => throw FormatException('Unsupported pet sex: $value.'),
  };

  static PetSex fromOptionalWireValue(String? value) {
    if (value == null || value.isEmpty) return PetSex.unknown;
    return fromWireValue(value);
  }
}
