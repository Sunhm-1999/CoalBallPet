import 'dart:typed_data';

import '../data/pet_sex.dart';
import '../home/pet_age_stage.dart';

enum PetSpecies {
  dog('PET_SPECIES_DOG'),
  cat('PET_SPECIES_CAT');

  const PetSpecies(this.wireValue);

  final String wireValue;

  static PetSpecies fromWireValue(String value) => switch (value) {
    'PET_SPECIES_DOG' => PetSpecies.dog,
    'PET_SPECIES_CAT' => PetSpecies.cat,
    _ => throw FormatException('Unsupported pet species: $value.'),
  };
}

enum PetRelationship {
  owner('PET_RELATIONSHIP_OWNER'),
  caregiver('PET_RELATIONSHIP_CAREGIVER');

  const PetRelationship(this.wireValue);

  final String wireValue;

  static PetRelationship fromWireValue(String value) => switch (value) {
    'PET_RELATIONSHIP_OWNER' => PetRelationship.owner,
    'PET_RELATIONSHIP_CAREGIVER' => PetRelationship.caregiver,
    _ => throw FormatException('Unsupported pet relationship: $value.'),
  };
}

final class PetBirthMonth {
  const PetBirthMonth(this.year, this.month)
    : assert(year >= 1),
      assert(month >= 1 && month <= 12);

  factory PetBirthMonth.fromDateTime(DateTime value) {
    return PetBirthMonth(value.year, value.month);
  }

  final int year;
  final int month;

  DateTime get firstDayUtc => DateTime.utc(year, month);

  String get requestDate =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-01';

  int ageInMonthsAt(DateTime value) {
    final months = (value.year - year) * 12 + value.month - month;
    return months < 0 ? 0 : months;
  }

  int ageYearsAt(DateTime value) => ageInMonthsAt(value) ~/ 12;

  @override
  bool operator ==(Object other) {
    return other is PetBirthMonth && other.year == year && other.month == month;
  }

  @override
  int get hashCode => Object.hash(year, month);
}

final class FirstUsePet {
  const FirstUsePet({
    required this.petId,
    required this.name,
    required this.species,
    required this.relationship,
    this.ageYears,
    this.birthDate,
    this.avatarUrl,
    this.breed,
    this.sharedByDisplayName,
    this.createdAt,
    this.sex = PetSex.unknown,
    this.ageStage,
  });

  final String petId;
  final String name;
  final PetSpecies species;
  final PetRelationship relationship;
  final int? ageYears;
  final DateTime? birthDate;
  final String? avatarUrl;
  final String? breed;
  final String? sharedByDisplayName;
  final DateTime? createdAt;
  final PetSex sex;

  /// 宠物档案上的年龄阶段（服务端字段落地后回带；当前可能为 `null`）。
  final PetAgeStage? ageStage;
}

final class CreateFirstPetRequestDto {
  const CreateFirstPetRequestDto({
    required this.name,
    required this.species,
    required this.birthMonth,
    required this.ageYears,
    required this.idempotencyKey,
    this.breed,
    this.sex,
    this.avatarObjectKey,
    this.weightKg,
    this.ageStage,
  });

  final String name;
  final PetSpecies species;
  final PetBirthMonth birthMonth;
  final int ageYears;
  final String idempotencyKey;
  final String? breed;
  final PetSex? sex;
  final String? avatarObjectKey;

  /// 建档时指定的**年龄阶段**（`PET_AGE_STAGE_YOUNG` / `PET_AGE_STAGE_ADULT`）：
  /// 2026-12-02 起随建档请求下发；识别不出时客户端按「成年」下发。
  final PetAgeStage? ageStage;

  /// 建档时选填的**当前体重**（kg，一位小数，0.1~150.0）；`null` = 用户没填。
  ///
  /// 2026-10-27 起服务端 `pet.weight_kg` 持久化该值；建档表单的体重是选填项，
  /// 没选就不下发，服务端保持 NULL（客户端展示「未填写」）。
  final double? weightKg;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'species': species.wireValue,
    'birthDate': birthMonth.requestDate,
    'ageYears': ageYears,
    'breed': ?breed,
    if (sex case final value? when value.isKnown) 'sex': value.wireValue,
    if (avatarObjectKey case final value? when value.isNotEmpty)
      'avatarObjectKey': value,
    // `?weightKg`：没选体重时整个键不下发，服务端按"未填写"处理。
    'weightKg': ?weightKg,
    if (ageStage case final stage?) 'ageStage': stage.wireValue,
    'idempotencyKey': idempotencyKey,
  };
}

final class RecognizePetPhotoRequestDto {
  const RecognizePetPhotoRequestDto({
    this.imageUrl,
    this.objectKey,
    this.photoData,
    this.mimeType,
    required this.idempotencyKey,
  });

