import '../home/home_models.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../pet_care/pet_care_last_at.dart';
import '../pet_care/pet_care_models.dart';
import '../pet_care/pet_care_records_notifier.dart';
import '../store_task/store_task_models.dart';
import 'care_knowledge.dart';
import 'care_messages.dart';
import 'care_models.dart';

/// 「日常护理」分签上的一条护理项：**状态 + 知识 + 配图**。
///
/// 用户口径 2026-10-25：按 `产出文件/日常护理-演示.html` 重做护理分签——7 条同级护理项
/// 各带一枚状态胶囊，排第一的那条挂「建议先做」。状态推导、排序、知识内容三件事
/// 只有这一处实现，护理列表与护理笔记都读它（§16）。
final class CareItemPlan {
  const CareItemPlan({
    required this.category,
    required this.state,
    required this.knowledge,
  });

  final CareCategory category;
  final CareItemState state;
  final CareKnowledge knowledge;

  /// 这一项在列表里有没有可用于排序的到期日。
  bool get hasDue => state.dueAt != null;
}

/// 护理项 → 护理记录的项目；体检 / 疫苗没有记录项（返回 null）。
PetCareKind? careKindOf(CareCategory category) => switch (category) {
  CareCategory.bath || CareCategory.all => PetCareKind.bath,
  CareCategory.nails => PetCareKind.nails,
  CareCategory.ears => PetCareKind.ears,
  CareCategory.dental => PetCareKind.dental,
  CareCategory.deworm => PetCareKind.deworming,
  CareCategory.checkup || CareCategory.vaccine => null,
};

/// [careKindOf] 的反向：护理记录项 → 护理笔记类目。
///
/// 六个护理记录项里有五个能对上护理笔记（洗澡 / 耳部 / 口腔 / 指甲 / 驱虫）；
/// 「梳毛」还没有护理笔记类目，返回 null，调用方回落原版详情页。
CareCategory? careNoteCategoryOf(PetCareKind kind) => switch (kind) {
  PetCareKind.bath => CareCategory.bath,
  PetCareKind.ears => CareCategory.ears,
  PetCareKind.dental => CareCategory.dental,
  PetCareKind.nails => CareCategory.nails,
  PetCareKind.deworming => CareCategory.deworm,
  PetCareKind.brushing => null,
};

/// 年周期项（体检 / 疫苗）的一圈天数：一年。
const int _annualCycleDays = 365;

/// 把当前宠物、护理记录、门店任务、档案提醒拼成**按「建议先做」排好序**的护理项。
///
/// 排序（`spec.behavior.recommendation.order`）：
/// 1. 已超期 —— 按超期天数从大到小；
/// 2. 今天到期；
/// 3. 未到期 —— 按距到期天数从小到大；
/// 4. 没有记录 / 没有日期 —— 排最后，保持原型的固定顺序。
///
/// 1–3 合起来等价于「按到期日升序」，所以这里只比 `dueAt`；没有 `dueAt` 的按
/// [careItemOrder] 的固定顺序收尾。
List<CareItemPlan> careItemPlans({
  required CareFlowMessages messages,
  required HomePet? pet,
  required PetCareRecordsState records,
  required List<StoreTask> storeTasks,
  required List<PetReminder> reminders,
  DateTime? vaccineLastAt,
  required DateTime now,
}) {
  final plans = <CareItemPlan>[
    for (final category in careItemOrder)
      careItemPlanFor(
        category: category,
        messages: messages,
        pet: pet,
        records: records,
        storeTasks: storeTasks,
        reminders: reminders,
        vaccineLastAt: vaccineLastAt,
        now: now,
      ),
  ];
  plans.sort((first, second) {
    final a = first.state.dueAt;
    final b = second.state.dueAt;
    if (a != null && b != null) return a.compareTo(b);
    if (a != null) return -1;
    if (b != null) return 1;
    return careItemOrder
        .indexOf(first.category)
        .compareTo(careItemOrder.indexOf(second.category));
  });
  return plans;
}

