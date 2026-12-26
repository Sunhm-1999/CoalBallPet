import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/care_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_archive_providers.dart';
import '../app/providers/pet_care_providers.dart';
import '../app/providers/pet_vaccine_providers.dart';
import '../care/care_item_plan.dart';
import '../care/care_knowledge.dart';
import '../care/care_messages.dart';
import '../care/care_models.dart';
import '../care/care_note_steps.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../pet_care/pet_care_date_sheet.dart';
import '../pet_care/pet_care_manual_record_sheet.dart';
import '../pet_care/pet_care_models.dart';
import '../pet_care/pet_care_records_notifier.dart';
import '../pet_vaccine/pet_vaccine_catalog.dart';
import '../pet_vaccine/pet_vaccine_models.dart';
import '../pet_vaccine/pet_vaccine_records_notifier.dart';
import '../store_task/store_task_controller_notifier.dart';
import '../store_task/store_task_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/pet_task_art.dart';
import 'care_common.dart';
import 'care_note_howto_page.dart';
import 'care_record_page.dart';
import 'care_vaccine_detail_page.dart';
import 'care_vaccine_plan_card.dart';
import 'merchant_stores_page.dart';

/// 护理笔记（原型 `#screenDetail`）：标题 = 护理项名。
///
/// ## 2026-11-25 改版：顶部日期条 + 底部悬浮「记录」（参考 Keep）
///
/// 用户口径（逐字）：「参考一下 keep……日期也是在最上面，然后底部也会悬浮记录，中间
/// 放了记录的细节，应该多久洗一次澡，上次洗澡是什么时候，下次应该什么时候洗，点击
/// 添加记录的时候，起一个单独的页面，选择日期，上传照片，也可以不传，然后底部是记录，
/// 点击后保存记录。然后一级页面的话，在家怎么做，那个还是要的保留」。
///
/// 这一页因此变成「记录工作台」：
///
/// 1. **顶部日期条** — `‹ 11 月 25 日 ›`：左右切天、点日期打开共用日历。切到历史
///    日期时整页按那一天回看（上次记录、下次到期、状态都相对那一天算），点「回到
///    今天」回到当下。
/// 2. **记录卡** — 上次 / 下次两栏（日期 + 相对说法）+ 多久一次；不再把「记录」
///    按钮塞在卡里，卡片只回答「什么时候该洗」。
/// 3. **底部悬浮「记录」** — 本页唯一的主行动（2026-10-28 起那条门店悬浮条由它
///    取代）：点开 [CareRecordPage] 选日期、选照片（可选），底部「记录」保存。
/// 4. **在家怎么做 / 看看附近门店** — 各占正文一行入口；门店从悬浮条下沉到正文，
///    点进门店列表的行为不变（门店名 / 价格 / 套餐仍不出现在本页）。
///
/// 字号/字重/行高仍走 [PetTypography] 的角色表；页面自己的几何（hero 比例、日期条、
/// 记录卡两栏、悬浮记录条）集中在 [_NoteGeometry] / [_CareDateBar] / [_CareRecordDock]。
///
/// 这一页**不出现**门店名、价格、套餐；门店只在用户点底栏「看看附近门店」之后，
/// 自己走进门店列表才出现（`spec.behavior.storeFilter`）。
class CareNotePage extends ConsumerStatefulWidget {
  const CareNotePage({required this.category, super.key});

  final CareCategory category;

  @override
  ConsumerState<CareNotePage> createState() => _CareNotePageState();
}

class _CareNotePageState extends ConsumerState<CareNotePage> {
  String? _loadedPetId;

