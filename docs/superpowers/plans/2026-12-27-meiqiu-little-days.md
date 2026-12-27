# 煤球小日子 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把按宠物过滤的照护日历改成「煤球小日子」：周/月视图日历、全宠物汇总、零到多只宠物关联的快捷记录底部弹窗。

**Architecture:** 事项模型从单个 `petId` 扩展为不可变 `petIds`，保留旧字段的只读兼容并兼容旧本机 JSON；日历查询支持全宠物，档案仍按单只筛选。页面状态只负责选中日与周/月展示；数据写入统一走 Riverpod 的 `CareArchiveNotifier`。弹窗和日历展示拆到独立 widget 文件，页面负责导航和装配。

**Tech Stack:** Flutter、Riverpod、Lucide icons、SharedPreferences 本机数据。

**Spec:** `docs/superpowers/specs/2026-12-27-meiqiu-little-days-design.md`

## Global Constraints

- 本仓库不新建测试、不运行 `flutter test`。验证只用 `dart format` 和 `flutter analyze`。
- 不启动 App、不截图、不做真机或模拟器验证。
- 只用 `lib/src/theme/` 的 token，缺的加在 feature token 文件里；不在 UI 里写新颜色、间距、圆角或动效时长。
- 320–600 逻辑宽度不溢出；可点目标至少 44×44dp；保留字号缩放和减少动效。
- 不新增依赖、不改无关页面、不破坏现有工作区里的其他改动；不提交。
- 所有用户可见文案进 `PetArchiveCalendarMessages`（中英双语）。

## Review Focus

- 旧单宠物记录读入后仍在原宠物档案和日历里，不出现空白宠物名或丢事项。
- 关联 0 / 1 / N 只宠物都能保存；多宠物事项在同一份日历里只出现一次，在每只关联宠物的档案里都能找到。
- 删除一只宠物时，多宠物事项和家里的小事不被误删，只移除该宠物的关联。
- 过去日期保存为已完成，今天/未来保存为待处理；不新增提醒或重复系列。
- 视图切换、上一周/下一周、跨月点击不会丢选中日或让事项漏在另一视图外。

---

### Task 1: 事项模型支持零到多只宠物

**Files:**
- Modify: `lib/src/pet_archive_calendar/care_archive_models.dart`
- Modify: `lib/src/pet_archive_calendar/care_archive_codec.dart`
- Modify: `lib/src/pet_archive_calendar/care_archive_queries.dart`

**Interfaces:**
- Produces: `CareEntry.petIds` (`List<String>`，不可变、去重去空)、兼容 getter `CareEntry.petId`（第一只，没有则空串）。
- Produces: `CareEntry({String? petId, List<String> petIds = const <String>[]})` 与 `copyWith(petIds: ...)`。
- Produces: `entriesOnDay(... String? petId, ...)`、`entriesInMonth(... String? petId, ...)`、`calendarDayMarks(... String? petId, ...)` 中的 `petId` 变为可选：null = 全宠物；原调用仍传 petId，编译不变。

- [ ] 在 `CareEntry` 增加 `final List<String> petIds` 和只读 `String get petId`，构造时合并 `petId` 与 `petIds` 并去掉空白、去重；`copyWith` 增加可选 `List<String>? petIds` 并默认保留。
- [ ] 把 `CareArchiveData.entriesForPet` 改成 `entry.petIds.contains(petId)`；系列 `CareSeries` 保持单宠物结构（快捷记录不创建系列）。
- [ ] 把 `completedHealthEntries*`、`latestCompletedHealthEntry`、`weightEntriesAscending`、`latestWeightEntry`、`nextPlannedForType`、`upcomingAppointments`、`hasActiveReminders` 里的 `entry.petId == petId` 改成 `entry.petIds.contains(petId)`；把 `entriesOnDay` / `entriesInMonth` / `calendarDayMarks` 改成可选 `String? petId` 并用 `_matchesPet(entry, petId)`；其余日历查询按需放宽到全宠物。
- [ ] 编解码升级为 version 2：写出 `petIds`（空列表也写）；`careArchiveDataFromJson` 接受 1 和 2；`careEntryFromJson` 先读 `petIds`，缺失时回退为旧的 `petId` 单元素列表；不再要求 `petId` 非空。增加本地 `_stringList` 去重清洗。`CareSeries` 与 version 1 读法保持。
- [ ] 运行 `dart format` 这三个文件后执行 `flutter analyze`，确认没有新增 error/warning；旧的 6 条 info 可以作为基线。

