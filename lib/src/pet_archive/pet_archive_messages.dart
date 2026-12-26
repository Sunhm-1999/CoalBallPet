import '../config/app_config.dart';
import '../pet_care/pet_care_messages.dart';
import 'pet_reminder_models.dart';

/// 宠物提醒全部用户可见文案的单一目录（中英双语）。
///
/// 备忘录卡、护理项卡片上的预约信息、提醒日历与排期 / 编辑弹层都用这里出文案，
/// 组件里不出现硬编码业务文案（AGENTS §27）。护理项名、课程名分别复用各自的既有
/// 目录，不在这里再抄一份（AGENTS §57/§59）。
final class PetArchiveMessageCatalog {
  const PetArchiveMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 旧版动作学习入口已下线，历史课程提醒仍保留一个不暴露内部机器码的通用名。
  String _courseTitle(String _) => _t('训练课程', 'Training course');

  String _t(String zh, String en) => _english ? en : zh;

  /// 返回键的完整无障碍语义：中文「返回 + 目标页展示名」，英文 `Back to + 目标`。
  ///
  /// 目标页展示名由调用页从自己的目录取（「陪他成长」的返回键读的是「我的」），
  /// 这里只负责前缀，避免「返回」被硬编码在页面里。
  String backToSemantic(String destination) =>
      _t('返回$destination', 'Back to $destination');

  // ---------- 提醒 ----------

  /// 提醒卡的抬头：就是一张最通用的「备忘录」（用户口径 2026-09-17：
  /// 通用说法最贴合大众，不做"我替你记着 N 件"这类人称化标题）。
  String get memoTitle => _t('备忘录', 'Memo');

  /// 条尾那行小字：这条提醒是主人自己哪一步排出来的。
  String memoSourceNote(PetReminderKind kind) => switch (kind) {
    PetReminderKind.bath => _t('你约的', 'You booked it'),
    PetReminderKind.storeCare => _t('你约的', 'You booked it'),
    PetReminderKind.schoolVisit => _t('你约的', 'You booked it'),
    PetReminderKind.schoolLesson => _t('你排的课', 'Your lesson'),
    PetReminderKind.vaccine => _t('你记的', 'You noted it'),
    PetReminderKind.deworming => _t('你记的', 'You noted it'),
    PetReminderKind.checkup => _t('你记的', 'You noted it'),
    PetReminderKind.custom => _t('你写的', 'You wrote it'),
  };

  /// 方框（打勾办完）的语义标签：用主人自己的话说这一天办好了。
  String memoDoneSemantic(PetReminderKind kind) => switch (kind) {
    PetReminderKind.bath => _t('洗过了', 'Bath done'),
    PetReminderKind.storeCare => _t('做过了', 'Service done'),
    PetReminderKind.schoolVisit => _t('去过了', 'Visit done'),
    PetReminderKind.schoolLesson => _t('上过了', 'Lesson done'),
    PetReminderKind.vaccine => _t('打过了', 'Vaccine done'),
    PetReminderKind.deworming => _t('驱过了', 'Deworming done'),
    PetReminderKind.checkup => _t('查过了', 'Check-up done'),
    PetReminderKind.custom => _t('办好了', 'To-do done'),
  };

  /// 卡片上的日历入口：备忘录是"翻"出来的，不用日历弹层那套「看日历」措辞。
  String get memoCalendarAction => _t('翻日历', 'Calendar');

  /// 每行右侧那枚「⋯」菜单的语义标签。
  String get memoMenuSemantic => _t('更多操作', 'More actions');

  /// 行首那枚方框（打勾办完）的无障碍说法：打勾 / 撤销打勾（用户口径
  /// 2026-09-17 二次调整：打勾从「⋯」菜单挪到行首方框，点一下就能办完）。
  String get memoMarkDone => _t('标记完成', 'Mark done');
  String get memoMarkUndone => _t('撤销完成', 'Mark not done');

