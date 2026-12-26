/// 「宠物档案 · 提醒」的领域模型。
///
/// 档案里的提醒来自三处线下服务与照护计划：
/// - 洗澡（`bath`）：护理详情记录一次洗澡后，可把「下次约」排进提醒；
/// - 上课（`schoolLesson`）：学业课程申报通过后，可排「下一节课」；
/// - 门店预约（`storeCare` / `schoolVisit`）：在「日常护理 → 附近门店」或
///   「动作学习 → 周边宠物学校」打完电话后，记下到店时间（用户口径 2026-09-22）；
/// - 疫苗 / 驱虫 / 体检（`vaccine` / `deworming` / `checkup`）：疫苗本与护理计划排出；
/// - `custom`：档案里手动加的一条日程。
///
/// 模型只描述事实（时间 + 业务实体 key），**不带任何用户可见文案**：
/// 标题、副标题一律由 `PetArchiveMessageCatalog` 按 [kind] / [subject] / [storeName]
/// 生成，避免中文硬编码散落在数据层（AGENTS §27/§51）。
library;

import '../pet_care/pet_care_models.dart';

/// 提醒的展示分组：「陪他成长」页的提醒位按分类拆开，两类不混排。
///
/// - [care]：护理类（洗澡 / 疫苗 / 驱虫 / 体检 / 手动待办）→ 只在「日常护理」；
/// - [course]：课程类（正在学的那门课的上课提醒）→ 只在「动作学习」。
enum PetReminderGroup { care, course }

/// 提醒的业务来源。
///
/// 值顺序即展示优先级：越靠前越先出现在「置顶提醒」里（同为待办时）。
enum PetReminderKind {
  schoolLesson,
  schoolVisit,
  bath,
  vaccine,
  deworming,
  storeCare,
  checkup,
  custom;

  /// 这条提醒归哪一类展示（见 [PetReminderGroup]）。
  PetReminderGroup get group => switch (this) {
    PetReminderKind.schoolLesson ||
    PetReminderKind.schoolVisit => PetReminderGroup.course,
    PetReminderKind.bath ||
    PetReminderKind.vaccine ||
    PetReminderKind.deworming ||
    PetReminderKind.storeCare ||
    PetReminderKind.checkup ||
    PetReminderKind.custom => PetReminderGroup.care,
  };
}

/// 这条护理类提醒落在「日常护理」的哪个护理项卡片上。
///
/// 用户口径 2026-09-18：「日常护理」不再摆「备忘录」那张纸，护理类提醒改为落到
/// 对应的护理项卡片上（照片带右上角一枚红点胶囊 + 卡内一行到期/门店）。
///
/// 用户口径 2026-09-22（门店电话预约）：六个护理项都要能在各自的卡片上显示预约。
/// 洗澡与驱虫复用档案页已有的 [PetReminderKind.bath] / [PetReminderKind.deworming]
/// ——这样「档案里排的下次洗澡」和「打电话约的下次洗澡」是**同一条**提醒，不会出现
/// 两条互相打架的下一次；其余四项没有独立的 kind，统一走
/// [PetReminderKind.storeCare]，用 [storeCareSubject] 编码具体护理项。
///
/// 参数是整条提醒而不是 kind：`storeCare` 只有解析 `subject` 才知道落哪张卡。
/// 疫苗 / 体检 / 手写待办在护理项里没有对应卡片（仍留在宠物档案的提醒日历与档案页里），
/// 返回 null 表示这条提醒不往任何卡片上挂。课程类提醒归「动作学习」那张纸，同样返回 null。
PetCareKind? careCardKindOfReminder(PetReminder reminder) =>
    switch (reminder.kind) {
      PetReminderKind.bath => PetCareKind.bath,
      PetReminderKind.deworming => PetCareKind.deworming,
      PetReminderKind.storeCare => parseStoreCareSubject(reminder.subject),
      PetReminderKind.vaccine ||
      PetReminderKind.checkup ||
      PetReminderKind.custom ||
      PetReminderKind.schoolLesson ||
      PetReminderKind.schoolVisit => null,
    };

/// 门店护理预约的 `subject`：护理项机器名（`brushing` / `ears` / `dental` / `nails`）。
///
/// 洗澡与驱虫不走这里（见 [careCardKindOfReminder]），但解析函数对六个护理项都成立，
/// 免得以后口径松动时静默落错卡。
String storeCareSubject(PetCareKind kind) => kind.name;

/// 解析 [storeCareSubject]；格式不认识时返回 null（这条提醒不往卡片上挂）。
PetCareKind? parseStoreCareSubject(String subject) =>
    PetCareKind.values.asNameMap()[subject.trim()];