### Task 2: 快捷保存、删宠清理、提醒和深链适配

**Files:**
- Modify: `lib/src/app/providers/pet_archive_calendar_providers.dart`
- Modify: `lib/src/pet_archive_calendar/care_archive_notifications.dart`
- Modify: `lib/src/app.dart`

**Interfaces:**
- Produces: `Future<bool> CareArchiveNotifier.createCalendarEntry({required String title, required CareEntryType type, required DateTime date, int? minutes, required List<String> petIds})`。
- Produces: `createCalendarEntry` 的写入规则：`title.trim()` 写 `CareEntryDetails.customTitle`；`date < today` → `completed` + `actualDate/actualMinutes/completedAt`；`date >= today` → `planned` + `plannedDate/plannedMinutes`；无提醒、无系列。

- [ ] 在 Notifier 里按接口实现 `createCalendarEntry`，继续使用 `_enqueue` / `_commit` 原子写入；空标题返回 false，petIds 去重去空，保存前不要求存在宠物。
- [ ] 修改 `purgePet`：含该 petId 且还有别的宠物 id 的事项，复制成移除该 id 的新 `petIds` 保留；只关联该宠物的事项才删。无关联事项不受影响。`series` 继续按原逻辑删除。
- [ ] 修改通知标题：把 `entry.petIds` 对应的宠物名用「、」连接；无关联或有 id 但找不到宠物时用「家里」。保留 `CareNotificationLink.petId` 字段为第一只/空串（链接现在只按日期打开日历）。
- [ ] 修改 `lib/src/app.dart` 的 `_openPendingCareNotificationIfReady`：账号匹配后直接打开 `CareCalendarPage(initialDate: link.date)`，不再要求找到宠物、不再切当前宠物、不再等待宠物列表；保留启动/登录就绪判断和账号不匹配时丢弃链接的逻辑。
- [ ] 运行 `dart format` 及 `flutter analyze`，确认无新增 warning/error。

### Task 3: 文案、名称和 token

**Files:**
- Modify: `lib/src/pet_archive_calendar/care_archive_messages.dart`
- Modify: `lib/src/home/home_messages.dart`
- Modify: `lib/src/theme/pet_archive_calendar_tokens.dart`

**Interfaces:**
- Produces 文案 getters/methods：`calendarTitle` = 煤球小日子；`calendarEntryHint`、`entryTitle` 优先 customTitle；`monthDayWithWeekday(DateTime)`；`weekdayHeader` 复用；`noTodayPlans`/`noDayPlans` 可爱版；`noTasksHint`；`switchToMonthView`、`switchToWeekView`、`previousWeek`、`nextWeek`；`quickAddTitle`、`quickAddContentLabel`、`quickAddContentHint`、`quickAddTypeLabel`、`quickAddPetsLabel`、`quickAddPetsHint`、`quickAddNoPetsHint`、`quickAddAllDay`、`quickAddClearTime`、`quickAddSaveAction`、`quickAddContentRequired`、`quickAddSavingTimeout`；`unassignedPetLabel` = 家里的小事；`householdLabel` = 家里；`assigneeLabel` = 给谁。
- Produces token names（数值在实现时统一放 token 类）：`calendarFabSize`、`calendarFabMargin`、`calendarListBottomGap`、`weekStripMinHeight`、`monthViewCellHeight`、`monthEventMinHeight`、`quickSheetRadius`、`quickSheetMaxWidth`、`quickPetChipMinHeight`、`quickTypeChipMinHeight`、`quickSheetTopPadding`、`calendarDayHeadingMinHeight`。

