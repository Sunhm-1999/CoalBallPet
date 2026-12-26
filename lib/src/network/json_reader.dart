/// 统一 JSON 响应字段解析器。
///
/// 各 feature 的 API 层复用同一实现，保证字段类型校验、错误语义和
/// 空值处理一致；个别接口的历史差异（允许数字字符串、空串不清空等）
/// 通过构造参数显式声明，避免逐份复制。
final class JsonReader {
  const JsonReader(
    this.source, {
    this.lenientNumbers = false,
    this.requiredStringTrims = true,
    this.optionalStringEmptyToNull = true,
    this.optionalInt64ThrowsOnInvalid = true,
    this.unixZeroIsEpoch = false,
    this.missingObjectListIsEmpty = true,
  });

  final Map<String, Object?> source;

  /// 数字字段允许接收数字字符串（活动轨迹等接口的历史行为）。
  final bool lenientNumbers;

  /// 必填字符串是否先 trim 再判空。
  final bool requiredStringTrims;

  /// 可选字符串为空串时是否归一化为 `null`。
  final bool optionalStringEmptyToNull;

  /// 可选 int64 字符串解析失败时是否抛错；为 false 时返回 `null`。
  final bool optionalInt64ThrowsOnInvalid;

  /// Unix 毫秒时间戳为 `0` 时是否按 1970-01-01 返回而非视为缺失。
  final bool unixZeroIsEpoch;

  /// 对象数组字段缺失时返回空列表；为 false 时抛错。
  final bool missingObjectListIsEmpty;

  String requiredString(String key) {
    final value = source[key];
    final invalid = requiredStringTrims
        ? (value is! String || value.trim().isEmpty)
        : (value is! String || value.isEmpty);
    if (invalid) {
      throw FormatException('$key must be a non-empty string.');
    }
    return value;
  }

  String? optionalString(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! String) throw FormatException('$key must be a string.');
    if (optionalStringEmptyToNull && value.isEmpty) return null;
    return value;
  }

  int requiredInt(String key) {
    final value = source[key];
    if (lenientNumbers) {
      if (value is int) return value;
      if (value is String) return int.parse(value);
    } else if (value is int) {
      return value;
    }
    throw FormatException('$key must be an integer.');
  }

  int? optionalInt(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  int requiredInt64(String key) {
    final value = source[key];
    if (lenientNumbers) {
      if (value is int) return value;
      if (value is String) return int.parse(value);
      throw FormatException('$key must be an int64-compatible value.');
    }
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null) throw FormatException('$key must be an int64 string.');
    return parsed;
  }

  int? optionalInt64(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! String) {
      throw FormatException('$key must be an int64 string.');
    }
    final parsed = int.tryParse(value);
    if (parsed == null && optionalInt64ThrowsOnInvalid) {
      throw FormatException('$key must be an int64 string.');
    }
    return parsed;
  }

  bool requiredBool(String key) {
    final value = source[key];
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  bool? optionalBool(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! bool) throw FormatException('$key must be a boolean.');
    return value;
  }

  double requiredDouble(String key) {
    final value = source[key];
    if (lenientNumbers) {
      if (value is num) return value.toDouble();
      if (value is String) return double.parse(value);
    } else if (value is num) {
      return value.toDouble();
    }
    throw FormatException('$key must be a number.');
  }

  double? optionalDouble(String key) {
    final value = source[key];
    if (value == null) return null;
    if (lenientNumbers) {
      if (value is num) return value.toDouble();
      if (value is String) return double.parse(value);
    } else if (value is num) {
      return value.toDouble();
    }
    throw FormatException('$key must be a number.');
  }

  DateTime requiredUnixDateTime(String key) {
    if (unixZeroIsEpoch) {
      final value = source[key];
      if (value is! String) {
        throw FormatException('$key must be a Unix milliseconds string.');
      }
      final milliseconds = int.tryParse(value);
      if (milliseconds == null || milliseconds < 0) {
        throw FormatException('$key must be a Unix milliseconds string.');
      }
      return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
    }
    final value = optionalUnixDateTime(key);
    if (value == null) throw FormatException('$key is required.');
    return value;
  }

  DateTime? optionalUnixDateTime(String key) {
    final value = source[key];
    if (value == null || value == '') return null;
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds < 0) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    if (milliseconds == 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  DateTime requiredUnixMillisecondsUtc(String key) {
    final millis = requiredInt64(key);
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  Duration? optionalDurationMs(String key) {
    final value = source[key];
    if (value == null || value == 0) return null;
    if (value is! int || value < 0) {
      throw FormatException('$key must be non-negative milliseconds.');
    }
    return Duration(milliseconds: value);
  }

  Uri? optionalHttpsUri(String key) {
    final value = optionalString(key);
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw FormatException('$key must be an HTTPS URL.');
    }
    return uri;
  }

  Map<String, Object?> requiredObject(String key) {
    final value = source[key];
    if (value is! Map) throw FormatException('$key must be an object.');
    return _stringKeyed(value, key);
  }

  Map<String, Object?>? optionalObject(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! Map) throw FormatException('$key must be an object.');
    return _stringKeyed(value, key);
  }

  List<Map<String, Object?>> objectList(String key) {
    final value = source[key];
    if (value == null) {
      if (missingObjectListIsEmpty) return const <Map<String, Object?>>[];
      throw FormatException('$key must be an array.');
    }
    if (value is! List) throw FormatException('$key must be an array.');
    return value
        .map((item) {
          if (item is! Map) throw FormatException('$key must contain objects.');
          return _stringKeyed(item, key);
        })
        .toList(growable: false);
  }

  List<String> stringList(String key) {
    final value = source[key];
    if (value == null) return const <String>[];
    if (value is! List || value.any((item) => item is! String)) {
      throw FormatException('$key must be a string array.');
    }
    return List<String>.unmodifiable(value.cast<String>());
  }
}

Map<String, Object?> _stringKeyed(Map<Object?, Object?> value, String key) {
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw FormatException('$key has a non-string key.');
    }
    result[entry.key! as String] = entry.value;
  }
  return result;
}