/// 一款护理项「下一次」的门店预约写进提醒时的两半：`kind` + `subject`。
///
/// 洗澡 / 驱虫复用档案页已有的两个 kind（`bath` / `deworming`，`subject` 为空），
/// 其余四项走 `storeCare` + 护理项。幂等键由 `reminderIdFor` 组合而成，
/// 所以「同一护理项重复预约」是覆盖改期，不会堆出两条。
({PetReminderKind kind, String subject}) storeBookingReminderKey(
  PetCareKind careKind,
) => switch (careKind) {
  PetCareKind.bath => (kind: PetReminderKind.bath, subject: ''),
  PetCareKind.deworming => (kind: PetReminderKind.deworming, subject: ''),
  PetCareKind.brushing ||
  PetCareKind.ears ||
  PetCareKind.dental ||
  PetCareKind.nails => (
    kind: PetReminderKind.storeCare,
    subject: storeCareSubject(careKind),
  ),
};

/// 提醒的生命周期状态。
///
/// - [pending]：待办，参与置顶卡与日历圆点；
/// - [done]：已处理（去洗过 / 上过课 / 打过针），从置顶卡消失，日历上仍留痕；
/// - [cancelled]：用户主动取消或不再提醒，不再出现在任何提醒视图。
enum PetReminderStatus { pending, done, cancelled }

/// 一条宠物提醒（不可变）。
final class PetReminder {
  const PetReminder({
    required this.reminderId,
    required this.petId,
    required this.kind,
    required this.scheduledAt,
    this.subject = '',
    this.storeName = '',
    this.title = '',
    this.pinned = true,
    this.status = PetReminderStatus.pending,
    this.createdAtMs = 0,
    this.doneAtMs = 0,
    this.pinnedAtMs = 0,
  });

  /// 幂等键：同一业务实体只有一条提醒，重复排期覆盖而不是追加。
  ///
  /// 由 [reminderIdFor] 生成，形如 `bath:<petId>`、`schoolLesson:<petId>:<courseKey>:1`。
  final String reminderId;

  final String petId;
  final PetReminderKind kind;

  /// 提醒时刻（本地时间，精确到分钟）。
  final DateTime scheduledAt;

  /// 业务实体 key（课程 key 等稳定机器码）；为空表示该提醒不带实体。
  final String subject;

  /// 关联门店名；为空表示没有门店（手动排的日程）。
  final String storeName;

  /// 用户自己写的标题（备忘录的编辑弹层里改）；为空表示用 [kind] 的默认叫法。
  final String title;

  /// 是否置顶到「陪他成长」页；关闭后只留在档案日历里。
  final bool pinned;

  final PetReminderStatus status;

  /// 创建时刻（epoch 毫秒）；仅用于稳定排序，不参与业务判定。
  final int createdAtMs;

  /// 打勾时刻（epoch 毫秒）；0 表示没在这张备忘录上打过勾（未完成，或旧数据）。
  final int doneAtMs;

  /// 手动置顶时刻（epoch 毫秒）；0 表示没手动置顶（用户口径 2026-09-17：
  /// 备忘录每行的「置顶」把这条排到最前，越大越靠前，可取消）。
  final int pinnedAtMs;

  bool get isPending => status == PetReminderStatus.pending;

  /// 是否已经打过勾（去过 / 上过课 / 打过针）。
  bool get isDone => status == PetReminderStatus.done;

  /// 是否被手动置顶到备忘录最前。
  bool get isManuallyPinned => pinnedAtMs > 0;

  /// 是否参与「陪他成长」页对应分类的提醒卡
  /// （护理类进「日常护理」，课程类进「动作学习」，见 [PetReminderGroup]）。
  bool get showsOnTaskCenter => isPending && pinned;

  /// 是否在 [now] 这一天从备忘录上打过勾。
  ///
  /// 打勾**不立刻从纸上消失**：当天仍留一行勾，第二天才落下去（用户口径
  /// 2026-09-17：备忘录要能看出"哪几件做了、哪几件还没做"）。
  bool isTickedOn(DateTime now) {
    if (!isDone || doneAtMs <= 0) return false;
    final ticked = DateTime.fromMillisecondsSinceEpoch(doneAtMs).toLocal();
    return ticked.year == now.year &&
        ticked.month == now.month &&
        ticked.day == now.day;
  }