- [ ] 改 `calendarTitle` 与英文名为 `Meiqiu Moments`，同步 `home_messages.dart` 的 `careCalendarSemantic`；`calendarEntryHint` 改成家里大小事都收进来的短句。
- [ ] `_entryTitle` 开头先返回非空 `details.customTitle.trim()`；保留旧类型专属标题作为没有 customTitle 时的回退。
- [ ] 新增上述文案（中英各一份），文字保持轻松、短；`noTodayPlans` 用「今天没有任务呦～」，`noDayPlans` 用「这一天没有任务呦～」，提示指向右下角 `+`。
- [ ] 在 `pet_archive_calendar_tokens.dart` 增加上述几何 token；颜色/圆角/动效继续复用 `PetColors`、`PetRadius`、`PetMotion`、`PetSpacing`。不要改 `DESIGN.md` 的全局主题。
- [ ] 运行 `dart format` + `flutter analyze`。

### Task 4: 月历、周条和事项卡片

**Files:**
- Modify: `lib/src/pet_archive_calendar/widgets/care_month_grid.dart`
- Create: `lib/src/pet_archive_calendar/widgets/care_week_strip.dart`
- Modify: `lib/src/pet_archive_calendar/widgets/care_page_widgets.dart`

**Interfaces:**
- Produces: `CareMonthGrid({required int year, required int month, required DateTime selectedDay, required DateTime today, required List<CareEntry> entries, required PetArchiveCalendarMessages messages, required ValueChanged<DateTime> onSelected})`，不再有 `petId`；内部 6 周、前后月补位日期、每格最多 2 条标题标签。
- Produces: `CareWeekStrip({required DateTime weekStart, required DateTime selectedDay, required DateTime today, required List<CareEntry> entries, required PetArchiveCalendarMessages messages, required ValueChanged<DateTime> onSelected})`。
- Produces: `CareEntryTile` 新增可选 `String? petLabel` 和 `bool showChevron = true`；传入时 meta 行包含宠物名，读屏语义也包含。
- Produces: `String careEntryPetLabel(CareEntry entry, Iterable<HomePet> pets, PetArchiveCalendarMessages messages)`，用于周/月事项清单。

- [ ] 重写 `care_month_grid.dart`：去掉 petId，所有 `entries` 直接按全宠物查询；周一开头、6 行 42 格、补位日期淡色；日期数字和事项标签都要能放进窄格，空格用 `+N` 收尾；事件颜色继续用待处理 `coral` 系和已完成 `success` 系；选中日/今天有不同且不只靠颜色的强调（字重、形状/边界）。所有日期格触控区 ≥44dp。
- [ ] 新建 `care_week_strip.dart`：7 列、周一开头，周二到周日取 `weekStart.add(Duration(days: i))`；每列周一/二…/日、日期、状态点；整格可点且 ≥44dp；小宽时用 `PetArchiveCalendarStyle.monthNarrowGutter` 确保 7×44 能放下；日期状态用 `and` 查询 `entriesOnDay(...无 petId)` 或 `calendarDayMarks(...无 petId)`。Widget 自身不维护状态。
- [ ] 在 `care_page_widgets.dart` 加 `careEntryPetLabel`（按 entry.petIds 找 HomePet 名，名字缺失/空列表时回退 `messages.unassignedPetLabel`）；给 `CareEntryTile` 加 `petLabel`/`showChevron` 参数，保持原有调用默认值不变。
- [ ] 在同一文件删除已经没有调用方的 `CarePetSwitcher` 和 `_showPetPicker`，清理随之不用的 imports；`carePetAvatarAsset` / `careSpeciesLabel` 等仍被其他页面用的函数保留。
- [ ] 运行 `dart format` + `flutter analyze`。

### Task 5: 底部快捷记录弹窗

**Files:**
- Create: `lib/src/pet_archive_calendar/widgets/care_quick_add_sheet.dart`

**Interfaces:**
- Produces: `Future<DateTime?> showCareQuickAddSheet(BuildContext context, {required DateTime initialDate})`；返回保存的日期，取消返回 null。
- 内部 `CareQuickAddSheet extends ConsumerStatefulWidget`，使用 `homePetsProvider`、`careTodayProvider`、`petArchiveCalendarMessagesProvider`、`careArchiveProvider.notifier`。

