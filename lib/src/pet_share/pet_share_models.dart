final class PetShareMember {
  const PetShareMember({
    required this.memberUserUid,
    this.displayName,
    this.avatarUrl,
    this.joinedAt,
  });

  final String memberUserUid;
  final String? displayName;
  final String? avatarUrl;
  final DateTime? joinedAt;
}

final class PetShareOverview {
  const PetShareOverview({
    required this.petId,
    required this.petName,
    required this.members,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final String petId;
  final String petName;
  final List<PetShareMember> members;
  final int total;
  final int page;
  final int pageSize;
}

final class PetShareInvitation {
  const PetShareInvitation({
    required this.petId,
    required this.qrPayload,
    required this.expiresAt,
    required this.serverTime,
  });

  final String petId;
  final String qrPayload;
  final DateTime expiresAt;
  final DateTime serverTime;
}

final class PetShareOverviewDto {
  const PetShareOverviewDto({
    required this.petId,
    required this.petName,
    required this.members,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final String petId;
  final String petName;
  final List<PetShareMember> members;
  final int total;
  final int page;
  final int pageSize;

  factory PetShareOverviewDto.fromJson(Map<String, Object?> json) {
    final caregivers = json['caregivers'];
    if (caregivers is! List) {
      throw const FormatException('caregivers must be a JSON list.');
    }
    final members = <PetShareMember>[];
    for (final item in caregivers) {
      if (item is! Map) {
        throw const FormatException('caregivers must contain JSON objects.');
      }
      final memberJson = <String, Object?>{};
      for (final entry in item.entries) {
        if (entry.key is! String) {
          throw const FormatException('caregiver contains a non-string key.');
        }
        memberJson[entry.key] = entry.value;
      }
      members.add(_memberFromJson(memberJson));
    }
    return PetShareOverviewDto(
      petId: _requiredNonEmptyString(json, 'petId'),
      petName: _requiredNonEmptyString(json, 'petName'),
      members: List<PetShareMember>.unmodifiable(members),
      total: _requiredInt64(json, 'total'),
      page: _requiredInt(json, 'page'),
      pageSize: _requiredInt(json, 'pageSize'),
    );
  }

  PetShareOverview toDomain() => PetShareOverview(
    petId: petId,
    petName: petName,
    members: members,
    total: total,
    page: page,
    pageSize: pageSize,
  );
}

final class PetShareInvitationDto {
  const PetShareInvitationDto({
    required this.petId,
    required this.qrPayload,
    required this.expiresAt,
    required this.serverTime,
  });

  final String petId;
  final String qrPayload;
  final DateTime expiresAt;
  final DateTime serverTime;

  factory PetShareInvitationDto.fromJson(Map<String, Object?> json) {
    final expiresAt = _requiredUnixDateTime(json, 'expiresAt');
    final serverTime = _requiredUnixDateTime(json, 'serverTime');
    if (expiresAt.isBefore(serverTime)) {
      throw const FormatException(
        'pet share invitation expiresAt must not be before serverTime.',
      );
    }
    return PetShareInvitationDto(
      petId: _requiredNonEmptyString(json, 'petId'),
      qrPayload: _requiredNonEmptyString(json, 'qrPayload'),
      expiresAt: expiresAt,
      serverTime: serverTime,
    );
  }

  PetShareInvitation toDomain() => PetShareInvitation(
    petId: petId,
    qrPayload: qrPayload,
    expiresAt: expiresAt,
    serverTime: serverTime,
  );
}

PetShareMember _memberFromJson(Map<String, Object?> json) {
  return PetShareMember(
    memberUserUid: _requiredNonEmptyString(json, 'userUid'),
    displayName: _optionalString(json, 'displayName'),
    avatarUrl: _optionalString(json, 'avatarUrl'),
    joinedAt: _optionalUnixDateTime(json, 'joinedAt'),
  );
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

int _requiredInt(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value is! int) {
    throw FormatException('$key must be an integer.');
  }
  return value;
}

int _requiredInt64(Map<String, Object?> source, String key) {
  final value = source[key];
  final parsed = switch (value) {
    final String text => int.tryParse(text),
    final int number => number,
    _ => null,
  };
  if (parsed == null || parsed < 0) {
    throw FormatException('$key must be a non-negative int64 value.');
  }
  return parsed;
}

DateTime _requiredUnixDateTime(Map<String, Object?> source, String key) {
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

DateTime? _optionalUnixDateTime(Map<String, Object?> source, String key) {
  final value = source[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$key must be a Unix timestamp string when present.');
  }
  final milliseconds = int.tryParse(value);
  if (milliseconds == null || milliseconds < 0) {
    throw FormatException(
      '$key must be a non-negative Unix timestamp string when present.',
    );
  }
  if (milliseconds == 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