  final String? imageUrl;
  final String? objectKey;
  final String? photoData;
  final String? mimeType;
  final String idempotencyKey;

  Map<String, Object?> toJson() => <String, Object?>{
    if (imageUrl case final value? when value.isNotEmpty) 'imageUrl': value,
    if (objectKey case final value? when value.isNotEmpty) 'objectKey': value,
    if (photoData case final value? when value.isNotEmpty) 'photoData': value,
    if (mimeType case final value? when value.isNotEmpty) 'mimeType': value,
    'idempotencyKey': idempotencyKey,
  };
}

final class UploadPetPhotoRequestDto {
  const UploadPetPhotoRequestDto({
    required this.photoData,
    required this.mimeType,
    required this.idempotencyKey,
  });

  final Uint8List photoData;
  final String mimeType;
  final String idempotencyKey;
}

final class PetPhotoUploadDto {
  const PetPhotoUploadDto({
    required this.imageUrl,
    required this.objectKey,
    required this.mimeType,
  });

  final String imageUrl;
  final String objectKey;
  final String mimeType;

  factory PetPhotoUploadDto.fromJson(Map<String, Object?> json) {
    return PetPhotoUploadDto(
      imageUrl: _requiredNonEmptyString(json, 'imageUrl'),
      objectKey: _requiredNonEmptyString(json, 'objectKey'),
      mimeType: _requiredNonEmptyString(json, 'mimeType'),
    );
  }
}

final class PetPhotoRecognitionDto {
  const PetPhotoRecognitionDto({
    required this.avatarObjectKey,
    required this.species,
    required this.confidence,
    this.imageUrl,
    this.breed,
    this.ageStage,
    this.hairColorCode,
    this.hairColor,
  });

  final String avatarObjectKey;
  final String? imageUrl;
  final PetSpecies species;
  final String? breed;
  final double confidence;

  /// 照片里这只宠物的**体态阶段**（中文文案 `年幼` / `成年` / `无法判断`）。
  ///
  /// 只依据照片判断，与宠物现在的年龄（`birthDate` / `ageYears`）无关，两者不互相推导。
  /// `无法判断` 表示这次没判断出年龄（表单按「没有建议」处理，留空让用户自己选），
  /// **不是一个档位**。服务端未来还可能新增档位，所以**不做白名单校验**——不认识的取值
  /// 原样保留、原样展示。
  final String? ageStage;

  /// 识别出的**毛色机器码**（字符串，**前导零有含义**）：`02` / `0102` 必须原样保留，
  /// 表见 `data/pet_hair_color.dart`，完整映射以后端 `docs/宠物毛色code映射表.md` 为准。
  ///
  /// 只用于**选色块 / 埋点 / 多语言**（用 code 查本地化表，查不到回退 [hairColor]），
  /// **不要用 [hairColor] 反查 code**。`99` 表示「无法判断」（这次没识别出毛色）。
  final String? hairColorCode;

  /// 后端解析好的**中文展示文案**（如 `黑白色` / `奶油色`）。
  ///
  /// 只用于直接展示：**不在 App 里再拼一次、也不重排颜色顺序**（4 位双色的中文拼装规则
  /// 由后端维护，App 再拼一遍必然与别的端不一致）。
  final String? hairColor;

  factory PetPhotoRecognitionDto.fromJson(Map<String, Object?> json) {
    final confidence = _requiredDouble(json, 'confidence');
    if (confidence < 0 || confidence > 1) {
      throw const FormatException(
        'photo recognition confidence must be between 0 and 1.',
      );
    }
    return PetPhotoRecognitionDto(
      avatarObjectKey: _requiredNonEmptyString(json, 'avatarObjectKey'),
      imageUrl: _optionalString(json, 'imageUrl'),
      species: PetSpecies.fromWireValue(
        _requiredNonEmptyString(json, 'species'),
      ),
      breed: _optionalString(json, 'breed'),
      confidence: confidence,
      ageStage: _optionalSuggestionText(json, 'ageStage'),
      hairColorCode: _optionalHairColorCode(json, 'hairColorCode'),
      hairColor: _optionalSuggestionText(json, 'hairColor'),
    );
  }

  PetPhotoRecognition toDomain() => PetPhotoRecognition(
    avatarObjectKey: avatarObjectKey,
    imageUrl: imageUrl,
    species: species,
    breed: breed,
    confidence: confidence,
    ageStage: ageStage,
    hairColorCode: hairColorCode,
    hairColor: hairColor,
  );
}