- [ ] 底部圆角用 `quickSheetRadius`，最大宽 `quickSheetMaxWidth`，内部 `SingleChildScrollView` + `SafeArea(top:false)`，用 `MediaQuery.viewInsetsOf(context).bottom` 补 padding，键盘弹起仍能滚动到保存按钮。
- [ ] 写内容：多行 `TextField`（`maxLines: 3`/`minLines: 2`），自动聚焦、`TextInputAction.newline`，空内容保存时设行内错误 `quickAddContentRequired`，不清输入；输入后清错。
- [ ] 类型：7 个 `CareEntryType.values` 的单选图标标签（图标用 `careEntryTypeIcon`，选中态品牌蓝），默认 `other`。
- [ ] 日期：显示 `monthDayWithWeekday`，用 `showDatePicker`；范围 `DateTime(2000)` 到 `DateTime(today.year + 10, 12, 31)`；初始夹在范围内。日期标签有最小 44dp 触控高度。
- [ ] 时间：显示 `quickAddAllDay` 或 `messages.timeLabel`；`showTimePicker` 设置；设置了时间时出现「全天」清除按钮，触控 ≥44dp。`minutes` 用小时*60+分钟。
- [ ] 宠物：用 `homePetsProvider` 渲染头像 + 名字的选择标签，`Set<String>` 勾选状态，去重，空集合合法；每个标签 ≥44dp 高、语义 `button + selected + label`。无宠物显示 `quickAddNoPetsHint`；空 selection 显示 `unassignedPetLabel` 提示。
- [ ] 保存：`PetFlatButton` 全宽「保存」，空内容/保存中防重复，保存中 `loading: true`；调用 `createCalendarEntry(title: ..., type: ..., date: ..., minutes: ..., petIds: ...)`；成功 `Navigator.pop(date)`；失败留在弹窗、恢复按钮、显示 `messages.saveFailed`（或任务错误文案）。
- [ ] 用 `TextEditingController` 并在 dispose 释放；不在 build 中发请求。
- [ ] `dart format` + `flutter analyze`。

### Task 6: 重做日历页

**Files:**
- Rewrite: `lib/src/pages/care_calendar_page.dart`

**Interfaces:**
- Consumes: Task 4 的 `CareWeekStrip` / `CareMonthGrid` / `CareEntryTile` / `careEntryPetLabel`，Task 5 的 `showCareQuickAddSheet`，Task 2 的快捷保存。
- 保持 `CareCalendarPage({this.initialDate, super.key})` 原构造签名和 `initialDate` 行为。

- [ ] 页状态：`_selectedDay` 默认 `dateOnly(initialDate ?? ref.read(careTodayProvider))`；`_view` 默认周视图；月份由 `_selectedDay` 派生；`initState` 中安排一次 `ensureSeriesThrough`（即使没有宠物，也要加载全宠物/无宠物数据）。删除 `_filter`。
- [ ] 用 `HomeDetailFrame`，标题 `messages.calendarTitle`；右上角 44dp `PetPressable`，周视图显示 `LucideIcons.calendarDays`，月视图显示 `LucideIcons.range` 或 `calendarRange`，tooltip/语义分别为切换整月/切换周；切换只 `setState` `_view`，并在 `MediaQuery.disableAnimationsOf(context)` 为 true 时不做过渡动画。
- [ ] 月份导航：左/右按钮 44dp，标题 `messages.monthTitle`，今天按钮 `messages.backToToday`。周视图按 ±7 天并保持星期几，月视图按 ±1 月并夹日期；切换后 `setState` 并 `ensureSeriesThrough`；跨月时让 `_selectedDay` 一起更新。
- [ ] 周视图：在安全区内渲染周条、选中日标题（`monthDayWithWeekday` + 今天语义）、`entriesOnDay(data.entries, day: selectedDay)` 清单或空态；空态用轻量自绘插画（不要照搬参考图）、`noTodayPlans`/`noDayPlans` 和 `noTasksHint`。
- [ ] 月视图：`CareMonthGrid(year: selectedDay.year, month: selectedDay.month, entries: data.entries, ...)`，选中日事项区仍在下方。不要把 `monthEntries` 当全量过滤后传入（前后月补位日期也要有状态）。
- [ ] 选中日清单用 `CareEntryTile(showDate: false, petLabel: careEntryPetLabel(...), showChevron: false)`，按时间顺序由查询函数决定；整卡点开 `CareEntryDetailPage(entryId: ...)`。
- [ ] 用 `Stack` 在页面底部右侧放 56dp 圆形加号（`calendarFabSize`/`calendarFabMargin`，品牌蓝底白加号，安全区 bottom 计入）；列表底部留 `calendarListBottomGap` 让最后一项能滚到按钮上方。加号只在 ready 数据态出现；loading/error 时隐藏。点击调用 `showCareQuickAddSheet(context, initialDate: _selectedDay)`，返回日期后选中该日、刷新月范围并 `showFurballToast(context, message: messages.saved)`。
- [ ] loading 显示 `CircularProgressIndicator`；error 沿用可重试空态（`retry`）。无宠物不特殊拦截，仍显示日历。
- [ ] 移除右上加号、宠物切换、`_filter`、置顶「接下来」、通知状态横幅、筛选条、旧的 month `_MonthBlock` 私类；清理无用的 imports。
- [ ] `dart format` + `flutter analyze`。