  /// 每行右侧那枚「⋯」里的三个动作。
  ///
  /// 用户口径 2026-09-17 二次调整：菜单不再重复「完成」（打勾走行首方框），
  /// 剩下的三个动作改用一句话说清「点了会发生什么」，不再只写两个字的动词。
  String get memoEditAction => _t('编辑这条', 'Edit');
  String get memoHideAction => _t('从备忘录收起', 'Remove from memo');
  String get memoHideHint =>
      _t('档案日历里还留着，想找随时能翻回来', 'Kept in the calendar, easy to find again');
  String get memoPinAction => _t('置顶到最前', 'Pin to top');
  String get memoUnpinAction => _t('取消置顶', 'Unpin');
  String get memoPinHint => _t('这条排在备忘录第一条', 'Shows first in the memo');
  String get memoUnpinHint => _t('回到按时间排', 'Back to time order');
  String get memoEditHint =>
      _t('改标题、门店或到期时间', 'Change the title, store or due time');

  /// 备忘录条数超过一屏时，纸尾那条整宽的「展开全部 · 还有 N 条」。
  String memoShowAll(int rest) =>
      _t('展开全部 · 还有 $rest 条', 'Show all · $rest more');
  String get memoCollapse => _t('收起', 'Collapse');

  // ---------- 护理项卡片上的「预约信息」（用户口径 2026-09-18） ----------
  //
  // 「日常护理」不再摆备忘录那张纸：护理类提醒落到对应的护理项卡片上——照片带
  // 右上角一枚红点胶囊写「预约信息」，卡内一行写清到期时间与门店；胶囊点开就是
  // 原来那张纸上的四个动作（办完 / 编辑 / 从卡片收起 / 翻日历）。

  /// 卡片照片带右上角那枚红点胶囊的文案。
  String get careBookingBadge => _t('预约信息', 'Booking');

  /// 卡内那行预约细节：紧凑的到期时间 + 门店（没有门店就只有时间）。
  ///
  /// 卡片一行只有半个卡宽（320dp 上约 80dp 文字宽度），写不下完整日期与星期：
  /// 今天 / 明天用大白话，已过期只写「已过 N 天」（红点已经在提示这条排期过期了），
  /// 其余写「10/1 10:00」这样的月日 + 时刻（与卡内「上次 9/4」同一套数字写法）。
  /// 写全的口径留给 [careBookingDetail]（胶囊点开的弹层里），提醒日历仍用
  /// [memoDue]。
  String careBookingLine(PetReminder reminder, DateTime now) =>
      _withStore(reminder, _compactDue(reminder.scheduledAt, now));

  /// 胶囊弹开的弹层里那一行：写全的到期时间（带星期 / 年月）+ 门店。
  String careBookingDetail(PetReminder reminder, DateTime now) =>
      _withStore(reminder, memoDue(reminder.scheduledAt, now));

  /// 紧凑到期表现（见 [careBookingLine]）。
  String _compactDue(DateTime scheduledAt, DateTime now) {
    final time = '${_two(scheduledAt.hour)}:${_two(scheduledAt.minute)}';
    return switch (_dayDiff(now, scheduledAt)) {
      0 => _t('今天 $time', 'Today $time'),
      1 => _t('明天 $time', 'Tomorrow $time'),
      final days when days < 0 => _t('已过 ${-days} 天', '${-days} days ago'),
      _ => '${scheduledAt.month}/${scheduledAt.day} $time',
    };
  }

  /// 到期表现 + 门店；没有门店时只有到期表现。
  String _withStore(PetReminder reminder, String due) {
    return _withStoreName(due, reminder.storeName);
  }

  /// 门店预约刚写进提醒时，弹层里那行「10月1日 10:00 · 极宠家」。
  ///
  /// 前两个字「已记下」由门店文案目录补上（见 `StoreTaskMessageCatalog.storeSheetBooked`），
  /// 这里只出「时间 · 门店」这一段，与卡片上的 [careBookingLine] 同一套写法。
  String storeVisitLine(DateTime scheduledAt, String storeName) =>
      _withStoreName(dateTimeLabel(scheduledAt), storeName);

  String _withStoreName(String line, String storeName) {
    final store = storeName.trim();
    return store.isEmpty ? line : '$line · $store';
  }

  /// 打完勾那一行的状态字（复用打勾的无障碍说法：洗过了 / 驱过了 / …）。
  String memoDoneLabel(PetReminderKind kind) => memoDoneSemantic(kind);