final class PetPhotoRecognition {
  const PetPhotoRecognition({
    required this.avatarObjectKey,
    required this.species,
    required this.confidence,
    this.imageUrl,
    this.breed,
    this.ageStage,
    this.hairColorCode,
    this.hairColor,
  });

  final String avatarObjectKey;
  final String? imageUrl;
  final PetSpecies species;
  final String? breed;
  final double confidence;

  /// 见 [PetPhotoRecognitionDto.ageStage]：照片体态阶段的中文文案（含 `无法判断`），
  /// 缺失时为 null。
  final String? ageStage;

  /// 见 [PetPhotoRecognitionDto.hairColorCode]：毛色机器码（字符串，前导零有含义），
  /// 缺失时为 null。
  final String? hairColorCode;

  /// 见 [PetPhotoRecognitionDto.hairColor]：后端解析好的毛色展示文案，缺失时为 null。
  final String? hairColor;
}

final class AcceptPetShareRequestDto {
  const AcceptPetShareRequestDto({
    required this.invitationCode,
    required this.idempotencyKey,
  });

  final String invitationCode;
  final String idempotencyKey;

  Map<String, Object?> toJson() => <String, Object?>{
    'invitationCode': invitationCode,
    'idempotencyKey': idempotencyKey,
  };
}

final class PetSharePreviewDto {
  const PetSharePreviewDto({
    required this.pet,
    required this.expiresAt,
    required this.serverTime,
  });

  final HomePetDto pet;
  final DateTime expiresAt;
  final DateTime serverTime;

  factory PetSharePreviewDto.fromJson(Map<String, Object?> json) {
    final expiresAt = _requiredUnixMilliseconds(json, 'expiresAt');
    final serverTime = _requiredUnixMilliseconds(json, 'serverTime');
    if (expiresAt.isBefore(serverTime)) {
      throw const FormatException(
        'pet share preview expiresAt must not be before serverTime.',
      );
    }
    return PetSharePreviewDto(
      pet: HomePetDto.fromJson(requiredJsonObject(json, 'pet')),
      expiresAt: expiresAt,
      serverTime: serverTime,
    );
  }

  PetSharePreview toDomain() => PetSharePreview(
    pet: pet.toDomain(),
    expiresAt: expiresAt,
    serverTime: serverTime,
  );
}

final class PetSharePreview {
  const PetSharePreview({
    required this.pet,
    required this.expiresAt,
    required this.serverTime,
  });

  final FirstUsePet pet;
  final DateTime expiresAt;
  final DateTime serverTime;
}

final class BreedWebpItem {
  const BreedWebpItem({required this.breed, required this.webpUrl});

  final String breed;
  final String webpUrl;

  factory BreedWebpItem.fromJson(Map<String, Object?> json) {
    return BreedWebpItem(
      breed: _requiredNonEmptyString(json, 'breed'),
      webpUrl: _requiredHttpsString(json, 'webpUrl'),
    );
  }
}

final class BreedWebpCatalog {
  BreedWebpCatalog({required List<BreedWebpItem> items})
    : items = List<BreedWebpItem>.unmodifiable(items);

  const BreedWebpCatalog.empty() : items = const <BreedWebpItem>[];

  final List<BreedWebpItem> items;

  factory BreedWebpCatalog.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('items must be a JSON array.');
    }
    final items = <BreedWebpItem>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map) {
        throw const FormatException('items must contain JSON objects.');
      }
      items.add(BreedWebpItem.fromJson(rawItem.cast<String, Object?>()));
    }
    return BreedWebpCatalog(items: items);
  }
}

final class HomePetDto {
  const HomePetDto({
    required this.petId,
    required this.name,
    required this.species,
    required this.relationship,
    this.ageYears,
    this.birthDateMilliseconds,
    this.avatarUrl,
    this.breed,
    this.sharedByDisplayName,
    this.createdAtMilliseconds,
    this.sex = PetSex.unknown,
    this.ageStage,
  });

  final String petId;
  final String name;
  final PetSpecies species;
  final PetRelationship relationship;
  final int? ageYears;
  final int? birthDateMilliseconds;
  final String? avatarUrl;
  final String? breed;
  final String? sharedByDisplayName;
  final int? createdAtMilliseconds;
  final PetSex sex;
  final PetAgeStage? ageStage;