/// 单个护理项的状态（护理笔记页直接用这一条）。
CareItemPlan careItemPlanFor({
  required CareCategory category,
  required CareFlowMessages messages,
  required HomePet? pet,
  required PetCareRecordsState records,
  required List<StoreTask> storeTasks,
  required List<PetReminder> reminders,
  DateTime? vaccineLastAt,
  required DateTime now,
}) {
  final kind = careKindOf(category);
  final petId = pet?.petId ?? '';
  // 疫苗没有护理记录项（`kind == null`），「上一次」只来自疫苗本；
  // 体检同样没有记录项，仍按「还没记录」处理。
  final lastAt = kind != null && petId.isNotEmpty
      ? petCareLastAt(
          petId: petId,
          kind: kind,
          records: records,
          storeTasks: storeTasks,
        )
      : category == CareCategory.vaccine
      ? vaccineLastAt
      : null;
  return CareItemPlan(
    category: category,
    state: careItemStateOf(
      messages: messages,
      category: category,
      lastAt: lastAt,
      nextAt: _reminderNextAt(category, reminders),
      now: now,
      remindAfterDays: kind?.remindAfterDays,
      monthsAgoLimitDays: _isAnnual(category) ? _annualCycleDays : null,
    ),
    knowledge: _resolveBreed(
      // 2026-10-27：知识内容按**当前宠物的物种**取——选中的是猫就走猫那一套
      // （用户口径：「选中的猫咪，进入后任务大标题下面的文案全是狗」）。
      careKnowledgeOf(
        category,
        english: messages.isEnglish,
        isCat: pet?.species == HomePetSpecies.cat,
      ),
      category,
      pet,
    ),
  );
}

/// 把知识卡里写死的「狗 / 猫」换成当前宠物的**品种**（没有品种时回退到物种说法）。
///
/// 用户口径 2026-10-29（护理笔记红圈「狗嘴臭不是『狗味』，是牙在报警」）：养宠笔记的
/// 标题不能写泛指的猫 / 狗，要写**当前选中的这只是什么猫、什么狗**。标题里的
/// `{breed}` 由这里换成主品种名；服务端落库的品种带毛色 / 年龄档后缀
/// （`中华田园犬-黑色`、`英国短毛猫-蓝白`），写进句子里只取第一个 `-` 之前的部分。
CareKnowledge _resolveBreed(
  CareKnowledge knowledge,
  CareCategory category,
  HomePet? pet,
) {
  final isCat = pet?.species == HomePetSpecies.cat;
  final breed = _proseBreed(pet?.breed);
  // 没有品种时的兜底说法也要按物种：猫不能填「双层毛的狗」（2026-10-27）；
  // 其余护理项的兜底句仍用物种词（狗 / 猫），与改版前的通用句一致。
  final fallback = switch (category) {
    CareCategory.bath => isCat ? '爱干净的猫' : '双层毛的狗',
    CareCategory.nails => isCat ? '常磨爪的猫' : '运动量大的狗',
    _ => isCat ? '猫' : '狗',
  };
  final label = breed.isEmpty ? fallback : breed;
  return knowledge.copyWith(
    hook: knowledge.hook.replaceAll('{breed}', label),
    breed: knowledge.breed.replaceAll('{breed}', label),
  );
}

/// 品种的**叙述用名**：去掉毛色 / 年龄档后缀（`中华田园犬-黑色` → `中华田园犬`）。
///
/// 只切第一个 `-`：目录里的毛色写成 `-黑色`、英文写成 ` - Blue and White`，主品种名
/// 都在它之前；没有 `-` 的品种（金毛巡回犬 / 萨摩耶）原样返回。写进句子里带着毛色
/// 会读成「中华田园犬-黑色的……」，所以标题 / 品种提醒统一用这个名字。
String _proseBreed(String? breed) {
  final value = breed?.trim() ?? '';
  if (value.isEmpty) return '';
  final main = value.split('-').first.trim();
  return main.isEmpty ? value : main;
}

/// 体检 / 疫苗是「年周期项」：只按记录说「N 个月前做过」，不显示倒计时。
bool _isAnnual(CareCategory category) =>
    category == CareCategory.checkup || category == CareCategory.vaccine;

/// 档案里排的「下次疫苗 / 下次体检」：取最近一条还没办完的提醒。
///
/// 疫苗走 `PetReminderKind.vaccine`，体检走 `checkup`——这是 App 里唯一能拿到
/// 「下一次该什么时候」的真源（护理记录只有「上次」）。
DateTime? _reminderNextAt(CareCategory category, List<PetReminder> reminders) {
  final kind = switch (category) {
    CareCategory.vaccine => PetReminderKind.vaccine,
    CareCategory.checkup => PetReminderKind.checkup,
    _ => null,
  };
  if (kind == null) return null;
  DateTime? earliest;
  for (final reminder in reminders) {
    if (reminder.kind != kind || reminder.isDone) continue;
    final at = reminder.scheduledAt;
    if (earliest == null || at.isBefore(earliest)) earliest = at;
  }
  return earliest;
}