  /// 顶部日期条选中的那天；null = 今天（不额外存一份「今天」，跨天自动跟随）。
  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(careFlowMessagesProvider);
    final pet = ref.watch(homePageStateProvider.select((s) => s.snapshot?.pet));
    final petId = pet?.petId ?? '';
    final isVaccine = widget.category == CareCategory.vaccine;
    final now = ref.read(appClockProvider)();
    final today = DateUtils.dateOnly(now);
    // 日期条只允许停在「今天」及以前：未来日期没有可记录的事实。
    final selectedDay = _selectedDay == null
        ? today
        : (_selectedDay!.isAfter(today) ? today : _selectedDay!);
    if (_selectedDay != null &&
        !DateUtils.isSameDay(_selectedDay!, selectedDay)) {
      _selectedDay = selectedDay;
    }
    final asOfPast = !DateUtils.isSameDay(selectedDay, today);
    final endOfSelectedDay = DateTime(
      selectedDay.year,
      selectedDay.month,
      selectedDay.day,
      23,
      59,
      59,
      999,
    );
    // 疫苗本只在这一页要；别的护理项不订阅、也不加载（少一次无谓的本机读取）。
    final rawVaccineState = isVaccine && petId.isNotEmpty
        ? ref.watch(petVaccineRecordsProvider(petId))
        : PetVaccineRecordsState.initial;
    // 回看历史日期时：记录 / 门店核销 / 疫苗本都只算「那一天及以前」的事实。
    final vaccineState = asOfPast
        ? _vaccineStateAsOf(rawVaccineState, endOfSelectedDay)
        : rawVaccineState;
    final allRecords = ref.watch(petCareRecordsProvider);
    final allStoreTasks = ref.watch(
      storeTaskStateProvider.select((s) => s.tasks),
    );
    if (petId.isNotEmpty && _loadedPetId != petId) {
      _loadedPetId = petId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(ref.read(petCareRecordsProvider.notifier).load(petId));
        unawaited(ref.read(petReminderStateProvider(petId).notifier).load());
        unawaited(ref.read(storeTaskStateProvider.notifier).load());
        if (isVaccine) {
          unawaited(ref.read(petVaccineRecordsProvider(petId).notifier).load());
        }
      });
    }
    final plan = _plan(
      pet,
      messages,
      vaccineState.latestGivenAt,
      records: asOfPast
          ? _careRecordsAsOf(allRecords, endOfSelectedDay)
          : allRecords,
      storeTasks: asOfPast
          ? _storeTasksAsOf(allStoreTasks, endOfSelectedDay)
          : allStoreTasks,
      now: selectedDay,
    );
    final knowledge = plan.knowledge;
    final isCat = pet?.species == HomePetSpecies.cat;
    // 「要打的疫苗」清单：只有疫苗页有，按当前宠物的品种 / 年龄算。
    final vaccineMessages = ref.watch(petVaccineMessagesProvider);
    final vaccinePlan = isVaccine && pet != null
        ? petVaccinePlanOf(
            language: vaccineMessages.language,
            species: pet.species,
            breed: pet.breed,
            birthDate: pet.birthDate,
            now: selectedDay,
          )
        : PetVaccinePlan.empty;
    final manualKind = _careKindOf(widget.category);
    // 知识入口左侧的贴纸（2026-10-30 用户口径）：
    // * 疫苗页「接种前后怎么做」→ 打针书本贴纸；
    // * 体检页「体检当天怎么做」→ 清单夹板 + 听诊器贴纸；
    // * 其它**在家能做**的护理项（「在家怎么做」）→ 宠物屋贴纸。
    final howHeadingIcon = switch (widget.category) {
      CareCategory.vaccine => PetAssets.careVaccineHowIcon,
      CareCategory.checkup => PetAssets.careCheckupHowIcon,
      _ => PetAssets.careHomeHowIcon,
    };
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return AnalyticsPageView(
      pageId: AnalyticsPageId.careNote,
      flowId: AnalyticsFlowId.careHome,
      entry: 'push',
      child: CarePageScaffold(
        title: messages.careItemTitle(widget.category),
        // 悬浮条走脚手架的 `bottomOverlay` 槽位：条不占正文高度、浮在正文之上，正文
        // 自己按 [_CareRecordDock.totalHeight] 在底部留白。
        padding: EdgeInsets.zero,
        scrollable: false,
        bottomOverlay: _CareRecordDock(
          label: messages.careRecordAction,
          semanticLabel: manualKind == null
              ? messages.careRecordAction
              : messages.careRecordActionSemantic(widget.category),
          onTap: petId.isEmpty ? null : () => unawaited(_openRecord(pet)),
        ),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            PetSpacing.s3,
            PetSpacing.s3,
            PetSpacing.s3,
            safeBottom + _CareRecordDock.totalHeight + PetSpacing.s4,
          ),
          children: <Widget>[
            _CareDateBar(
              day: selectedDay,
              today: today,
              messages: messages,
              canGoPrevious: selectedDay.isAfter(DateTime(today.year - 15)),
              onPrevious: () => _shiftDay(-1),
              onNext: DateUtils.isSameDay(selectedDay, today)
                  ? null
                  : () => _shiftDay(1),
              onPick: () => unawaited(_pickDay(pet)),
              onBackToToday: DateUtils.isSameDay(selectedDay, today)
                  ? null
                  : _backToToday,
            ),
            const SizedBox(height: PetSpacing.s3),
            _CareNoteHero(
              asset: _heroArt(widget.category, pet),
              petLabel: _petSubject(pet, messages),
              semanticLabel: messages.careItemTitle(widget.category),
            ),
            const SizedBox(height: PetSpacing.s3),
            // 记录卡：这一页的核心。上次 / 下次两栏 + 多久一次；主行动在底部悬浮条。
            _CareRecordCard(
              category: widget.category,
              state: plan.state,
              cadence: knowledge.rule,
              messages: messages,
              now: selectedDay,
            ),
            if (vaccinePlan.isNotEmpty) ...[
              const SizedBox(height: PetSpacing.s4),
              // 2026-10-30 用户口径（附「打针-徽章.png」）：「要打的疫苗的标题左边要
              // 加一个图标」。
              _CareSectionTitle(
                text: vaccineMessages.sectionTitle,
                iconAsset: PetAssets.careVaccineHeadingIcon,
              ),
              const SizedBox(height: PetSpacing.s3),
              CareVaccinePlanCard(
                plan: vaccinePlan,
                messages: vaccineMessages,
                records: vaccineState,
                // 点一支疫苗 → 这一支的单独页面（用户口径 2026-10-29：进入的
                // 应该是一个单独页面，而不是弹窗）；页面自己负责记录与删除。
                onTapEntry: (entry) => unawaited(
                  Navigator.of(context).push<void>(
                    petSlideRoute<void>(
                      pageBuilder: (_) =>
                          CareVaccineDetailPage(petId: petId, entry: entry),
                    ),
                  ),
                ),
                onRetry: () => unawaited(
                  ref.read(petVaccineRecordsProvider(petId).notifier).load(),
                ),
              ),
            ],
            const SizedBox(height: PetSpacing.s3),
            // 做法 / 科普全部在二级页：本页只留这一行入口（几个步骤 + 大概多久）。
            _CareEntryRow(
              cardKey: const ValueKey('care-note-howto-entry'),
              iconAsset: howHeadingIcon,
              title: messages.knowledgeHowFor(widget.category),
              detail: _howDetail(messages, knowledge, isCat: isCat),
              onTap: () => unawaited(_openHowTo(knowledge)),
            ),
            const SizedBox(height: PetSpacing.s2),
            // 2026-11-25：门店入口从底部悬浮条下沉到正文，与「在家怎么做」并列；
            // 底部那颗位置让给记录。行为不变：仍只进门店列表，不带护理项预选。
            _CareEntryRow(
              cardKey: const ValueKey('care-note-store-entry'),
              iconAsset: PetAssets.careStoreDockIcon,
              title: messages.careStoreCtaGeneric,
              detail: messages.careStoreCtaNote,
              onTap: _openStores,
            ),
          ],
        ),
      ),
    );
  }

  CareItemPlan _plan(
    HomePet? pet,
    CareFlowMessages messages,
    DateTime? vaccineLastAt, {
    required PetCareRecordsState records,
    required List<StoreTask> storeTasks,
    required DateTime now,
  }) {
    final petId = pet?.petId ?? '';
    final reminders = petId.isEmpty
        ? const <PetReminder>[]
        : ref.watch(petReminderStateProvider(petId).select((s) => s.reminders));
    return careItemPlanFor(
      category: widget.category,
      messages: messages,
      pet: pet,
      records: records,
      storeTasks: storeTasks,
      reminders: reminders,
      vaccineLastAt: vaccineLastAt,
      now: now,
    );
  }

  /// 顶部日期条左右切天：最晚到今天，最早到 15 年前（与记录日历同一范围）。
  void _shiftDay(int days) {
    final today = DateUtils.dateOnly(ref.read(appClockProvider)());
    final current = _selectedDay ?? today;
    var next = DateUtils.addDaysToDate(current, days);
    if (next.isAfter(today)) next = today;
    final earliest = DateTime(today.year - 15);
    if (next.isBefore(earliest)) next = earliest;
    if (DateUtils.isSameDay(next, current)) return;
    setState(() => _selectedDay = next);
  }

  /// 点日期条中间：打开共用日历挑一天（只改查看日期，不写记录）。
  Future<void> _pickDay(HomePet? pet) async {
    final messages = ref.read(careFlowMessagesProvider);
    final date = await pickPetCareRecordDate(
      context: context,
      ref: ref,
      petId: pet?.petId ?? '',
      kind: _careKindOf(widget.category),
      messages: ref.read(petCareMessagesProvider),
      title: messages.careDateSheetTitle,
      confirmLabel: messages.careDateConfirm,
      initialDate:
          _selectedDay ?? DateUtils.dateOnly(ref.read(appClockProvider)()),
    );
    if (!mounted || date == null) return;
    setState(() => _selectedDay = date);
  }

  void _backToToday() {
    if (_selectedDay == null) return;
    setState(() => _selectedDay = null);
  }

  void _openStores() {
    unawaited(
      Navigator.of(context).push<void>(
        // 2026-11-18 用户口径（逐字）：「进入附近门店页面…默认选择的是洗澡分签，
        // 应该是全部呀」——入口不再把护理项名带过去预选类目，进页一律「全部」。
        petSlideRoute<void>(pageBuilder: (_) => const MerchantStoresPage()),
      ),
    );
  }

  /// 打开二级页「在家怎么做」：步骤卡 + 数字阈值 + 三行折叠 + 免责声明。
  Future<void> _openHowTo(CareKnowledge knowledge) {
    final pet = ref.read(homePageStateProvider).snapshot?.pet;
    return Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => CareNoteHowToPage(
          category: widget.category,
          knowledge: knowledge,
          isCat: pet?.species == HomePetSpecies.cat,
        ),
      ),
    );
  }

  /// 「在家怎么做」入口的副标题：`4 个步骤 · 约 35 分钟`。
  ///
  /// 时长拿不到就只报步骤数，行尾不留孤零零的分隔点（与改版前 meta 行同一口径）。
  String _howDetail(
    CareFlowMessages messages,
    CareKnowledge knowledge, {
    required bool isCat,
  }) {
    final steps = messages.careHowSteps(knowledge.steps.length);
    final duration = careDurationLabel(
      widget.category,
      english: messages.isEnglish,
      isCat: isCat,
    );
    return duration == null || duration.isEmpty ? steps : '$steps · $duration';
  }

  /// 底部悬浮「记录」：有护理记录项的（洗澡 / 指甲 / 耳部 / 口腔 / 驱虫）进记录
  /// 二级页；体检 / 疫苗没有对应护理项，沿用原来的「先选一项」弹层。
  Future<void> _openRecord(HomePet? pet) async {
    final petId = pet?.petId ?? '';
    if (petId.isEmpty) return;
    final kind = _careKindOf(widget.category);
    if (kind == null) {
      await _recordManually(pet);
      return;
    }
    final initial =
        _selectedDay ?? DateUtils.dateOnly(ref.read(appClockProvider)());
    final date = await Navigator.of(context).push<DateTime>(
      petSlideRoute<DateTime>(
        pageBuilder: (_) => CareRecordPage(
          petId: petId,
          category: widget.category,
          kind: kind,
          initialDate: initial,
        ),
      ),
    );
    if (!mounted || date == null) return;
    // 记完把日期条切到记下的那天：记录卡立刻显示这次的结果。
    setState(() => _selectedDay = DateUtils.dateOnly(date));
  }

  /// 手动补记一次护理（体检 / 疫苗没有对应的护理记录项，kind 传 null 让用户先选）。
  Future<void> _recordManually(HomePet? pet) async {
    final petId = pet?.petId ?? '';
    if (petId.isEmpty) return;
    await showPetCareManualRecordSheet(
      context: context,
      ref: ref,
      petId: petId,
      kind: _careKindOf(widget.category),
      messages: ref.read(petCareMessagesProvider),
      species: pet?.species ?? HomePetSpecies.unknown,
    );
  }

  /// 护理类目 → 护理记录项；体检 / 疫苗在护理记录里没有对应项。
  static PetCareKind? _careKindOf(CareCategory category) =>
      careKindOf(category);

  /// 首屏配图：六个护理记录项按物种取（[PetTaskArt.care]），体检 / 疫苗走
  /// [PetTaskArt.checkup] / [PetTaskArt.vaccine]；没有登记物种时返回 null，
  /// hero 退化成渐变底（不拿另一物种的图顶替）。
  static String? _heroArt(CareCategory category, HomePet? pet) {
    final species = pet?.species ?? HomePetSpecies.unknown;
    final kind = careKindOf(category);
    if (kind != null) return PetTaskArt.care(kind, species: species);
    return category == CareCategory.checkup
        ? PetTaskArt.checkup(species: species)
        : PetTaskArt.vaccine(species: species);
  }

  /// hero 左上角那行身份：`小满 · 哈士奇`。
  static String _petSubject(HomePet? pet, CareFlowMessages messages) {
    final name = pet?.name.trim() ?? '';
    final breed = pet?.breed?.trim() ?? '';
    if (breed.isEmpty) {
      final subject = pet?.species == HomePetSpecies.cat
          ? (messages.isEnglish ? 'Cat' : '猫咪')
          : (messages.isEnglish ? 'Dog' : '狗狗');
      return name.isEmpty ? subject : '$name · $subject';
    }
    return name.isEmpty ? breed : '$name · $breed';
  }

  /// 回看历史日期时，只保留「那一天结束及以前」的护理记录。
  ///
  /// 历史的顺序已经是倒序，所以每组的第一条就是那天之前的「上一次」；重建一份
  /// [PetCareRecordsState] 交给 [careItemPlanFor]，状态卡自然按所选日期算，
  /// 不用给共享的护理计划再加一套「按日期」的参数。
  static PetCareRecordsState _careRecordsAsOf(
    PetCareRecordsState state,
    DateTime endOfDay,
  ) {
    final records = <String, PetCareRecord>{};
    final histories = <String, List<PetCareRecord>>{};
    for (final entry in state.histories.entries) {
      final filtered = <PetCareRecord>[
        for (final record in entry.value)
          if (!record.occurredAtUtc.toLocal().isAfter(endOfDay)) record,
      ];
      if (filtered.isEmpty) continue;
      histories[entry.key] = List<PetCareRecord>.unmodifiable(filtered);
      records[entry.key] = filtered.first;
    }
    return PetCareRecordsState(
      phase: state.phase,
      records: Map<String, PetCareRecord>.unmodifiable(records),
      histories: Map<String, List<PetCareRecord>>.unmodifiable(histories),
      error: state.error,
    );
  }

  /// 回看历史日期时，门店洗澡核销也只算那一天及以前的。
  static List<StoreTask> _storeTasksAsOf(
    List<StoreTask> tasks,
    DateTime endOfDay,
  ) {
    return List<StoreTask>.unmodifiable(<StoreTask>[
      for (final task in tasks)
        if (task.completedAtUtc == null ||
            !task.completedAtUtc!.toLocal().isAfter(endOfDay))
          task,
    ]);
  }

  /// 回看历史日期时，疫苗本只算那一天及以前接种的针次。
  static PetVaccineRecordsState _vaccineStateAsOf(
    PetVaccineRecordsState state,
    DateTime endOfDay,
  ) {
    return PetVaccineRecordsState(
      phase: state.phase,
      records: List<PetVaccineRecord>.unmodifiable(<PetVaccineRecord>[
        for (final record in state.records)
          if (!record.givenAtUtc.toLocal().isAfter(endOfDay)) record,
      ]),
      error: state.error,
    );
  }
}

