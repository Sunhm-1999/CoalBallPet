import 'care_archive_models.dart';

/// 快捷记录（「记下一件小事」）的类型约定。
///
/// 记录的 [CareEntry.quickTypeId] 取值：
/// - `null`：不是快捷记录，沿用 [CareEntry.type] 的固定枚举展示；
/// - [careQuickTypeNoneId]：没有类型；
/// - [careQuickTypeDateId]：内置的「约会」；
/// - 其余内置项沿用 [CareEntryType.wireName]；
/// - 其他字符串：用户自定义类型 id（名称快照存在 [CareEntry.quickTypeLabel]）。
const String careQuickTypeNoneId = 'none';
const String careQuickTypeDateId = 'date';

/// 类型选择列表里的内置项，顺序即展示顺序。
const List<String> careQuickBuiltinTypeIds = <String>[
  'vaccine',
  'deworming',
  'medical',
  'medication',
  'grooming',
  careQuickTypeDateId,
];

/// 自定义类型最多 4 个（算上内置 6 个共 10 个可选类型）。
const int careQuickCustomTypeLimit = 4;

/// 自定义类型名称长度上限。
const int careQuickTypeNameMaxLength = 12;

/// 快捷记录类型落到旧枚举 [CareEntryType] 上的值；「约会」与自定义类型都归到
/// `other`，细分展示由 [CareEntry.quickTypeId] 负责。
CareEntryType careQuickEntryType(String quickTypeId) {
  if (quickTypeId == careQuickTypeDateId ||
      quickTypeId == careQuickTypeNoneId) {
    return CareEntryType.other;
  }
  return CareEntryType.fromWireName(quickTypeId) ?? CareEntryType.other;
}

bool careIsQuickBuiltinType(String id) =>
    id == careQuickTypeNoneId || careQuickBuiltinTypeIds.contains(id);
