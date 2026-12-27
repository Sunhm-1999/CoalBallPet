import '../config/app_config.dart';
import 'care_archive_models.dart';
import 'care_quick_types.dart';

/// 「宠物档案 / 照护日历」的全部用户可见文案（中英双语）。
///
/// 页面、表单、通知与校验提示都从这里取字，不在 UI 里硬编码业务文案。
final class PetArchiveCalendarMessages {
  const PetArchiveCalendarMessages(this.language);

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  // ---------------------------------------------------------------- 入口 / 壳层
  String get archiveTitle => _t('宠物档案', 'Pet archive');
  String get calendarTitle => _t('煤球小日子', 'Meiqiu Moments');
  String get archiveEntryTitle => archiveTitle;
  String get calendarEntryTitle => calendarTitle;
  String get archiveEntryHint =>
      _t('身份卡与五类照护记录', 'Identity card and 5 care modules');
  String get identityEntryLabel => _t('身份证', 'ID card');
  String get identityEntrySemanticLabel =>
      _t('身份证，查看宠物档案', 'ID card, open pet archive');
  String get healthInfoTitle => _t('健康信息', 'Health info');
  String get calendarEntryHint =>
      _t('把毛球一家的小日子，都收在这里', 'All your furballs’ little moments');
  String get localOnlyNote =>
      _t('记录只保存在这台手机上', 'Records stay on this phone only');
  String fieldLabelForDetail(String label) =>
      _en ? label.replaceAll(' (optional)', '') : label.replaceAll('（选填）', '');
  String get timeOnlyLabel => _t('时间', 'Time');
  String costValue(double value) => '¥${value.toStringAsFixed(2)}';
  String get addPetTitle => _t('先添加一只宠物', 'Add a pet first');
  String get addPetHint => _t(
    '有了宠物，才能为它建档和安排照护。',
    'Add a pet before creating an archive or care schedule.',
  );
  String get addPetAction => _t('添加宠物', 'Add pet');
  String get petFallbackName => _t('宠物', 'Pet');
  String get addPetUnavailable => _t(
    '当前无法打开添加宠物，请稍后再试',
    'Adding a pet is not available right now. Please try again.',
  );
  String get changePet => _t('切换宠物', 'Switch pet');
  String get changePetSemantic => _t('切换当前宠物', 'Switch current pet');
  String get retry => _t('重试', 'Retry');
  String get cancel => _t('取消', 'Cancel');
  String get confirm => _t('确认', 'Confirm');
  String get save => _t('保存', 'Save');
  String get saveChanges => _t('保存修改', 'Save changes');
  String get edit => _t('编辑', 'Edit');
  String get delete => _t('删除', 'Delete');
  String get close => _t('关闭', 'Close');
  String get loading => _t('正在加载…', 'Loading…');
  String get loadFailed => _t('加载失败，请重试', 'Could not load. Please try again.');
  String get saveFailed => _t('保存失败，请重试', 'Could not save. Please try again.');
  String get saved => _t('已保存', 'Saved');
  String get deleted => _t('已删除', 'Deleted');
  String get selectDate => _t('选择日期', 'Choose date');
  String get selectTime => _t('选择时间', 'Choose time');
  String get addTime => _t('添加时间', 'Add time');
  String get clearTime => _t('不设时间', 'No time');
  String get allDay => _t('全天', 'All day');
  String get optional => _t('选填', 'optional');
  String get notFilled => _t('未填写', 'Not filled');
  String get pleaseFill => _t('请填写', 'Required');
  String get invalidNumber => _t('请输入有效数字', 'Enter a valid number');
  String get deleteConfirmTitle => _t('确认删除？', 'Delete?');
  String get deleteConfirmMessage => _t('删除后无法恢复。', 'This cannot be undone.');

  // ---------------------------------------------------------------- 时间 / 日期
  static const List<String> _enMonths = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _enMonthsShort = <String>[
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
  ];

  String _two(int value) => value.toString().padLeft(2, '0');

  String monthTitle(int year, int month) =>
      _en ? '${_enMonths[month - 1]} $year' : '$year年$month月';

  String monthShort(DateTime date) =>
      _en ? _enMonthsShort[date.month - 1] : '${date.month}月';

  String weekdayShort(int mondayIndex) {
    const zh = <String>['一', '二', '三', '四', '五', '六', '日'];
    const en = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return _en ? en[mondayIndex] : '周${zh[mondayIndex]}';
  }