/// 护理笔记自己的几何常量（页面级可见尺寸，全部集中在这里；颜色 / 圆角 / 间距
/// 仍走 [PetColors] / [PetRadius] / [PetSpacing]）。
@immutable
final class _NoteGeometry {
  /// 首屏配图比例：16:10 比列表页的 1:1 更"横"，一行能托住宠物名胶囊。
  static const double heroAspect = 16 / 10;

  /// 配图原生 512×512，按原尺寸解码即可（再大只是白占内存）。
  static const int heroCacheWidth = 512;

  /// 宠物名胶囊高（比状态胶囊高一档，压得住插画的亮部）。
  static const double heroChipHeight = 22;

  /// 记录卡事实列左侧标签宽：`多久一次`（中）/ `How often`（英）都放得下，
  /// 两行标签左缘对齐。
  static const double factLabelWidth = 64;
}

/// 首屏：一张插画 + 宠物名胶囊。
///
/// 2026-11-24 改版后这里**不再压任何正文**：改版前图上叠着 `hook`（两行标题）与
/// `takeaway`（一句话重点），那两句正是用户说「内容过多」时最上面的那两行；它们
/// 已搬进 [CareNoteHowToPage] 的开头。首屏现在只负责「这是哪只宠物、这一项长什么样」，
/// 记录时间交给紧挨着的记录卡。
class _CareNoteHero extends StatelessWidget {
  const _CareNoteHero({
    required this.asset,
    required this.petLabel,
    required this.semanticLabel,
  });

