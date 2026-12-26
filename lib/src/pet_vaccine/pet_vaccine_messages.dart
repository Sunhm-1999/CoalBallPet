import '../config/app_config.dart';
import 'pet_vaccine_models.dart';

/// 疫苗清单与疫苗本的文案目录（页面不散写业务文案，AGENTS §27）。
///
/// 疫苗名、预防的病、接种程序属于编辑内容，放在 `pet_vaccine_catalog.dart`；
/// 这里只放「清单 / 记录 / 日历」这些结构件上的句式。
final class PetVaccineMessages {
  const PetVaccineMessages(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 护理笔记页那块分区标题。
  String get sectionTitle => _english ? 'Vaccines to get' : '要打的疫苗';

  /// 卡头来源说明：`按品种列了 3 种疫苗`。
  ///
  /// 用「种」不用「针」：清单按疫苗**种类**列，猫三联一支本身要打好几针，
  /// 「3 针」会被读成「一共只打 3 次」。品种名已经在上面那条养宠笔记标题里说过，
  /// 卡头不再重复，只交代「这份清单是按品种来的」。
  String planHint(int count) =>
      _english ? '$count vaccines for this breed' : '按品种列了 $count 种疫苗';

  /// 护理笔记「养宠笔记」的标题（疫苗页专用）。
  ///
  /// 用户口径 2026-10-28（红圈「疫苗不是打一次就一劳永逸」）：标题要**带出品种**，
  /// 并直接写出这只宠物最想知道的事——它要打哪几种疫苗。`names` 传清单里的全部
  /// 短名（猫：猫三联、狂犬、猫白血病；狗：四联/六联、狂犬、犬窝咳、钩端），
  /// 与下方清单卡一一对应；必打 / 建议 / 可选的档位由卡片里的胶囊说明。
  ///
  /// 原来的口号（一针不算完）不丢：它由下面那条「幼猫按程序，成年猫核心疫苗
  /// 每 3 年加强」的重点句继续说。
  String planHook(String subject, List<String> names) {
    if (names.isEmpty) return subject;
    final joined = _english ? names.join(', ') : names.join('、');
    return _english ? '$subject vaccines: $joined' : '$subject的疫苗：$joined';
  }

  /// 物种不明的兜底说明。
  String get unknownSpeciesHint => _english
      ? 'Complete the species and breed for a tailored list'
      : '先补齐物种和品种，清单会更贴合它';

  /// 年龄档：`5 个月 · 基础免疫期` / `8 个月 · 首年加强` / `成年猫`；
  /// 没填生日为空串（不占位）。
  ///
  /// 首年加强是 6 个月–1 岁这一段（WSAVA 2024 建议 26 周龄后复种，最晚 1 岁）；
  /// 已经打完基础免疫的幼犬 / 幼猫也落这一档，不再写成还在「基础免疫期」。
  String stageLabel({required bool isCat, required int? ageMonths}) {
    final months = ageMonths;
    if (months == null) return '';
    if (months < 6) {
      return _english
          ? '$months months · primary course'
          : '$months 个月 · 基础免疫期';
    }
    if (months < 12) {
      return _english ? '$months months · first booster' : '$months 个月 · 首年加强';
    }
    if (isCat) return _english ? 'Adult cat' : '成年猫';
    return _english ? 'Adult dog' : '成年犬';
  }

  /// 建议档标签：必打 / 建议 / 可选。
  String requirementLabel(PetVaccineRequirement requirement) =>
      switch (requirement) {
        PetVaccineRequirement.core => _english ? 'Core' : '必打',
        PetVaccineRequirement.recommended => _english ? 'Suggested' : '建议',
        PetVaccineRequirement.optional => _english ? 'Optional' : '可选',
      };

  String get scheduleLabel => _english ? 'Schedule' : '接种程序';

  String get breedNoteLabel => _english ? 'For this breed' : '品种提示';

  /// 进度胶囊：`已记录 1/3`。
  String progressRecorded(int done, int total) =>
      _english ? '$done/$total recorded' : '已记录 $done/$total';

  /// 行内状态：`已接种 · 2026 年 3 月 2 日`。
  ///
  /// 带年份：换医院、隔年再翻回来时，年份是核对疫苗本的必要信息。
  String recordedLine(DateTime day) =>
      _english ? 'Given · ${dateWithYear(day)}' : '已接种 · ${dateWithYear(day)}';

  /// 行内状态：还没记录。
  String get notRecordedLine => _english ? 'Not recorded yet' : '还没记录';

  /// 清单行上那句「点进去就能记」（用户口径 2026-10-29：流程要让小学生都看得懂）。
  ///
  /// 只在**没记录过**的行显示：它同时说明「这一针还没记」和「点进去就能记」，
  /// 用户不用先点开再猜。点一行进的是这一支的详情页（记录按钮在页首）。
  String get notRecordedHint =>
      _english ? 'Not logged yet · tap in to log' : '还没记录 · 点进去记上';

  /// 接种记录列表里的一行（带年份，换医院时更容易对上疫苗本）。
  String dateWithYear(DateTime day) => _english
      ? '${day.year}/${day.month}/${day.day}'
      : '${day.year} 年 ${day.month} 月 ${day.day} 日';

  /// 疫苗本读取失败时的一句提示（清单卡上带「重试」）。
  String get recordsError =>
      _english ? 'Could not load your records.' : '接种记录没读出来';

  String get retry => _english ? 'Retry' : '重试';

  /// 详情页「接种记录」卡里一次都没有时的说明。
  String get emptyRecordsLine => _english
      ? 'No record yet. Log the shots already done so any clinic can find them.'
      : '还没有记录。打过的针记一笔，换医院也不怕找不到。';

  /// 接种记录卡头：`共 2 针`（与「已接种 2 针 / 第 2 针」同一套量词）。
  String timesCounted(int count) => _english ? '$count doses' : '共 $count 针';

  /// 日历月份标题：`2026 年 3 月`（与护理日历同一口径）。
  String calendarMonthTitle(int year, int month) =>
      _english ? '$year/$month' : '$year 年 $month 月';

  List<String> get weekdays => _english
      ? const <String>['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
      : const <String>['日', '一', '二', '三', '四', '五', '六'];

  /// 日历标题：`选择猫三联的接种日期`。
  String recordDateTitle(String vaccineName) =>
      _english ? 'Date of $vaccineName' : '选择$vaccineName的接种日期';

  String get recordDateConfirm => _english ? 'Confirm' : '确认记录';

  /// 疫苗详情页：还没有接种记录（状态卡第一行）。
  ///
  /// 用「还没记录」而不是「未接种」：App 只知道记了几针，不知道这只宠物以前在别处
  /// 打没打过，不能替它下「没接种」的结论。
  String get statusNoneHeadline => _english ? 'Not logged yet' : '还没记录';

  /// 疫苗详情页：还没记录过时下面那句（说明这支疫苗该记、记了有什么用）。
  String get statusNoneMeta => _english
      ? 'Log the shots already done — any clinic can look them up.'
      : '打过的针记一笔，换医院也不怕找不到';

  /// 状态卡第一行（有记录）：`已接种 2 针`。
  ///
  /// 用「针」不用「次」：疫苗本里说的是「第几针」，一次接种就是一针。
  String dosesCount(int doses) =>
      _english ? '$doses doses given' : '已接种 $doses 针';

  /// 状态卡第二行：`上次接种 2026 年 10 月 28 日`。
  String lastDoseLine(DateTime day) =>
      _english ? 'Last dose ${dateWithYear(day)}' : '上次接种 ${dateWithYear(day)}';

  /// 接种记录里的剂次：`第 2 针`。
  String doseLabel(int dose) => _english ? 'Dose $dose' : '第 $dose 针';

  /// 距今天多久：`今天` / `昨天` / `3 天前` / `8 个月前` / `1 年 2 个月前`。
  ///
  /// 疫苗本最常被问的两件事就是「最近一次什么时候」和「隔了多久」，所以页面上每一
  /// 条记录都跟一句相对时间；只按日历日算，不受时区 / 夏令时影响。
  String agoLabel(DateTime day, DateTime now) {
    final from = DateTime.utc(day.year, day.month, day.day);
    final to = DateTime.utc(now.year, now.month, now.day);
    final days = to.difference(from).inDays;
    if (days <= 0) return _english ? 'Today' : '今天';
    if (days == 1) return _english ? 'Yesterday' : '昨天';
    if (days < 7) return _english ? '$days days ago' : '$days 天前';
    var months = (to.year - from.year) * 12 + (to.month - from.month);
    if (to.day < from.day) months -= 1;
    if (months <= 0) return _english ? '$days days ago' : '$days 天前';
    if (months < 12) return _english ? '$months months ago' : '$months 个月前';
    final years = months ~/ 12;
    final rest = months % 12;
    if (rest == 0) return _english ? '$years years ago' : '$years 年前';
    return _english ? '$years yr $rest mo ago' : '$years 年 $rest 个月前';
  }

  /// 页面底部那颗主按钮：`记录接种`。
  ///
  /// 单数主行动——疫苗是一次一次接种，不是每天打卡；点它才进日历选日期。
  String get recordAction => _english ? 'Log a vaccination' : '记录接种';

  /// 提示与日期行里的短日期：`10 月 29 日`（不带年份）。
  String monthDay(DateTime day) =>
      _english ? '${day.month}/${day.day}' : '${day.month} 月 ${day.day} 日';

  /// 同一天重复记录时的提示：`10 月 29 日已经记过了`。
  String alreadyRecordedOn(DateTime day) =>
      _english ? '${monthDay(day)} is already logged' : '${monthDay(day)}已经记过了';

  /// 记录成功弹窗的标题：`记录成功`（2026-11-25 用户口径：记录成功统一中部弹窗）。
  String get recordSavedTitle => _english ? 'Record saved' : '记录成功';

  /// 记录成功弹窗的主按钮：`好的`。
  String get recordSavedConfirm => _english ? 'OK' : '好的';

  /// 记录成功弹窗的正文：`已记录：10 月 29 日打的`。
  String recordedOn(DateTime day) =>
      _english ? 'Logged: given on ${monthDay(day)}' : '已记录：${monthDay(day)}打的';

  /// 疫苗详情页「接种记录」小标题。
  String get historyTitle => _english ? 'Records' : '接种记录';

  /// 说明区小标题：预防什么。
  String get preventsTitle => _english ? 'Protects against' : '预防什么';

  /// 记录行删除按钮的读屏文案。
  String get deleteRecordSemantic => _english ? 'Delete this record' : '删除这条记录';

  String get failed => _english ? 'Could not save. Try again.' : '接种记录保存失败，请重试';

  String get deleted => _english ? 'Record deleted' : '已删除这条接种记录';

  String get deleteFailed =>
      _english ? 'Could not delete. Try again.' : '删除失败，请重试';

  String get deleteTitle => _english ? 'Delete this vaccination?' : '删除这条接种记录？';

  String deleteMessage(String vaccineName, String date) => _english
      ? '$vaccineName · $date will be removed from this pet.'
      : '$vaccineName · $date 会从这只宠物的记录里删掉。';

  String get deleteConfirm => _english ? 'Delete' : '删除';

  String get cancel => _english ? 'Cancel' : '取消';

  String get closeLabel => _english ? 'Close' : '关闭';

  /// 卡底免责：清单是通用程序，不是诊断。
  String get disclaimer => _english
      ? 'Based on common vaccination schedules — follow the vaccine label and your vet.'
      : '清单按常见免疫程序整理，具体以疫苗说明书和医生意见为准。';

  /// 日历日期格读屏文案：`3 月 2 日，已记录 1 针疫苗`。
  String calendarDayLabel(DateTime day, int recordedDoses) {
    final date = _english
        ? '${day.month}/${day.day}'
        : '${day.month} 月 ${day.day} 日';
    if (recordedDoses <= 0) return date;
    return _english
        ? '$date, $recordedDoses vaccine records'
        : '$date，已记录 $recordedDoses 针疫苗';
  }
}