  factory HomePetDto.fromJson(Map<String, Object?> json) {
    final petId = _requiredNonEmptyString(json, 'petId');
    final name = _requiredNonEmptyString(json, 'name');
    final ageYears = _optionalInt(json, 'ageYears');
    if (ageYears != null && (ageYears < 0 || ageYears > 100)) {
      throw const FormatException('pet.ageYears is outside 0 to 100.');
    }
    final birthDateMilliseconds = _optionalUnixMilliseconds(json, 'birthDate');
    if (ageYears == null && birthDateMilliseconds == null) {
      throw const FormatException('pet must contain ageYears or birthDate.');
    }
    return HomePetDto(
      petId: petId,
      name: name,
      species: PetSpecies.fromWireValue(
        _requiredNonEmptyString(json, 'species'),
      ),
      relationship: PetRelationship.fromWireValue(
        _requiredNonEmptyString(json, 'relationship'),
      ),
      ageYears: ageYears,
      birthDateMilliseconds: birthDateMilliseconds,
      avatarUrl: _optionalString(json, 'avatarUrl'),
      breed: _optionalString(json, 'breed'),
      sex: PetSex.fromOptionalWireValue(_optionalString(json, 'sex')),
      ageStage: PetAgeStage.fromWireValue(_optionalString(json, 'ageStage')),
      sharedByDisplayName: _optionalString(json, 'sharedByDisplayName'),
      createdAtMilliseconds: _optionalUnixMilliseconds(json, 'createdAt'),
    );
  }

  FirstUsePet toDomain() => FirstUsePet(
    petId: petId,
    name: name,
    species: species,
    relationship: relationship,
    ageYears: ageYears,
    birthDate: _dateTimeFromMilliseconds(birthDateMilliseconds),
    avatarUrl: avatarUrl,
    breed: breed,
    sex: sex,
    ageStage: ageStage,
    sharedByDisplayName: sharedByDisplayName,
    createdAt: _dateTimeFromMilliseconds(createdAtMilliseconds),
  );
}

Map<String, Object?> requiredJsonObject(
  Map<String, Object?> source,
  String key,
) {
  final value = source[key];
  if (value is! Map) {
    throw FormatException('$key must be a JSON object.');
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final nestedKey = entry.key;
    if (nestedKey is! String) {
      throw FormatException('$key contains a non-string key.');
    }
    result[nestedKey] = entry.value;
  }
  return result;
}

String _requiredNonEmptyString(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$key must be a non-empty string.');
  }
  return value;
}

String? _optionalString(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$key must be a string when present.');
  }
  return value.isEmpty ? null : value;
}

/// 识别建议文案（`ageStage` / `hairColor`）的**可选**解析。
///
/// 老版本服务端不返回这两个字段，缺失 / `null` / 空串都要能走通：一律解析成 `null`，
/// 由界面显示为「未知」。**不写死默认值**（尤其不能默认「成年」），也**不做枚举白名单
/// 校验**——服务端未来可能新增年龄档位 / 毛色文案，不认识的取值必须原样保留。
String? _optionalSuggestionText(Map<String, Object?> source, String key) {
  final value = _optionalString(source, key);
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// 毛色机器码（`hairColorCode`）的**可选**解析。
///
/// 硬口径：**前导零有含义**。机器码是定长字符串（单色 2 位 `02`、双色 4 位 `0102`），
/// 所以这里**只接受字符串并原样返回**，绝不走 `int.parse` / `num` 转换——`02` 变成 `2`、
/// `0102` 变成 `102` 就是解析事故。只裁掉首尾空白（不影响前导零）。
///
/// 类型不对（例如服务端误下发数字）时**按缺失处理**而不是抛异常：数字已经没有前导零、
/// 拿不到可信的机器码，此时宁可让界面回退服务端 `hairColor` 文案，也不要把 `2` 当 `02` 用。
String? _optionalHairColorCode(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _requiredHttpsString(Map<String, Object?> source, String key) {
  final value = _requiredNonEmptyString(source, key);
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw FormatException('$key must be an absolute HTTPS URL.');
  }
  return value;
}

double _requiredDouble(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! num) {
    throw FormatException('$key must be a number.');
  }
  return value.toDouble();
}

int? _optionalInt(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value == null) return null;
  if (value is! int) {
    throw FormatException('$key must be an integer when present.');
  }
  return value;
}

int? _optionalUnixMilliseconds(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$key must be a Unix timestamp string.');
  }
  final milliseconds = int.tryParse(value);
  if (milliseconds == null || milliseconds < 0) {
    throw FormatException('$key must be a non-negative Unix timestamp string.');
  }
  // Gateway 会输出 protobuf 标量默认值，后端以 0 表示未提供可选时间。
  if (milliseconds == 0) return null;
  return milliseconds;
}

DateTime _requiredUnixMilliseconds(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! String) {
    throw FormatException('$key must be a Unix timestamp string.');
  }
  final milliseconds = int.tryParse(value);
  if (milliseconds == null || milliseconds < 0) {
    throw FormatException('$key must be a non-negative Unix timestamp string.');
  }
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}

DateTime? _dateTimeFromMilliseconds(int? milliseconds) {
  if (milliseconds == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