  final String? asset;
  final String petLabel;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final asset = this.asset;
    return ClipRRect(
      key: const ValueKey('care-note-hero'),
      borderRadius: BorderRadius.circular(PetRadius.card),
      child: AspectRatio(
        aspectRatio: _NoteGeometry.heroAspect,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (asset != null)
              Image.asset(
                asset,
                fit: BoxFit.cover,
                cacheWidth: _NoteGeometry.heroCacheWidth,
                filterQuality: FilterQuality.medium,
                semanticLabel: semanticLabel,
              )
            else
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      PetColors.careHeroStart,
                      PetColors.careHeroMid,
                      PetColors.careHeroEnd,
                    ],
                  ),
                ),
              ),
            Positioned(
              top: PetSpacing.s2,
              left: PetSpacing.s2,
              child: _HeroChip(label: petLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// hero 左上角那枚宠物名胶囊。
class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _NoteGeometry.heroChipHeight,
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s2),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.caption.copyWith(color: PetColors.text),
        ),
      ),
    );
  }
}

/// 记录卡：本页的核心，用「上次 → 下次」两栏回答记录问题。
///
/// 版式（2026-11-25 用户口径：参考 Keep 的中间细节区）：
/// 1. 卡头：`洗澡记录`（短名 + 记录）；
/// 2. 两栏：`上次洗澡` / `下次洗澡`，各给日期 + 相对说法；右栏第三行是状态
///    （`还有 40 天` / `已超 9 天` / `按医嘱`），按状态换色，不另放胶囊；
/// 3. 事实：`多久一次`（值取知识表的建议周期）。
///
/// 三种数据形态：
/// * 上次 + 下次都有（洗澡 / 指甲 / 耳部 / 口腔）→ 两栏；
/// * 只有上次（驱虫按医嘱 / 体检没排提醒）→ 大号日期 + 一行 `下次` 说明；
/// * 没有上次（含体检）→「还没有记录」+ 一句解释（有档案提醒时补 `下次` 那行）。
class _CareRecordCard extends StatelessWidget {
  const _CareRecordCard({
    required this.category,
    required this.state,
    required this.cadence,
    required this.messages,
    required this.now,
  });