  /// 月历 / 周历的星期栏：周日开头，[sundayIndex] 0–6 对应日–六。
  String weekdayHeader(int sundayIndex) {
    const zh = <String>['日', '一', '二', '三', '四', '五', '六'];
    const en = <String>['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return _en ? en[sundayIndex] : zh[sundayIndex];
  }

  String dateShort(DateTime date) => _en
      ? '${_enMonthsShort[date.month - 1]} ${date.day}'
      : '${date.month}/${date.day}';

  String dateShortWithYear(DateTime date) => _en
      ? '${_enMonthsShort[date.month - 1]} ${date.day}, ${date.year}'
      : '${date.year}/${date.month}/${date.day}';

  String dateFull(DateTime date) => _en
      ? '${_enMonths[date.month - 1]} ${date.day}, ${date.year}'
      : '${date.year}年${date.month}月${date.day}日';

  String dateWithWeekday(DateTime date) =>
      '${dateFull(date)} · ${weekdayShort(date.weekday - 1)}';

  String dateShortWithWeekday(DateTime date) => _en
      ? '${_enMonthsShort[date.month - 1]} ${date.day} · ${weekdayShort(date.weekday - 1)}'
      : '${date.month}/${date.day} · ${weekdayShort(date.weekday - 1)}';

  String timeLabel(int minutes) =>
      '${_two(minutes ~/ 60)}:${_two(minutes % 60)}';

  String dateTimeLabel(DateTime date, int? minutes) => minutes == null
      ? dateShort(date)
      : '${dateShort(date)} ${timeLabel(minutes)}';

  String dateTimeFull(DateTime date, int? minutes) => minutes == null
      ? '${dateFull(date)} · $allDay'
      : '${dateFull(date)} ${timeLabel(minutes)}';

  String dayLabel(DateTime date, DateTime today) {
    final diff = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return switch (diff) {
      0 => _t('今天', 'Today'),
      1 => _t('明天', 'Tomorrow'),
      -1 => _t('昨天', 'Yesterday'),
      _ => dateShort(date),
    };
  }

  /// 生日按本地日历算年龄（满月才算一个月）；无生日不猜年龄。
  String ageLabel(DateTime? birthDate, DateTime today) {
    if (birthDate == null) return '';
    var months =
        (today.year - birthDate.year) * 12 + today.month - birthDate.month;
    if (today.day < birthDate.day) months -= 1;
    if (months < 0) return '';
    final years = months ~/ 12;
    final rest = months % 12;
    if (_en) {
      if (years == 0) return '$rest ${rest == 1 ? 'month' : 'months'}';
      if (rest == 0) return '$years ${years == 1 ? 'year' : 'years'}';
      return '$years ${years == 1 ? 'year' : 'years'} $rest ${rest == 1 ? 'month' : 'months'}';
    }
    if (years == 0) return '$rest 个月';
    if (rest == 0) return '$years 岁';
    return '$years 岁 $rest 个月';
  }

  String birthdayLabel(DateTime? birthDate, DateTime today) {
    if (birthDate == null) return birthdayNotFilled;
    final age = ageLabel(birthDate, today);
    return age.isEmpty ? dateFull(birthDate) : '${dateFull(birthDate)} · $age';
  }

  String ageYearsLabel(int years) =>
      _en ? '$years ${years == 1 ? 'year' : 'years'}' : '$years 岁';

  String ageMonthsLabel(int months) =>
      _en ? '$months ${months == 1 ? 'month' : 'months'}' : '$months个月';

  String get birthdayNotFilled => _t('生日未填', 'Birthday not filled');
  String get birthdayLabelText => _t('生日', 'Birthday');

  String sourceAppointmentLabel(DateTime date) => _t(
    '来自 ${dateShort(date)} 的预约',
    'From the ${dateShort(date)} appointment',
  );

  // ---------------------------------------------------------------- 类型 / 状态
  String typeLabel(CareEntryType type) => switch (type) {
    CareEntryType.vaccine => _t('疫苗', 'Vaccine'),
    CareEntryType.deworming => _t('驱虫', 'Deworming'),
    CareEntryType.medical => _t('就医', 'Vet visit'),
    CareEntryType.medication => _t('用药', 'Medication'),
    CareEntryType.weight => _t('体重', 'Weight'),
    CareEntryType.grooming => _t('洗护', 'Grooming'),
    CareEntryType.other => _t('其他', 'Other'),
  };

  String stateLabel(CareEntryState state) => switch (state) {
    CareEntryState.planned => _t('待处理', 'To do'),
    CareEntryState.completed => _t('已完成', 'Done'),
    CareEntryState.cancelled => _t('已取消', 'Cancelled'),
  };

  String get overdueLabel => _t('已过期', 'Overdue');

  String dewormingKindLabel(CareDewormingKind kind) => switch (kind) {
    CareDewormingKind.internal => _t('体内', 'Internal'),
    CareDewormingKind.external => _t('体外', 'External'),
    CareDewormingKind.both => _t('内外同驱', 'Internal + external'),
  };

  String groomingKindLabel(CareGroomingKind kind) => switch (kind) {
    CareGroomingKind.bath => _t('洗澡', 'Bath'),
    CareGroomingKind.grooming => _t('美容', 'Grooming'),
  };

  String entryTitle(CareEntry entry) =>
      _entryTitle(type: entry.type, details: entry.details);

  String seriesTitle(CareSeries series) =>
      _entryTitle(type: series.type, details: series.details);

  String _entryTitle({
    required CareEntryType type,
    required CareEntryDetails details,
  }) {
    final customTitle = details.customTitle.trim();
    if (customTitle.isNotEmpty) return customTitle;
    switch (type) {
      case CareEntryType.vaccine:
        return details.vaccineName.trim().isEmpty
            ? typeLabel(type)
            : details.vaccineName.trim();
      case CareEntryType.deworming:
        if (details.medicineName.trim().isNotEmpty) {
          return details.medicineName.trim();
        }
        return typeLabel(type);
      case CareEntryType.medical:
        return typeLabel(type);
      case CareEntryType.medication:
        return details.medicineName.trim().isEmpty
            ? typeLabel(type)
            : details.medicineName.trim();
      case CareEntryType.weight:
        return typeLabel(type);
      case CareEntryType.grooming:
        return details.groomingKind == null
            ? typeLabel(type)
            : groomingKindLabel(details.groomingKind!);
      case CareEntryType.other:
        return typeLabel(type);
    }
  }

  // ---------------------------------------------------------------- 入口 / 切换
  String get recordOne => _t('记一笔', 'Log now');
  String get bookOne => _t('去预约', 'Book');
  String get bookAppointment => _t('约一次', 'Book an appointment');
  String get recordChooserTitle => _t('想记录什么？', 'What would you like to log?');
  String get recordChooserHint => _t(
    '记下已经发生的，或者约好以后的事。',
    'Log something that happened, or plan something ahead.',
  );
  String get logEntrySubtitle =>
      _t('记录已经发生的照护', 'Log care that already happened');
  String get planEntrySubtitle =>
      _t('预约以后的事，可设提醒', 'Plan ahead with reminders');
  String get chooseTypeTitle => _t('选择类型', 'Choose type');
  String get chooseTypeHint =>
      _t('前五类会进入档案；洗护和其他只在日历里。', 'The first five also go into the archive.');

  // ---------------------------------------------------------------- 档案 / 身份卡
  String get identityCardSemantic =>
      _t('宠物身份卡，点击查看完整资料', 'Pet identity card. Tap to view full profile.');
  String get identityTitle => _t('宠物身份证', 'Pet identity');
  String get identityDetailsTitle => _t('证件资料', 'Identity details');
  String get identityNameLabel => _t('名字', 'Name');
  String get identityAgeLabel => _t('年龄', 'Age');
  String get identityBreedLabel => _t('品种', 'Breed');
  String get identityNameFieldLabel => _t('名字/NAME', 'NAME');
  String get identityAgeFieldLabel => _t('年龄/AGE', 'AGE');
  String get identityBreedFieldLabel => _t('品种/BREED', 'BREED');
  String get identitySexFieldLabel => _t('性别/GENDER', 'GENDER');
  String get identityNeuterFieldLabel => _t('绝育/NEUTER', 'NEUTER');
  String get identityBrandName => _t('煤球宠物', 'Meiqiu Pet');
  String get identityPhotoLabel => _t('照片', 'Photo');
  String get identityPhotoValue => _t('现有宠物头像', 'Current pet avatar');
  String get identitySpeciesBreedLabel => _t('物种 / 品种', 'Species / breed');
  String get identitySexLabel => _t('性别', 'Sex');
  String get identityBirthdayLabel => _t('生日', 'Birthday');
  String get identityNeuterLabel => _t('绝育', 'Neutered');
  String get identityWeightLabel => _t('体重', 'Weight');
  String get identityIssueDateLabel => _t('签发日期/DATE No.', 'ISSUED / DATE No.');
  String get identityIssueDateSemanticLabel => _t('签发日期', 'Date issued');
  String get identityEditAction => _t('编辑资料', 'Edit profile');
  String get identityNeuterEditAction => _t('绝育信息', 'Neutering info');
  String get identityWeightTapHint => _t('查看体重记录', 'View weight records');
  String get missingFieldAction => _t('补充', 'Add');
  String get identitySaved => _t('绝育信息已保存', 'Neutering info saved');
  String identityIssueDateCode(DateTime? date) {
    if (date == null) return notFilled;
    final local = date.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = _two(local.month);
    final day = _two(local.day);
    return '$year$month$day';
  }

  String get neuterDateLabel => _t('绝育日期（选填）', 'Neutering date (optional)');
  String get neuterSheetTitle => _t('绝育信息', 'Neutering info');
  String get neuterSheetHint => _t(
    '只保存在这台手机上，不会改动现有宠物接口。',
    'Stored on this phone only; existing pet data is not changed.',
  );
  String get neuterDateAfterToday =>
      _t('绝育日期不能晚于今天', 'The neutering date cannot be in the future.');
  String get noNeuterDate => _t('未填写日期', 'No date');
  String get clearNeuterDate => _t('清除日期', 'Clear date');
  String neuterStatusLabel(CareNeuterStatus status) => switch (status) {
    CareNeuterStatus.unknown => notFilled,
    CareNeuterStatus.yes => _t('绝育', 'Neutered'),
    CareNeuterStatus.no => _t('未绝育', 'Not neutered'),
  };
  String get sexMale => _t('男', 'Male');
  String get sexFemale => _t('女', 'Female');
  String get sexUnknown => _t('未知', 'Unknown');

  String speciesLabel(HomePetSpeciesLabel species) => switch (species) {
    HomePetSpeciesLabel.cat => _t('猫', 'Cat'),
    HomePetSpeciesLabel.dog => _t('狗', 'Dog'),
    HomePetSpeciesLabel.unknown => notFilled,
  };

  // ---------------------------------------------------------------- 五个模块
  List<CareEntryType> get moduleTypes => const <CareEntryType>[
    CareEntryType.vaccine,
    CareEntryType.deworming,
    CareEntryType.medical,
    CareEntryType.medication,
    CareEntryType.weight,
  ];

  String get latestLabel => _t('最近', 'Latest');
  String get nextLabel => _t('下次', 'Next');
  String get noRecordsYet => _t('还没有记录', 'No records yet');
  String get noUpcomingAppointment => _t('暂无预约', 'No upcoming appointment');
  String get recordEmptyHint =>
      _t('记下第一条，之后查看更方便', 'Log the first one to see it here');
  String moduleTitle(CareEntryType type) => typeLabel(type);
  String moduleEmptyTitle(CareEntryType type) => _t(
    '还没有${typeLabel(type)}记录',
    'No ${typeLabel(type).toLowerCase()} records yet',
  );
  String moduleEmptyHint(CareEntryType type) => _t(
    '点「记一笔」记录已经发生的${typeLabel(type)}。',
    'Tap "Log now" to record a ${typeLabel(type).toLowerCase()} that already happened.',
  );
  String get moduleRecordsTitle => _t('全部记录', 'All records');
  String get moduleWeightTrendTitle => _t('体重变化', 'Weight trend');
  String get weightFirstRecord => _t('首次记录', 'First record');
  String get weightNoPrevious => _t('暂无上次记录', 'No previous record');

  String weightValue(double kg) => '${kg.toStringAsFixed(1)} kg';

  String weightDelta(double delta) {
    final value = delta.toStringAsFixed(1);
    if (delta.abs() < 0.05) {
      return _t('与上次持平', 'Same as last time');
    }
    if (_en) {
      return delta > 0
          ? '$value kg heavier than last time'
          : '${value.substring(1)} kg lighter than last time';
    }
    return delta > 0 ? '比上次 +$value kg' : '比上次 -${value.substring(1)} kg';
  }

  String get weightChartEmpty =>
      _t('记两次体重后，这里会出现折线', 'Log two weights to see a trend line');
  String get weightChartSemantic => _t('体重折线图', 'Weight line chart');
  String get profileWeightTag => _t('资料体重', 'Profile weight');
  String get weightUnrecorded => _t('未记录', 'Not recorded');
  String get weightInvalid => _t(
    '体重请输入 0.1–150.0 之间的数字，最多 1 位小数',
    'Enter a weight between 0.1 and 150.0 kg with at most 1 decimal place',
  );

  // ---------------------------------------------------------------- 日历
  String get expandCalendar => _t('展开日历', 'Expand calendar');
  String get collapseCalendar => _t('收起日历', 'Collapse calendar');
  String get allFilter => _t('全部', 'All');
  String get plansFilter => _t('预约', 'Appointments');
  String get recordsFilter => _t('记录', 'Records');
  String get upcomingTitle => _t('接下来', 'Coming up');
  String get noTodayPlans => _t('今天没有任务呦～', 'No plans for today');
  String get noDayPlans => _t('这一天没有任务呦～', 'No plans for this day');
  String get noTasksHint => _t('点击 + 号创建任务', 'Tap + to create a task');
  String get todayMark => _t('今', 'T');
  String get restDayMark => _t('休', 'Off');
  String get restDaySemantic => _t('法定节假日休息', 'Public holiday');
  String calendarPickerYearLabel(int year) => _en ? '$year' : '$year年';
  String calendarPickerMonthLabel(int month) =>
      _en ? _enMonthsShort[month - 1] : '$month月';
  String calendarPickerDayLabel(int day) => _en ? '$day' : '$day日';
  String get calendarPickerConfirm => _t('确定', 'Done');
  String get noMonthItems => _t('这个月没有事项', 'Nothing scheduled this month');
  String get noMonthItemsHint =>
      _t('记一笔已经发生的，或者约一次以后的照护。', 'Log something that happened, or plan ahead.');
  String get noFilterItems => _t('这个筛选下没有事项', 'Nothing for this filter');
  String get addEntrySemantic => _t('记下一件小事', 'Note something small');
  String get planDotLegend => _t('预约', 'Appointment');
  String get recordDotLegend => _t('记录', 'Record');
  String calendarDaySemantic(
    DateTime date, {
    required bool hasPlan,
    required bool hasRecord,
    bool isRestDay = false,
  }) {
    final parts = <String>[dateWithWeekday(date)];
    if (isRestDay) parts.add(restDaySemantic);
    if (hasPlan) parts.add(plansFilter);
    if (hasRecord) parts.add(recordsFilter);
    return parts.join(_en ? ', ' : '，');
  }

  String get monthHasNoVisibleItems =>
      _t('这个月没有事项', 'Nothing scheduled this month');
  String get noPetsCalendarHint =>
      _t('添加宠物后，就可以记录照护和安排预约。', 'Add a pet to log care and book appointments.');
  String joinNames(Iterable<String> names) => names.join(_en ? ', ' : '、');
  String get assigneeLabel => _t('给谁', 'For');
  String get unassignedPetLabel => _t('家里的小事', 'Home');
  String get householdLabel => _t('家里', 'Home');

  // ---------------------------------------------------------------- 快捷记录
  String get quickAddContentLabel => _t('内容', 'What happened');
  String get quickAddScheduleTab => _t('日程', 'Schedule');

  /// 快捷记录顶部日期时间胶囊的日期描述：前后两天内用今天 / 昨天 / 前天 /
  /// 明天 / 后天，超过两天显示带年份的完整日期。
  String _quickAddDayLabel(
    DateTime date,
    DateTime today, {
    bool lowerCaseRelative = false,
  }) {
    final diff = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    final relative = switch (diff) {
      -2 => _t('前天', 'The day before yesterday'),
      -1 => _t('昨天', 'Yesterday'),
      0 => _t('今天', 'Today'),
      1 => _t('明天', 'Tomorrow'),
      2 => _t('后天', 'The day after tomorrow'),
      _ => null,
    };
    if (relative == null) return dateFull(date);
    if (lowerCaseRelative && _en) {
      return '${relative[0].toLowerCase()}${relative.substring(1)}';
    }
    return relative;
  }

  /// 弹窗顶部浮着的日期时间胶囊：日期取自日历选中日，时间仍是从当前时间起
  /// 一小时；跨零点时结束时间带上次日日期描述。
  String quickAddDateRange(
    DateTime date, {
    required DateTime today,
    required DateTime start,
    required DateTime end,
  }) {
    final startText = timeLabel(start.hour * 60 + start.minute);
    final endText = timeLabel(end.hour * 60 + end.minute);
    final startLabel = _quickAddDayLabel(date, today);
    final separator = _en ? '–' : '~';
    if (isSameLocalDay(start, end)) {
      return '$startLabel $startText$separator$endText';
    }
    final endLabel = _quickAddDayLabel(
      DateTime(date.year, date.month, date.day + 1),
      today,
      lowerCaseRelative: true,
    );
    return '$startLabel $startText$separator$endLabel $endText';
  }

  String get quickTypeNoneLabel => _t('无', 'None');
  String get quickTypeDateLabel => _t('约会', 'Date');

  /// 类型选择列表里某一项的名称；自定义类型从当前列表里取，查不到时回落到「无」。
  String quickTypeOptionLabel(
    String id, {
    Iterable<CareCustomType> customTypes = const <CareCustomType>[],
  }) {
    if (id == careQuickTypeNoneId) return quickTypeNoneLabel;
    if (id == careQuickTypeDateId) return quickTypeDateLabel;
    final builtin = CareEntryType.fromWireName(id);
    if (builtin != null) return typeLabel(builtin);
    for (final type in customTypes) {
      if (type.id == id) return type.name;
    }
    return quickTypeNoneLabel;
  }

  /// 列表 / 详情里展示的事项类型：优先快捷记录所选的类型，旧数据回落到固定枚举。
  String entryTypeLabel(CareEntry entry) {
    final quickTypeId = entry.quickTypeId;
    if (quickTypeId == null) return typeLabel(entry.type);
    if (careIsQuickBuiltinType(quickTypeId)) {
      return quickTypeOptionLabel(quickTypeId);
    }
    final snapshot = entry.quickTypeLabel?.trim() ?? '';
    return snapshot.isEmpty ? quickTypeNoneLabel : snapshot;
  }

  String get quickTypeSheetTitle => _t('选择类型', 'Choose a type');
  String get quickTypeAddAction => _t('新建类型', 'New type');
  String get quickTypeRenameAction => _t('重命名', 'Rename');
  String get quickTypeDeleteAction => _t('删除', 'Delete');
  String get quickTypeRenameTitle => _t('重命名类型', 'Rename type');
  String get quickTypeNameHint => _t('输入类型名称', 'Type name');
  String get quickTypeNameEmptyError =>
      _t('先输入类型名称', 'Enter a type name first');
  String get quickTypeNameTooLongError =>
      _t('名称最多 12 个字', 'Up to 12 characters');
  String get quickTypeNameDuplicateError =>
      _t('已经有同名类型了', 'A type with this name already exists');
  String get quickTypeLimitReached =>
      _t('最多添加 4 个自定义类型', 'You can add up to 4 custom types');
  String get quickTypeNotFoundError =>
      _t('这个类型已经不存在了', 'That type no longer exists');
  String get quickTypeManageSemantic => _t('管理类型', 'Manage type');
  String quickTypeDeleteTitle(String name) =>
      _t('删除「$name」？', 'Delete “$name”?');
  String get quickTypeDeleteBody =>
      _t('已保存的记录会保留原来的类型名称。', 'Saved records keep their original type name.');
  String get quickAddPetsDone => _t('完成', 'Done');
  String get quickAddContentHint =>
      _t('比如：今天去洗澡，记得带上小毛巾…', 'For example: bath day — bring a little towel…');
  String get quickAddTypeLabel => _t('类型', 'Type');
  String get quickAddPetsLabel => _t('给谁做这件事？', 'Who is it for?');
  String get quickAddPetsHint =>
      _t('可以选一只、多只，也可以不选', 'Pick one, several, or none');
  String get quickAddNoPetsHint => _t(
    '还没有宠物，也可以先记成家里的小事',
    'No pets yet — you can still note a little home moment',
  );
  String get quickAddSaveAction => _t('保存', 'Save');
  String get quickAddContentRequired => _t('先写下这件事吧', 'Write something first');

  // ---------------------------------------------------------------- 详情 / 操作
  String get detailTitle => _t('事项详情', 'Care details');
  String get deleteRecordTitle => _t('删除这条记录？', 'Delete this record?');
  String get deleteRecordBody => _t(
    '只会删除这一条记录；其他预约和这个系列的其他场次不受影响。',
    'Only this record will be deleted. Other appointments and future occurrences are kept.',
  );
  String get deleteAppointmentTitle =>
      _t('删除这个预约？', 'Delete this appointment?');
  String get deleteAppointmentBody => _t(
    '预约和它的所有本地提醒会一起删除。',
    'The appointment and all its local reminders will be deleted.',
  );
  String get cancelAppointmentTitle =>
      _t('取消这个预约？', 'Cancel this appointment?');
  String get cancelAppointmentBody => _t(
    '取消后不再提醒，也不会出现在普通列表里。',
    'It will no longer remind you or appear in the usual lists.',
  );
  String get skipOccurrenceTitle => _t('跳过本次？', 'Skip this occurrence?');
  String get skipOccurrenceBody => _t(
    '只跳过这一场，这个重复系列会继续。',
    'Only this occurrence is skipped. The repeating series continues.',
  );
  String get endRepeatTitle => _t('结束重复？', 'End repeating?');
  String get endRepeatBody => _t(
    '只停止生成之后的场次；当前场和之前未处理的过期场次仍留在这里。',
    'Future occurrences stop. This occurrence and earlier overdue ones remain for you to handle.',
  );
  String get deleteSeriesTitle => _t('删除整个系列？', 'Delete the whole series?');
  String get deleteSeriesBody => _t(
    '所有未完成的场次和重复规则会被删除；已完成的记录保留。',
    'All unfinished occurrences and the repeat rule will be deleted. Completed records are kept.',
  );
  String get markCompleteAction => _t('完成', 'Complete');
  String get markCompleteHint => _t(
    '完成这一场，并把同一条事项记入档案',
    'Complete this occurrence and add it to the archive',
  );
  String get editSeriesAction => _t('编辑系列', 'Edit series');
  String get editAppointmentAction => _t('改期 / 编辑', 'Reschedule / edit');
  String get editRecordAction => _t('编辑记录', 'Edit record');
  String get skipOccurrenceAction => _t('跳过本次', 'Skip this time');
  String get cancelAppointmentAction => _t('取消预约', 'Cancel appointment');
  String get endRepeatAction => _t('结束重复', 'End repeating');
  String get deleteSeriesAction => _t('删除系列', 'Delete series');
  String get deleteRecordAction => _t('删除这条记录', 'Delete record');
  String get deleteAppointmentAction => _t('删除预约', 'Delete appointment');
  String get viewInCalendar => _t('在日历里看', 'View in calendar');
  String get bookInCalendar => _t('去日历预约', 'Book in calendar');
  String get seriesEditScopeHint => _t(
    '修改日期、时间、提醒或地点，会应用于这一场及之后所有未完成的场次；已完成和已过期的场次不会被改动。',
    'Changes to date, time, reminders or place apply to this and all later unfinished occurrences. Completed and overdue ones stay unchanged.',
  );
  String get seriesTypeFixedHint =>
      _t('重复系列的类型不能在这里修改。', 'A repeating series keeps its type.');
  String get completedToast =>
      _t('已完成并记入档案', 'Completed and added to the archive');
  String get skippedToast => _t('已跳过本次', 'Skipped this time');
  String get cancelledToast => _t('预约已取消', 'Appointment cancelled');
  String get repeatEndedToast => _t('已结束重复', 'Repeating ended');
  String get seriesDeletedToast => _t('已删除系列', 'Series deleted');
  String get appointmentSaved => _t('预约已保存', 'Appointment saved');
  String get recordSaved => _t('记录已保存', 'Record saved');
  String get entryNotFound =>
      _t('这条事项不存在或已删除', 'This care item no longer exists');
  String get noEntriesForPet => _t('还没有照护事项', 'No care items yet');

  // ---------------------------------------------------------------- 表单字段
  String get recordDateLabel => _t('发生日期', 'Date it happened');
  String get planDateLabel => _t('预约日期', 'Appointment date');
  String get timeLabelText => _t('时间（选填）', 'Time (optional)');
  String get locationLabel => _t('地点 / 门店（选填）', 'Place / store (optional)');
  String get noteLabel => _t('备注（选填）', 'Notes (optional)');
  String get photoLabel => _t('照片（选填，最多 1 张）', 'Photo (optional, up to 1)');
  String get addPhoto => _t('添加照片', 'Add photo');
  String get replacePhoto => _t('更换照片', 'Replace photo');
  String get removePhoto => _t('移除照片', 'Remove photo');
  String get photoLoadFailed => _t('照片无法显示', 'Could not show the photo');
  String get photoPickFailed =>
      _t('没有选择照片或无法读取', 'No photo selected or it could not be read');
  String get photoSaveFailed => _t('照片保存失败', 'Could not save the photo');
  String get photoFallback => _t('照片', 'Photo');
  String get dateFutureForRecordError => _t(
    '发生日期不能晚于今天，请改用日历的「约一次」',
    'The date cannot be in the future. Use "Book an appointment" in the calendar instead.',
  );
  String get dateInPastForPlanError =>
      _t('预约日期不能早于今天', 'The appointment date cannot be in the past.');
  String get endDateBeforeStart =>
      _t('结束日期不能早于开始日期', 'The end date cannot be before the start date.');
  String get vaccineNameLabel => _t('疫苗名称', 'Vaccine name');
  String get doseNumberLabel => _t('第几针（选填）', 'Dose number (optional)');
  String get clinicLabel => _t('医院 / 诊所（选填）', 'Clinic (optional)');
  String get batchNumberLabel => _t('批号（选填）', 'Batch number (optional)');
  String get dewormingKindLabelText => _t('驱虫类型', 'Deworming type');
  String get medicineNameLabel => _t('药名（选填）', 'Medicine name (optional)');
  String get medicineNameRequiredLabel => _t('药名', 'Medicine name');
  String get dosageLabel => _t('剂量（选填）', 'Dosage (optional)');
  String get doctorLabel => _t('医生（选填）', 'Doctor (optional)');
  String get complaintLabel => _t('主诉 / 原因（选填）', 'Concern / reason (optional)');
  String get diagnosisLabel => _t('诊断（选填）', 'Diagnosis (optional)');
  String get prescriptionLabel =>
      _t('处置 / 处方（选填）', 'Treatment / prescription (optional)');
  String get costLabel => _t('费用（选填）', 'Cost (optional)');
  String get usageLabel => _t('用法 / 频次（选填）', 'Usage / frequency (optional)');
  String get medicationEndDateLabel => _t('结束日期（选填）', 'End date (optional)');
  String get weightLabelText => _t('体重（kg，1 位小数）', 'Weight (kg, 1 decimal)');
  String get weightNoteLabel => _t('备注（选填）', 'Notes (optional)');
  String get groomingKindLabelText => _t('洗护类型', 'Grooming type');
  String get groomingKindOptionalLabel =>
      _t('洗护类型（选填）', 'Grooming type (optional)');
  String get customTitleLabel => _t('标题', 'Title');
  String get customTitleOptionalLabel => _t('标题（选填）', 'Title (optional)');
  String get requiredFieldError => _t('请填写', 'Required');
  String get typeRequiredError => _t('请选择类型', 'Choose a type');
  String get stepTitle => _t('补充信息', 'More details');
  String get reminderTitle => _t('提醒', 'Reminders');
  String get repeatTitle => _t('重复', 'Repeat');
  String get saveRecordAction => _t('保存记录', 'Save record');
  String get savePlanAction => _t('保存预约', 'Save appointment');
  String get saveCompleteAction => _t('保存并记入档案', 'Save to archive');
  String formTitle(String base, String type) =>
      _en ? '$base · $type' : '$base · $type';
  String recordFormTitle(CareEntryType type, {String? typeName}) {
    final label = typeName ?? typeLabel(type);
    return _t('记一笔 · $label', 'Log · $label');
  }

  String planFormTitle(CareEntryType type, {String? typeName}) {
    final label = typeName ?? typeLabel(type);
    return _t('约一次 · $label', 'Book · $label');
  }

  String editRecordFormTitle(CareEntryType type, {String? typeName}) {
    final label = typeName ?? typeLabel(type);
    return _t('编辑$label记录', 'Edit ${label.toLowerCase()} record');
  }

  String editAppointmentFormTitle(CareEntryType type, {String? typeName}) {
    final label = typeName ?? typeLabel(type);
    return _t('改期 · $label', 'Reschedule · $label');
  }

  String completeFormTitle(CareEntryType type, {String? typeName}) {
    final label = typeName ?? typeLabel(type);
    return _t('完成 · $label', 'Complete · $label');
  }

  String get editSeriesFormTitle => _t('编辑系列', 'Edit series');
  String get recordDateHelp => _t('只能是今天或更早', 'Today or earlier');
  String get planDateHelp => _t('只能是今天或以后', 'Today or later');

  // ---------------------------------------------------------------- 提醒
  String get remindersEnabledLabel => _t('开启提醒', 'Enable reminders');
  String get reminderOff => _t('未开启提醒', 'Reminders off');
  String get reminderAtTime => _t('到点', 'At the time');
  String get reminderOneHour => _t('提前 1 小时', '1 hour before');
  String get reminderOneDay => _t('提前 1 天', '1 day before');
  String get reminderThreeDays => _t('提前 3 天', '3 days before');
  String get reminderCustom => _t('自定义', 'Custom');
  String reminderCustomDays(int days) => _t('提前 $days 天', '$days days before');
  String get reminderCustomDaysField =>
      _t('自定义提前天数（1–30）', 'Days before (1–30)');
  String get reminderSelectOne =>
      _t('至少选择一个提醒时间', 'Choose at least one reminder time');
  String get reminderTimePassedError => _t(
    '所选的提醒时间都已过去，请调整预约时间或关闭提醒',
    'All selected reminder times have passed. Adjust the appointment time or turn reminders off.',
  );
  String get reminderCustomRange => _t('请输入 1–30 天', 'Enter 1–30 days');
  String get reminderNoTimeNote =>
      _t('未填具体时间，当天 09:00 提醒', 'No time set: remind at 09:00 that day');
  String get reminderPermissionTitle => _t('开启照护提醒', 'Turn on care reminders');
  String get reminderPermissionBody => _t(
    '开启后，系统会在你设置的时间发出本机通知。离线、锁屏或 App 没有打开时也能提醒；只用于照护日程，不会发营销消息。',
    'The system will send local notifications at the times you set, even when offline or the app is closed. They are only for care schedules.',
  );
  String get reminderPermissionContinue => _t('继续并允许通知', 'Continue and allow');
  String get reminderPermissionDenied => _t(
    '预约已保存；通知权限未开启，可在系统设置中开启。',
    'The appointment is saved. Notification permission is off; you can enable it in Settings.',
  );
  String get reminderPermissionGranted => _t('提醒已开启', 'Reminders are on');
  String get openSystemSettings => _t('去系统设置', 'Open Settings');
  String get goSystemSettingsHint => _t(
    '没有通知权限，到点不会提醒。',
    'Without notification permission, reminders cannot fire.',
  );
  String get exactAlarmOffTitle => _t('精确提醒未开启', 'Exact reminders are off');
  String get exactAlarmOffBody => _t(
    '系统未授予精确闹钟权限，提醒可能会晚一点。',
    'The system has not granted exact alarm permission, so reminders may be delayed.',
  );
  String get exactAlarmAllow => _t('去开启精确提醒', 'Allow exact reminders');
  String get permissionPlatformUnavailable => _t(
    '当前平台不支持本地通知',
    'Local notifications are not available on this platform.',
  );
  String get reminderBodyAtTime =>
      _t('预约时间到了，别忘记处理。', 'It is time for this care appointment.');
  String reminderBodyBefore(String offset, String time) =>
      _t('$offset提醒 · $time', '$offset reminder · $time');
  String notificationTitle(String petName, String title) =>
      _t('$petName · $title预约', '$petName · $title appointment');
  String reminderSummary(bool enabled, List<int> minutes) {
    if (!enabled) return reminderOff;
    if (minutes.isEmpty) return reminderOff;
    final labels = minutes.map(reminderOffsetLabel).toList();
    return labels.join(_en ? ', ' : '、');
  }

  String reminderOffsetLabel(int minutes) {
    if (minutes == 0) return reminderAtTime;
    if (minutes == 60) return reminderOneHour;
    if (minutes == 24 * 60) return reminderOneDay;
    if (minutes == 3 * 24 * 60) return reminderThreeDays;
    if (minutes % (24 * 60) == 0) {
      return reminderCustomDays(minutes ~/ (24 * 60));
    }
    if (minutes % 60 == 0) {
      return _t('提前 ${minutes ~/ 60} 小时', '${minutes ~/ 60} hours before');
    }
    return _t('提前 $minutes 分钟', '$minutes minutes before');
  }

  // ---------------------------------------------------------------- 重复
  String recurrenceLabel(CareRecurrenceKind kind, int intervalDays) =>
      switch (kind) {
        CareRecurrenceKind.none => _t('不重复', 'Does not repeat'),
        CareRecurrenceKind.daily => _t('每天', 'Daily'),
        CareRecurrenceKind.weekly => _t('每周', 'Weekly'),
        CareRecurrenceKind.monthly => _t('每月', 'Monthly'),
        CareRecurrenceKind.yearly => _t('每年', 'Yearly'),
        CareRecurrenceKind.everyNDays => _t(
          '每 $intervalDays 天',
          'Every $intervalDays days',
        ),
      };
  String recurrenceChoiceLabel(CareRecurrenceKind kind) =>
      kind == CareRecurrenceKind.everyNDays
      ? _t('每 N 天', 'Every N days')
      : recurrenceLabel(kind, 1);
  String get repeatEndDateField => _t('结束日期（选填）', 'End date (optional)');
  String get repeatEndDateHint =>
      _t('不设置就持续到手动结束', 'Leave empty to keep repeating until stopped');
  String get repeatEveryNDaysField =>
      _t('间隔天数（1–365）', 'Interval in days (1–365)');
  String get repeatEveryNDaysRange => _t('请输入 1–365 天', 'Enter 1–365 days');
  String get repeatEndBeforeStart =>
      _t('结束日期不能早于开始日期', 'The end date cannot be before the first date.');
  String get repeatUntil => _t('至', 'until');
  String get repeatForever => _t('持续', 'ongoing');
  String seriesRepeatSummary(CareSeries series) {
    final label = recurrenceLabel(series.recurrence, series.intervalDays);
    if (series.endDate == null) return '$label · $repeatForever';
    return '$label · $repeatUntil ${dateShortWithYear(series.endDate!)}';
  }

  String get recurrenceLockedHint => _t(
    '重复规则在创建时确定；首版不支持从这里修改周期。',
    'The repeat pattern is set at creation and cannot be changed here in this version.',
  );

  // ---------------------------------------------------------------- 体重图
  String get weightChartDateLabel => _t('日期', 'Date');
  String get weightChangeLabel => _t('变化', 'Change');
  String get closeSheet => _t('关闭', 'Close');

  // ---------------------------------------------------------------- 无障碍 / 语义
  String fieldSemantic(String label, String value) =>
      _en ? '$label: $value' : '$label：$value';
  String get selectDateSemantic => _t('点击选择日期', 'Tap to choose a date');
  String get selectTimeSemantic => _t('点击选择时间', 'Tap to choose a time');
  String get clearDateSemantic => _t('清除日期', 'Clear date');
  String get openReminderSettingsSemantic =>
      _t('打开系统通知设置', 'Open notification settings');
  String get entryActionsSemantic => _t('事项操作', 'Care item actions');
}

/// 物种展示的轻量枚举：让消息目录不必依赖 HomePet 的数据模型，调用方做映射。
enum HomePetSpeciesLabel { dog, cat, unknown }