  /// 条尾的**记录时间**：这条提醒是哪一天几点记下来的。
  ///
  /// 用户口径 2026-09-17：把原先「你记的 / 你约的」那几个字换成准确的记录时间。
  /// 不是今年的补上中文年份；旧数据没有创建时刻（`createdAtMs <= 0`）时返回空串，
  /// 由卡片回退到 [memoSourceNote] 的来源小字。
  String memoRecordedAt(PetReminder reminder, DateTime now) {
    final createdAtMs = reminder.createdAtMs;
    if (createdAtMs <= 0) return '';
    final at = DateTime.fromMillisecondsSinceEpoch(createdAtMs).toLocal();
    final time = '${_two(at.hour)}:${_two(at.minute)}';
    final stamp = at.year == now.year
        ? '${shortDate(at)} $time'
        : (_english
              ? '${_monthShort(at.month)} ${at.day}, ${at.year} $time'
              : '${at.year}年${at.month}月${at.day}日 $time');
    return _t('$stamp 记的', 'Recorded $stamp');
  }

  /// 编辑弹层的标题与三个字段。
  String get memoEditTitle => _t('编辑提醒', 'Edit reminder');
  String get memoEditNameLabel => _t('标题', 'Title');
  String get memoEditNameHint => _t('留空就用默认叫法', 'Empty keeps the default');

  /// 自定义提醒 / 记录标题命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 判定口径见 `data/content_safety.dart` 的 `shortNameContainsSensitive`；
  /// 服务端 `user_rpc` 的提醒创建 / 更新用同一套词表独立判定。
  String get memoEditNameSensitive => _t(
    '标题包含敏感词，请重新填写',
    'That title contains blocked words. Please pick another one',
  );
  String get memoEditStoreLabel => _t('门店', 'Store');
  String get memoEditStoreHint => _t('例如：极宠家 · 天元西路店', 'e.g. the store name');
  String get memoEditDueLabel => _t('到期时间', 'Due');
  String get memoEditSave => _t('保存', 'Save');
  String get memoEditCancel => _t('取消', 'Cancel');
  String get memoEdited => _t('已更新这条提醒', 'Reminder updated');
  String get memoHidden => _t('已从备忘录收起', 'Hidden from the memo');
  String get memoPinned => _t('已置顶到最前', 'Pinned to the top');
  String get memoUnpinned => _t('已取消置顶', 'Unpinned');

  /// 提醒卡里的到期表现：备忘录写的是**具体日期**，只有临期才换成人话
  /// （今天 / 明天 / 已过 N 天），不做「还有 15 天」这种系统倒计时。
  ///
  /// 提醒日历弹层仍用 [reminderDue]，两处口径各自独立。
  String memoDue(DateTime scheduledAt, DateTime now) {
    final days = _dayDiff(now, scheduledAt);
    final time = '${_two(scheduledAt.hour)}:${_two(scheduledAt.minute)}';
    if (days == 0) return _t('今天 $time', 'Today $time');
    if (days == 1) return _t('明天 $time', 'Tomorrow $time');
    final stamp = _english
        ? '${memoWeekday(scheduledAt)}, ${dateTimeLabel(scheduledAt)}'
        : '${shortDate(scheduledAt)} ${memoWeekday(scheduledAt)} $time';
    if (days < 0) {
      return _t('$stamp · 已过 ${-days} 天', '$stamp · ${-days} days ago');
    }
    return stamp;
  }

  /// 星期几；与日历同一套叫法（中文加「周」，英文直接用缩写）。
  String memoWeekday(DateTime time) {
    final name = weekdays[time.weekday % 7];
    return _english ? name : '周$name';
  }

