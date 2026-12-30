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
    this.ageMonths,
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
  final int? ageMonths;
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

/// 添加爱宠首屏「完成」时的最小建档请求。
///
/// 这个请求只带姓名、物种与可缺省的月龄；后端按这份契约补齐后即可直接保存
/// 未完善的宠物档案，其余字段留待「继续完善」。
final class CreateQuickPetRequestDto {
  const CreateQuickPetRequestDto({
    required this.name,
    required this.species,
    required this.idempotencyKey,
    this.ageMonths,
    this.ageStage,
  });

  final String name;
  final PetSpecies species;
  final String idempotencyKey;

  /// 用户选的月龄；`null` = 「忘记了」或没有填写。
  final int? ageMonths;

  /// 由月龄推导的年龄阶段；`null` = 不知道年龄。
  final PetAgeStage? ageStage;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'species': species.wireValue,
    'ageMonths': ?ageMonths,
    if (ageStage case final stage?) 'ageStage': stage.wireValue,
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
    this.ageMonths,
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
  final int? ageMonths;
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
    final ageMonths = _optionalInt(json, 'ageMonths');
    if (ageMonths != null && ageMonths < 0) {
      throw const FormatException('pet.ageMonths must not be negative.');
    }
    final birthDateMilliseconds = _optionalUnixMilliseconds(json, 'birthDate');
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
      ageMonths: ageMonths,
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
    ageMonths: ageMonths,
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

String _requiredHttpsString(Map<String, Object?> source, String key) {
  final value = _requiredNonEmptyString(source, key);
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw FormatException('$key must be an absolute HTTPS URL.');
  }
  return value;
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