### Task 7: 详情页和档案侧兼容

**Files:**
- Modify: `lib/src/pages/care_entry_detail_page.dart`
- Modify: `lib/src/pages/pet_archive_page.dart`
- Modify: `lib/src/pages/care_module_page.dart`
- Modify: `lib/src/pages/pet_identity_detail_page.dart`

**Interfaces:**
- 详情页用 `entry.petIds` 解析出全部关联宠物；替换原来的单 `pet` 查找。

- [ ] 在四处的 `entry.petId == petId` 过滤改为 `entry.petIds.contains(petId)`（或使用已改好的查询函数）；不要改系列的单宠物查询。
- [ ] 详情页顶部：按 `entry.petIds` 找 `homePetsProvider` 里匹配的宠物，渲染一个可换行的宠物标签组（头像 + 名字，不溢出）；没有关联宠物时显示 `unassignedPetLabel`（可用 `_DetailValueRow(label: messages.assigneeLabel, value: ...)` 或同等清晰的行）。保留单宠物旧样式/语义。
- [ ] 详情页 `_healthOrExtraRows` 对所有类型都显示非空 `customTitle`（类型为 other 时不要重复显示）。`entryTitle` 与 customTitle 逻辑保持一致。
- [ ] 详情页不再在「在日历里看」前调用 `selectCarePet`；如果 `_bookAgain` 仍需要宠物上下文，保留其原行为并仅在可确定第一只宠物时可用。
- [ ] 完成/改期/删除等 Notifier 操作保持原语义，只靠 `copyWith` 默认保留 petIds；不重新创建记录。
- [ ] `dart format` + `flutter analyze`。

### Task 8: 清理和最终验证

**Files:**
- Modify: `lib/src/pet_archive_calendar/widgets/care_entry_pickers.dart`（若 `showCareEntryModeSheet` 已无调用方）
- Verify all files above.

- [ ] 用 `grep` 确认 `showCareEntryModeSheet` 已无调用方；若确无，删除该未用函数及其只为它服务的 UI/import（保留 `showCareEntryTypeSheet` 和档案中仍使用的完整表单）。不删除仍被其他入口使用的消息/组件。
- [ ] 全文件搜索旧的 `entry.petId ==` / `entry.petId !=` 只看剩余非档案语义；确认档案/日历/通知不再按单个 petId 漏掉多宠物事项。
- [ ] 对所有本次修改和新增的 Dart 文件运行 `dart format`（不要格式化无关文件）。
- [ ] 运行 `flutter analyze`；要求 error=0、warning=0，且不新增 info（基线为 6 条已有 info）。
- [ ] 用 `git diff --check -- <本次文件>` 检查空白错误；用 `git status --short` 确认没有新临时文件或无关文件被改。
- [ ] 不运行测试、不启动 App、不截图；交付说明如实写明未做真机/模拟器验证。