  /// 距提醒还有多少天：今天为正数 0，已过期为负数。
  ///
  /// 按自然日相减，避免「今晚 23:00」被算成「明天」。
  int daysFrom(DateTime now) {
    final from = DateTime(now.year, now.month, now.day);
    final to = DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day);
    return to.difference(from).inDays;
  }

  /// 同一天（自然日）判断。
  bool isOnCalendarDay(DateTime day) =>
      scheduledAt.year == day.year &&
      scheduledAt.month == day.month &&
      scheduledAt.day == day.day;

  PetReminder copyWith({
    PetReminderKind? kind,
    DateTime? scheduledAt,
    String? subject,
    String? storeName,
    String? title,
    bool? pinned,
    PetReminderStatus? status,
    int? createdAtMs,
    int? doneAtMs,
    int? pinnedAtMs,
  }) {
    return PetReminder(
      reminderId: reminderId,
      petId: petId,
      kind: kind ?? this.kind,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      subject: subject ?? this.subject,
      storeName: storeName ?? this.storeName,
      title: title ?? this.title,
      pinned: pinned ?? this.pinned,
      status: status ?? this.status,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      doneAtMs: doneAtMs ?? this.doneAtMs,
      pinnedAtMs: pinnedAtMs ?? this.pinnedAtMs,
    );
  }

  /// 改写备忘录编辑弹层里的三项：到期时间 / 门店 / 标题。
  ///
  /// 这三位允许被改成空（门店与标题都能清掉），而 [copyWith] 把 `null` 当"不改"、
  /// 空串当不改，清不掉，所以这里按字段直接构造。
  PetReminder edited({
    required DateTime scheduledAt,
    required String storeName,
    required String title,
  }) {
    return PetReminder(
      reminderId: reminderId,
      petId: petId,
      kind: kind,
      scheduledAt: scheduledAt,
      subject: subject,
      storeName: storeName,
      title: title,
      pinned: pinned,
      status: status,
      createdAtMs: createdAtMs,
      doneAtMs: doneAtMs,
      pinnedAtMs: pinnedAtMs,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'reminderId': reminderId,
    'petId': petId,
    'kind': kind.name,
    'scheduledAt': scheduledAt.toIso8601String(),
    'subject': subject,
    'storeName': storeName,
    'title': title,
    'pinned': pinned,
    'status': status.name,
    'createdAtMs': createdAtMs,
    'doneAtMs': doneAtMs,
    'pinnedAtMs': pinnedAtMs,
  };

  /// 解析一条持久化记录；字段不合法时返回 null，由仓库整体跳过该条。
  static PetReminder? fromJson(Map<String, Object?> json) {
    final reminderId = json['reminderId']?.toString() ?? '';
    final petId = json['petId']?.toString() ?? '';
    if (reminderId.isEmpty || petId.isEmpty) return null;
    final kind =
        PetReminderKind.values.asNameMap()[json['kind']?.toString() ?? ''] ??
        PetReminderKind.custom;
    final status =
        PetReminderStatus.values.asNameMap()[json['status']?.toString() ??
            ''] ??
        PetReminderStatus.pending;
    final scheduledAt = DateTime.tryParse(
      json['scheduledAt']?.toString() ?? '',
    );
    if (scheduledAt == null) return null;
    return PetReminder(
      reminderId: reminderId,
      petId: petId,
      kind: kind,
      scheduledAt: scheduledAt.toLocal(),
      subject: json['subject']?.toString() ?? '',
      storeName: json['storeName']?.toString() ?? '',
      // 旧数据没有这两位：没有自定义标题、没有手动置顶。
      title: json['title']?.toString() ?? '',
      pinned: json['pinned'] is bool ? json['pinned']! as bool : true,
      status: status,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      // 旧数据没有这个字段：当作"没打过勾"，不影响既有完成态。
      doneAtMs: (json['doneAtMs'] as num?)?.toInt() ?? 0,
      pinnedAtMs: (json['pinnedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 生成提醒幂等键：同一业务实体重复排期时覆盖同一条。
String reminderIdFor({
  required String petId,
  required PetReminderKind kind,
  String subject = '',
}) {
  final base = '${kind.name}:$petId';
  return subject.isEmpty ? base : '$base:$subject';
}

/// 上课提醒的 `subject` 编码：`<courseKey>#<第几节>`。
///
/// 课程 key 本身可能含 `.`（如 `primary.selfCare`），所以用 `#` 而不是 `:` 分隔，
/// 避免与 [reminderIdFor] 里的层级分隔符打架。
String schoolLessonSubject(String courseKey, int lessonIndex) =>
    '$courseKey#$lessonIndex';

/// 解析上课提醒的 `subject`；格式不对时返回 null。
({String courseKey, int lessonIndex})? parseSchoolLessonSubject(
  String subject,
) {
  final separator = subject.lastIndexOf('#');
  if (separator <= 0 || separator == subject.length - 1) return null;
  final lessonIndex = int.tryParse(subject.substring(separator + 1));
  if (lessonIndex == null || lessonIndex < 1) return null;
  return (courseKey: subject.substring(0, separator), lessonIndex: lessonIndex);
}

/// 待办提醒排序：先按时间，再按 [PetReminderKind] 声明顺序，最后按创建时刻，
/// 保证同一批数据每次渲染顺序稳定（列表动画/测试断言不会随机抖动）。
int comparePetReminders(PetReminder a, PetReminder b) {
  final byTime = a.scheduledAt.compareTo(b.scheduledAt);
  if (byTime != 0) return byTime;
  final byKind = a.kind.index.compareTo(b.kind.index);
  if (byKind != 0) return byKind;
  return a.createdAtMs.compareTo(b.createdAtMs);
}

/// **备忘录**上的排序（用户口径 2026-09-17：行内「置顶」把这条排到最前）。
///
/// 与 [comparePetReminders] 的差别只有一条：用户手动置顶过的在前（越近置顶的越靠
/// 前，可取消），其余仍按时间 / 种类 / 创建时刻排。档案日历等其它视图不受影响。
int compareMemoReminders(PetReminder a, PetReminder b) {
  final byPin = b.pinnedAtMs.compareTo(a.pinnedAtMs);
  if (byPin != 0) return byPin;
  return comparePetReminders(a, b);
}
