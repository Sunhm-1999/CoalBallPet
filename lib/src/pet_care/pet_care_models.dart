enum PetCareKind { bath, brushing, ears, dental, nails, deworming }

/// 每类护理的**建议周期上限**（天）：距上次护理超过这个间隔就该提醒「我需要被护理啦」。
///
/// 用户口径 2026-10-13（附「陪他成长 · 日常护理」截图红框）：取的是护理项卡片上
/// `cadence` 文案的**上界**，所以这张表与 `PetCareMessageCatalog` 里的频率文案
/// **必须一起改**，改一处就会让「建议」与「提醒」说出两套口径：
///
/// | 护理项 | 卡面频率文案 | 上限 |
/// |--------|--------------|------|
/// | 洗澡   | 建议每 4-6 周 | 6 周 = 42 天 |
/// | 梳毛   | 平时每周 2-3 次，换毛季每天 | 约 3.5 天 → 4 天 |
/// | 耳部   | 每周检查，按需清洁 | 7 天 |
/// | 口腔   | 尽量每天，至少每周 3 次 | 3 天 |
/// | 指甲   | 每 2 周检查一次 | 14 天 |
/// | 驱虫   | 按药品说明与兽医建议 | 无可量化周期 → 不自动提醒 |
///
/// 驱虫的周期由药品与兽医决定，卡面文案本身没给数字，因此这里不猜一个天数；
/// 这一类只能靠用户在档案日历里排一条预约提醒（见 `PetReminderKind.deworming`）。
extension PetCareKindCadence on PetCareKind {
  int? get remindAfterDays => switch (this) {
    PetCareKind.bath => 42,
    PetCareKind.brushing => 4,
    PetCareKind.ears => 7,
    PetCareKind.dental => 3,
    PetCareKind.nails => 14,
    PetCareKind.deworming => null,
  };
}

/// 距上次护理已经**超过建议周期几天**；不该提醒时返回 null。
///
/// 三种「不提醒」：这一项没有可量化的建议周期（[PetCareKindCadence.remindAfterDays]
/// 为 null）、还没有任何护理记录（没有基准日就不猜），以及还没到周期。
///
/// 按**本地日历日**算（转成 UTC 日期求差），避免夏令时少算一天；
/// [today] 传「当前时刻」即可，只有年月日参与计算（护理项卡片传页面读到的
/// `appClockProvider` 时刻，与卡上「上次 X」同一个时间源）。
int? petCareOverdueDays({
  required PetCareKind kind,
  required DateTime? lastCareAtUtc,
  required DateTime today,
}) {
  final limit = kind.remindAfterDays;
  final last = lastCareAtUtc?.toLocal();
  if (limit == null || last == null) return null;
  final local = today.toLocal();
  final elapsed = DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  final overdue = elapsed - limit;
  return overdue > 0 ? overdue : null;
}

enum PetCareRecordSource { manual, storeCheckIn }

final class PetCareRecord {
  const PetCareRecord({
    required this.petId,
    required this.kind,
    required this.occurredAtUtc,
    required this.source,
    this.storeName = '',
    this.rating,
    this.note = '',
  });

  final String petId;
  final PetCareKind kind;
  final DateTime occurredAtUtc;
  final PetCareRecordSource source;

  /// 到店核销时的门店名（品牌 + 分店）；手动记录为空串。
  final String storeName;

  /// 这次体验的评分（1~5）；未评价为 null。
  ///
  /// 只有 [PetCareKind.bath] 会引导评价，其他护理项恒为 null。
  final int? rating;

  /// 这次体验的一句话备注；没有为空串。
  final String note;

  /// 有效评分：越界或未评价返回 null，避免把脏数据画成 0 星。
  int? get validRating {
    final value = rating;
    if (value == null || value < 1 || value > 5) return null;
    return value;
  }

  PetCareRecord copyWith({String? storeName, int? rating, String? note}) {
    return PetCareRecord(
      petId: petId,
      kind: kind,
      occurredAtUtc: occurredAtUtc,
      source: source,
      storeName: storeName ?? this.storeName,
      rating: rating ?? this.rating,
      note: note ?? this.note,
    );
  }
}

final class PetCareKnowledgeSection {
  const PetCareKnowledgeSection({required this.title, required this.body});

  final String title;
  final String body;
}

final class PetCarePlanItem {
  const PetCarePlanItem({
    required this.kind,
    required this.title,
    required this.summary,
    required this.cadence,
    required this.sections,
  });

  final PetCareKind kind;
  final String title;
  final String summary;
  final String cadence;
  final List<PetCareKnowledgeSection> sections;
}

DateTime? latestPetCareTime(DateTime? first, DateTime? second) {
  if (first == null) return second;
  if (second == null) return first;
  return first.isAfter(second) ? first : second;
}