  String reminderTitle(PetReminder reminder) {
    // 自己写过标题就用它（备忘录的编辑弹层改的就是这一行字）。
    if (reminder.title.isNotEmpty) return reminder.title;
    final subject = reminder.subject;
    return switch (reminder.kind) {
      PetReminderKind.bath =>
        reminder.storeName.isEmpty
            ? _t('下次洗澡', 'Next bath')
            : _t('去${reminder.storeName}洗澡', 'Bath at ${reminder.storeName}'),
      PetReminderKind.schoolLesson => _t(
        '上「${_courseTitle(_lessonCourseKey(subject))}」第 ${_lessonIndex(subject)} 节',
        'Lesson ${_lessonIndex(subject)} of "${_courseTitle(_lessonCourseKey(subject))}"',
      ),
      // 门店电话约好的训练机构时间（用户口径 2026-09-22）。
      PetReminderKind.schoolVisit =>
        reminder.storeName.isEmpty
            ? _t('去宠物学校上课', 'Training school visit')
            : _t(
                '去${reminder.storeName}上课',
                'Training at ${reminder.storeName}',
              ),
      PetReminderKind.vaccine =>
        reminder.storeName.isEmpty
            ? _t('打疫苗', 'Vaccination')
            : _t(
                '去${reminder.storeName}打疫苗',
                'Vaccination at ${reminder.storeName}',
              ),
      PetReminderKind.deworming => _t('该驱虫了', 'Deworming due'),
      // 门店电话约好的护理项时间（洗澡 / 驱虫走上面两个 kind，不会到这里）。
      PetReminderKind.storeCare =>
        reminder.storeName.isEmpty
            ? _t(
                '预约${_storeCareLabel(subject)}',
                '${_storeCareLabel(subject)} booking',
              )
            : _t(
                '去${reminder.storeName}做${_storeCareLabel(subject)}',
                '${_storeCareLabel(subject)} at ${reminder.storeName}',
              ),
      PetReminderKind.checkup => _t('体检', 'Health check'),
      PetReminderKind.custom => _t('待办', 'To-do'),
    };
  }

  /// `storeCare` 提醒的护理项叫法：复用护理目录的同一条口径（AGENTS §57），
  /// 不在这里另抄一份。`subject` 不认识时回退到泛称，不回显机器码。
  String _storeCareLabel(String subject) {
    final careKind = parseStoreCareSubject(subject);
    return careKind == null
        ? _t('护理', 'care')
        : PetCareMessageCatalog(language).careKindLabel(careKind);
  }

  String reminderDue(DateTime scheduledAt, DateTime now) {
    final days = _dayDiff(now, scheduledAt);
    if (days == 0) return _t('今天', 'Today');
    if (days == 1) return _t('明天', 'Tomorrow');
    if (days > 1) return _t('还有 $days 天', 'In $days days');
    return _t('已过 ${-days} 天', '${-days} days ago');
  }

  String get reminderDoneAction => _t('已处理', 'Done');
  String get reminderCancelAction => _t('不再提醒', 'Dismiss');
  String get reminderPinAction => _t('置顶', 'Pin');
  String get reminderUnpinAction => _t('取消置顶', 'Unpin');
  String get reminderActionFailed =>
      _t('操作没有成功，请再试一次', 'That did not work, try again');

  String get calendarTitle => _t('提醒日历', 'Reminder calendar');
  String calendarMonthTitle(int year, int month) =>
      _t('$year 年 $month 月', '$year/$month');
  List<String> get weekdays => _english
      ? const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
      : const ['日', '一', '二', '三', '四', '五', '六'];

  /// 日历日期格的语义标签（复用完整日期文案，避免两处各写一套）。
  String calendarDayLabel(DateTime date) => dateLabel(date);
  String get calendarDayEmpty => _t('这天没有安排', 'Nothing scheduled');
  String get reminderDateConfirm => _t('就定这天', 'Set reminder');
  String get reminderTimeTitle => _t('时间', 'Time');

  /// 分钟级时间滚轮的两个读屏标签（见 `showPetArchiveDateSheet(withMinutes: true)`）。
  String get reminderHourLabel => _t('小时', 'Hour');
  String get reminderMinuteLabel => _t('分钟', 'Minute');

  // ---------- 工具 ----------

  String dateLabel(DateTime time) => _english
      ? '${_monthShort(time.month)} ${time.day}, ${time.year}'
      : '${time.year}年${time.month}月${time.day}日';

  String shortDate(DateTime time) =>
      _english ? '${time.month}/${time.day}' : '${time.month}月${time.day}日';

  String dateTimeLabel(DateTime time) => _english
      ? '${shortDate(time)} ${_two(time.hour)}:${_two(time.minute)}'
      : '${shortDate(time)} ${_two(time.hour)}:${_two(time.minute)}';

  /// 排课主题（`primary.selfCare#1`）→ 课程 key / 节次。
  static String _lessonCourseKey(String subject) =>
      parseSchoolLessonSubject(subject)?.courseKey ?? subject;

  static int _lessonIndex(String subject) =>
      parseSchoolLessonSubject(subject)?.lessonIndex ?? 1;

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _monthShort(int month) => const <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][(month - 1).clamp(0, 11)];

  static int _dayDiff(DateTime from, DateTime to) {
    final a = DateTime(from.year, from.month, from.day);
    final b = DateTime(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }
}