  final CareCategory category;
  final CareItemState state;

  /// 建议周期（知识表的 `rule`）：`2-3 个月一次，脏了再洗`。
  final String cadence;

  final CareFlowMessages messages;

  /// 日期条选中的那天：相对说法 / 状态都按它算（回看历史时不是今天）。
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final lastAt = state.lastAt;
    final nextAt = _nextAt;
    // 体检 / 疫苗是年周期项：状态说的是「上次多久以前做过」，不是倒计时，两栏会把
    // 它错放到「下次」下面，所以这两项仍走「大号上次日期 + 下次说明」。
    final isAnnual =
        category == CareCategory.checkup || category == CareCategory.vaccine;
    final hasBoth = lastAt != null && nextAt != null && !isAnnual;
    return Container(
      key: const ValueKey('care-note-record'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.taskSkinBorder),
        boxShadow: PetShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            messages.careRecordCardTitle(category),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.cardTitle,
          ),
          const SizedBox(height: PetSpacing.s3),
          if (hasBoth)
            _CareRecordStats(
              messages: messages,
              last: lastAt,
              next: nextAt,
              lastLabel: messages.careLastLabel(category),
              nextLabel: messages.careNextLabelFor(category),
              lastCaption: messages.careAgoLabel(lastAt, now),
              nextCaption: state.label,
              nextTone: state.tone,
              reference: now,
            )
          else if (lastAt != null)
            _LastCareDate(
              dateLabel: messages.careDateFor(lastAt, now),
              agoLabel: messages.careAgoLabel(lastAt, now),
            )
          else ...<Widget>[
            Text(
              messages.careNoRecordTitle,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.numberLarge,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              messages.careNoRecordHint,
              textScaler: PetType.fixedTextScaler,
              style: PetTypography.caption.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: PetSpacing.s3),
          const Divider(
            height: 1,
            thickness: 1,
            color: PetColors.taskSkinBorder,
          ),
          const SizedBox(height: PetSpacing.s3),
          _CareFactRow(label: messages.careCadenceLabel, value: cadence),
          // 两栏已经把「下次」画在右栏了；没有两栏、但确实有日期时才补这一行
          // （一次都没记过又不带档案提醒时，「下次」只会写一句和上一句重复的
          // 「记一笔，自动算」，不如不画）。
          if (!hasBoth && (lastAt != null || nextAt != null)) ...[
            const SizedBox(height: PetSpacing.s2),
            _CareFactRow(label: messages.careNextLabel, value: _nextText()),
          ],
        ],
      ),
    );
  }

  /// 到期日（状态里算好的 `dueAt`，疫苗 / 体检退回档案提醒的 `nextAt`）。
  DateTime? get _nextAt => state.dueAt ?? state.nextAt;

  /// 到期日距所选日期几天（日历日；没有到期日时为 null）。
  int get _nextDays {
    final next = _nextAt;
    if (next == null) return 0;
    return DateTime.utc(
      next.year,
      next.month,
      next.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  /// 没有两栏时「下次」那行的值。
  ///
  /// 有日期 → `11 月 2 日 · 还有 3 天`；没有日期时按护理项给不同说法，不写一句
  /// 笼统的占位：有可量化周期的四项记一笔就能算，驱虫按医嘱，体检按档案提醒，
  /// 疫苗按免疫计划。
  String _nextText() {
    final next = _nextAt;
    if (next != null) {
      final date = messages.careDate(next);
      final days = _nextDays;
      if (days < 0) return '$date · ${messages.careStateOverdue(-days)}';
      if (days == 0) return '$date · ${messages.careStateDueToday}';
      return '$date · ${messages.careInDays(days)}';
    }
    return switch (category) {
      CareCategory.deworm => messages.careStateAsAdvice,
      CareCategory.checkup => messages.careNextFromProfileReminder,
      CareCategory.vaccine => messages.careNextFromVaccinePlan,
      _ => messages.careNextAfterRecord,
    };
  }
}

/// 没有「下次」可画时，记录卡里的那行大号上次日期：`11 月 2 日  3 周前`。
class _LastCareDate extends StatelessWidget {
  const _LastCareDate({required this.dateLabel, required this.agoLabel});

  final String dateLabel;
  final String agoLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Flexible(
          child: Text(
            dateLabel,
            key: const ValueKey('care-note-last-date'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.numberLarge,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s2),
        Text(
          agoLabel,
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.caption.copyWith(
            color: PetColors.textTertiary,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// 顶部日期条（2026-11-25 用户口径：参考 Keep，日期在最上面、左右可切换）。
///
/// 中间是一颗白胶囊：日期 + 相对说法（今天 / 3 天前），点开共用日历；两侧是前后
/// 一天的箭头（最晚停在今天）。切到历史日期后，胶囊下方补一行「回到今天」。
class _CareDateBar extends StatelessWidget {
  const _CareDateBar({
    required this.day,
    required this.today,
    required this.messages,
    required this.canGoPrevious,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    required this.onBackToToday,
  });

  final DateTime day;
  final DateTime today;
  final CareFlowMessages messages;
  final bool canGoPrevious;
  final VoidCallback onPrevious;

  /// 已经在今天时传 null（右箭头置灰、不可点）。
  final VoidCallback? onNext;
  final VoidCallback onPick;

  /// 已经在今天时传 null（不画「回到今天」）。
  final VoidCallback? onBackToToday;

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(day, today);
    return Column(
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _CareDateArrow(
              icon: LucideIcons.chevronLeft,
              onTap: canGoPrevious ? onPrevious : null,
              semanticLabel: messages.careDatePrevious,
            ),
            const SizedBox(width: PetSpacing.s2),
            PetPressable(
              onTap: onPick,
              borderRadius: PetRadius.round,
              // 胶囊自带圆角底色与落影，不裁子级，否则那层柔影会被照圆角切掉。
              clip: false,
              semanticLabel: messages.careDateBarSemantic(
                messages.careDateFor(day, today),
              ),
              child: Container(
                height: PetSizes.controlMedium,
                padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
                decoration: BoxDecoration(
                  color: PetColors.taskSkinSurface,
                  borderRadius: BorderRadius.circular(PetRadius.round),
                  border: Border.all(color: PetColors.taskSkinBorder),
                  boxShadow: PetShadows.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      LucideIcons.calendarDays,
                      size: 14,
                      color: PetColors.coralDeep,
                    ),
                    const SizedBox(width: PetSpacing.s2),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          messages.careDateFor(day, today),
                          maxLines: 1,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.bodyLarge,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                        Text(
                          messages.careAgoLabel(day, today),
                          maxLines: 1,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            _CareDateArrow(
              icon: LucideIcons.chevronRight,
              onTap: onNext,
              semanticLabel: messages.careDateNext,
            ),
          ],
        ),
        if (!isToday) ...[
          const SizedBox(height: PetSpacing.s1),
          PetPressable(
            onTap: onBackToToday,
            borderRadius: PetRadius.round,
            semanticLabel: messages.careDateBackToToday,
            // 文字只有 12dp，触控区仍补到 44dp（§22），不靠放大字号来凑命中。
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: PetSizes.touchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    messages.careDateBackToToday,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 日期条两侧的圆面箭头：44dp 触控区、32dp 可见圆面；不可点的一侧整体压暗。
class _CareDateArrow extends StatelessWidget {
  const _CareDateArrow({
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;

  /// 可见圆面直径 / 箭头笔形（触控区固定 44，见 [PetSizes.touchTarget]）。
  static const double _discSize = 32;
  static const double _iconSize = 18;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: PetPressable(
        onTap: onTap,
        enabled: enabled,
        borderRadius: PetRadius.round,
        semanticLabel: semanticLabel,
        child: SizedBox(
          width: PetSizes.touchTarget,
          height: PetSizes.touchTarget,
          child: Center(
            child: Container(
              width: _discSize,
              height: _discSize,
              decoration: BoxDecoration(
                color: PetColors.taskSkinSurface,
                shape: BoxShape.circle,
                border: Border.all(color: PetColors.taskSkinBorder),
              ),
              child: Icon(
                icon,
                size: _iconSize,
                color: PetColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 记录卡里的两栏：上次 / 下次（日期 + 相对说法），中间一枚方向箭头。
class _CareRecordStats extends StatelessWidget {
  const _CareRecordStats({
    required this.messages,
    required this.last,
    required this.next,
    required this.lastLabel,
    required this.nextLabel,
    required this.lastCaption,
    required this.nextCaption,
    required this.nextTone,
    required this.reference,
  });

  final CareFlowMessages messages;
  final DateTime last;
  final DateTime next;
  final String lastLabel;
  final String nextLabel;
  final String lastCaption;
  final String nextCaption;
  final CareStateTone nextTone;

  /// 两栏日期是否带年份的参照日（当前查看的那天）。
  final DateTime reference;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: _CareStat(
            label: lastLabel,
            value: messages.careDateFor(last, reference),
            caption: lastCaption,
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(
            top: PetSpacing.s5 + 2,
            left: PetSpacing.s2,
            right: PetSpacing.s2,
          ),
          child: Icon(
            LucideIcons.arrowRight,
            size: 16,
            color: PetColors.textTertiary,
          ),
        ),
        Expanded(
          child: _CareStat(
            label: nextLabel,
            value: messages.careDate(next),
            caption: nextCaption,
            captionColor: _careToneInk(nextTone),
          ),
        ),
      ],
    );
  }
}

/// 两栏里的一栏：小标签 + 大日期 + 一行相对说法。
class _CareStat extends StatelessWidget {
  const _CareStat({
    required this.label,
    required this.value,
    required this.caption,
    this.captionColor,
  });

  final String label;
  final String value;
  final String caption;
  final Color? captionColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.caption.copyWith(
            color: PetColors.textTertiary,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(height: PetSpacing.s1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.pageTitle,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.caption.copyWith(
            color: captionColor ?? PetColors.textSecondary,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// 记录状态（`还有 40 天` / `已超 9 天` / `按医嘱`）在记录卡上的字色。
Color _careToneInk(CareStateTone tone) => switch (tone) {
  CareStateTone.warn => PetColors.taskSkinReward,
  CareStateTone.danger => PetColors.danger,
  CareStateTone.info => PetColors.success,
  CareStateTone.mute => PetColors.textTertiary,
};

/// 底部悬浮「记录」条：本页唯一的主行动（2026-11-25 取代原来的门店悬浮条）。
///
/// 条身不占正文高度、浮在正文之上（`CarePageScaffold.bottomOverlay`）；正文按
/// [_CareRecordDock.totalHeight] 在底部留白，滚到最底时最后一行入口停在条上方。
class _CareRecordDock extends StatelessWidget {
  const _CareRecordDock({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;

  /// 为空 = 禁用（还没有宠物档案时仍然画珊瑚主行动，只是点不动）。
  final VoidCallback? onTap;

  static const double buttonHeight = 52;
  static const double topGap = PetSpacing.s2;
  static const double bottomGap = PetSpacing.s3;

  /// 悬浮条从正文底边到屏幕底（安全区之外）占用的总高度。
  static const double totalHeight = topGap + buttonHeight + bottomGap;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PetSpacing.s3,
        topGap,
        PetSpacing.s3,
        safeBottom + bottomGap,
      ),
      child: PetPrimaryActionButton(
        label: label,
        onTap: onTap,
        height: buttonHeight,
        radius: PetRadius.round,
        fontSize: PetTextSize.button,
        leading: Icon(
          LucideIcons.pencil,
          size: 18,
          // 禁用态的面片是米白平底，白笔形会看不见，跟着换次要字色。
          color: onTap == null ? PetColors.textTertiary : PetColors.onCoral,
        ),
        leadingGap: PetSpacing.s2,
        semanticLabel: semanticLabel,
      ),
    );
  }
}

/// 记录卡里的一行事实：左标签（`多久一次`）+ 右值（周期 / 日期）。
class _CareFactRow extends StatelessWidget {
  const _CareFactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: _NoteGeometry.factLabelWidth,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.caption.copyWith(
              color: PetColors.textTertiary,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s2),
        Expanded(
          child: Text(
            value,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.label.copyWith(
              color: PetColors.text,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// 正文入口行：贴纸 + 标题 + 副标题 + 箭头。
///
/// 2026-11-25 起两处共用：「在家怎么做」（步骤数 · 时长）与「看看附近门店」
/// （从底部悬浮条下沉到正文）。只负责跳转，不在本页展开内容。
class _CareEntryRow extends StatelessWidget {
  const _CareEntryRow({
    required this.cardKey,
    required this.iconAsset,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final Key cardKey;
  final String iconAsset;
  final String title;
  final String detail;
  final VoidCallback onTap;

  /// 贴纸边长：与分区标题那枚同档（28）。
  static const double _iconSize = 28;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: cardKey,
      onTap: onTap,
      borderRadius: PetRadius.card,
      semanticLabel: '$title，$detail',
      child: Container(
        padding: const EdgeInsets.all(PetSpacing.s3),
        decoration: BoxDecoration(
          color: PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.card),
          border: Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Row(
          children: <Widget>[
            PetStickerIcon(iconAsset, size: _iconSize),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.cardTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            const Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 分区标题（原型 `.section-line h3`）；目前只剩疫苗页「要打的疫苗」用。
class _CareSectionTitle extends StatelessWidget {
  const _CareSectionTitle({required this.text, this.iconAsset});

  final String text;

  /// 标题左侧的可选成品贴纸；为空时不占位。
  final String? iconAsset;

  /// 贴纸边长：28 与 17 号标题同高。用户口径 2026-10-30：「所有使用这个图标的地方
  /// 的图标大小不对，太小了」。
  static const double _iconSize = 28;

  @override
  Widget build(BuildContext context) {
    final iconAsset = this.iconAsset;
    return Padding(
      padding: const EdgeInsets.fromLTRB(PetSpacing.s1, 2, PetSpacing.s1, 0),
      child: Row(
        children: <Widget>[
          if (iconAsset != null) ...[
            PetStickerIcon(iconAsset, size: _iconSize),
            const SizedBox(width: PetSpacing.s1 + 2),
          ],
          Expanded(
            child: Text(
              text,
              textScaler: PetType.fixedTextScaler,
              style: PetTypography.section,
            ),
          ),
        ],
      ),
    );
  }
}
