import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_food_safety_catalog.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../pet_food/pet_food_daily_plan.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/app_disclaimer_button.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_food_combo_artwork.dart';
import '../widgets/pet_solid_action_face.dart';
import '../widgets/pet_food_day_combo_card.dart';
import '../widgets/pet_food_safety_widgets.dart';
import '../widgets/pet_food_weight_prompt_dialog.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_weight_picker.dart';
import 'pet_food_day_combo_page.dart';
import 'pet_food_scan_flow.dart';
import 'pet_food_nutrition_page.dart';
import 'pet_food_safety_page.dart';

import '../theme/pet_typography.dart';

/// 营养页（一级页，首页快捷入口与页面顶栏都叫「能不能吃」，用户口径 2026-10-23）。
///
/// 用户口径 2026-10-21（逐字）：「我的意思是：整个页面都是今天吃什么，然后切换宠物的
/// 下面是能不能按钮，点击进入原来的能不能页面」——所以这一页只做三块；同日再追加
/// 「我的今日吃什么需要改为 7 日营养套餐推荐」：入口名从「7日营养餐」改为
/// **「能不能吃」**，顶栏同名；页内区块用「为您推荐」：
///
/// ① 宠物卡（是谁 + 「换宠物」）；
/// ② 两枚**无白卡的正方形入口并排**：「能不能吃」（进原来的清单页）+「营养说明」（进
///    独立页）；2026-10-22：「去除抽签决定的入口和相关内容」——摇吃的整支下线。用户口径 2026-10-21：
///    「能不能吃和抽签决定不要白色的背景卡片」，同日再追加「营养说明还是变为一个跟
///    能不能吃一样的按钮入口，放在能不能吃的右边，然后点击后到单独的页面」；
/// ③ 为您推荐（标题 + 周一到周日选择器 + 当天的**一份食物搭配**，点卡进详情）。
///
/// 用户口径 2026-10-22：「把7日营养餐里面的三个套餐改掉，就变为一个搭配的概念，不是
/// 套餐了，就是一天需要什么食物搭配在一起」——原来早 / 中 / 晚三张套餐入口收成一张
/// 「一天的搭配」卡；排期规则见 `pet_food_daily_plan.dart`（按品种需求轮换、每天一份
/// 完整主食打底、一周轮换蛋白），展示层把三顿合并成一份食物清单。
///
/// 「为您推荐」标题前那枚图标 36dp。
///
/// 2026-10-21 用户口径「图标不够大」→ 32dp；同日再追加「为您推荐文案和左边的图标稍微
/// 大一些」：图标 32 → **36dp**，标题字号 [PetType.bodyLarge]（16）→ [PetType.section]
/// （20）。礼物盒里的零食细节更清楚，标题也从「卡片标题」提到「分区标题」那一档；
/// 上下间距（s5 / s3）与右侧「7天营养搭配」小入口保持原样。
/// 「能不能吃」页里所有**图片按钮**的统一基准边长。
///
/// 用户口径 2026-10-28（逐字）：「能不能吃里面除了返回按钮，其他图片按钮一样大」——
/// 右上角免责、区块标题前的礼物盒、三枚入口卡的主图，全部走这一档（实际尺寸再乘
/// `petFoodVisualScaleOf`）。返回键不在此列（它是全 App 统一的 44dp 触控）。
const double _petFoodVisualIconSize = 36;

/// 「为您推荐」标题前那枚礼物盒的基准边长（与 [_petFoodVisualIconSize] 同档）。
const double _mealPlansTitleIconSize = _petFoodVisualIconSize;

class PetFoodDailyPage extends ConsumerStatefulWidget {
  const PetFoodDailyPage({this.initialPet, super.key});

  /// 首页当前展示的宠物；为空时按账号清单第一只 / 物种通用档兜底。
  final HomePet? initialPet;

  @override
  ConsumerState<PetFoodDailyPage> createState() => _PetFoodDailyPageState();
}

class _PetFoodDailyPageState extends ConsumerState<PetFoodDailyPage> {
  /// 用户手动切过的受众 id（账号宠物 `petId` / 品种档 `breed:品种名`）。
  String? _selectedAudienceId;

  /// 周选择器当前选中的一天（1 = 周一 … 7 = 周日）：默认今天。
  int _selectedWeekday = DateTime.now().weekday;

  /// 页面滚动控制器：营养说明页回来时不再需要定位「为您推荐」（用户口径
  /// 2026-10-22 去掉了那一页页底的「去看本周搭配」按钮）。
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // 这只宠物没记过体重时，进来就把「补体重」的提醒弹出来（用户口径 2026-10-23：
    // 「如果这个宠物在创建宠物档案时没有输入体重，进入页面需要增加一个输入体重的
    // 提醒弹窗」）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_promptWeightIfMissing());
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 当前受众没记过体重时，提醒一次「填了体重，份量更准」。
  ///
  /// 品种档 / 物种通用档（`isGeneric`，从品种目录或没有宠物时进来的虚拟受众）不提醒：
  /// 它们没有账号宠物档案，也没有可保存体重的地方。**分享宠物不提醒**：2026-10-27 起
  /// 改体重只允许宠物所有者（照护成员调用会得到 404），页内只读展示档案里的体重。
  Future<void> _promptWeightIfMissing() async {
    final audience = _resolveAudience(_audiencesOf(ref.read(homePetsProvider)));
    if (audience.isGeneric || !audience.isOwner) return;
    if (audience.weightKg != null) return;
    final messages = PetFoodMessageCatalog(ref.read(appLanguageProvider));
    // 弹窗卡片换成用户提供的狗猫插画卡（用户口径 2026-10-23）。
    final confirmed =
        await showDialog<bool>(
          context: context,
          barrierColor: const Color(0x450F172A),
          builder: (_) => PetFoodWeightPromptDialog(
            messages: messages,
            // 正文点名入口选中的那只宠物（用户口径 2026-10-23）。
            petName: audience.name,
          ),
        ) ??
        false;
    if (!mounted || !confirmed) return;
    await _pickWeight(audience, messages);
  }

  /// 打开体重滚轮，把结果**保存到服务端**并让页面按新体重重算份量。
  ///
  /// 2026-10-27 起体重是宠物档案字段（`pet.weight_kg`）：这里调专用接口
  /// `POST /furball_home/users/pets/{petId}/weight`，成功回包是整只宠物；
  /// 写回 `homePageStateProvider` 后，本页与首页宠物卡都按同一个值重算，不再写本机。
  Future<void> _pickWeight(
    PetFoodAudience audience,
    PetFoodMessageCatalog messages,
  ) async {
    // 双重保险：UI 已经不给分享宠物展示编辑入口，这里再挡一次，避免以后被别的入口复用。
    if (!audience.isOwner) return;
    final repository = ref.read(homeRepositoryProvider);
    if (repository == null) {
      showFurballToast(context, message: messages.weightSaveFailed);
      return;
    }
    final selected = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x3B0F172A),
      builder: (sheetContext) => PetWeightPickerPanel(
        selectedKg:
            audience.weightKg ??
            petDefaultWeightKg(isCat: audience.species == HomePetSpecies.cat),
        safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
        title: messages.weightPickerTitle,
        confirmLabel: messages.weightPickerConfirm,
        onClose: () => Navigator.of(sheetContext).pop(),
        onConfirmed: (value) => Navigator.of(sheetContext).pop(value),
      ),
    );
    if (!mounted || selected == null) return;
    final Stopwatch weightWatch = Stopwatch()..start();
    final result = await repository.updatePetWeight(
      petId: audience.id,
      weightKg: selected,
    );
    if (!mounted) return;
    // 埋点：体重记录写入（04-A §11 `pet_archive.weight_record_result`）——本页的
    // 「补体重」是宠物档案体重字段的另一条真实写入路径。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.weightRecordResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.petFoodDaily,
          flowId: AnalyticsFlowId.petArchive,
          params: <String, Object?>{
            'ok': result is HomeSucceeded<HomePet>,
            if (result case HomeFailed<HomePet>(:final failure))
              'code': failure.serverCode ?? AnalyticsClientCodes.unknown,
            'weightKg': selected,
            'costMs': weightWatch.elapsedMilliseconds,
          },
        );
    switch (result) {
      case HomeSucceeded<HomePet>(:final value):
        // 唯一状态源：首页宠物卡、切换宠物弹层与宠物详情都读 homePageStateProvider。
        // 用它回写后本页 audience 重建，份量按新的 weightKg 自动重算。
        ref.read(homePageStateProvider.notifier).applyUpdatedPet(value);
        // 选完给一条**页面中间**的 toast（用户口径 2026-10-23：「弹窗选择完后，起码来个页面
        // 中间的 toast 提示吧」）；文案只说「已记录哪只宠物、多少 kg」。
        showFurballToast(
          context,
          message: messages.weightSavedToast(
            audience.name,
            petWeightLabel(selected),
          ),
        );
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        showFurballToast(context, message: messages.weightSaveFailed);
    }
  }

  static List<PetFoodAudience> _audiencesOf(List<HomePet> pets) {
    return pets.map(PetFoodAudience.fromHomePet).toList(growable: false);
  }

  /// 品种目录里的一支 → 受众。
  static PetFoodAudience _audienceForBreed(PetBreedOption option) {
    return PetFoodAudience.fromBreed(
      breedName: option.name,
      species: option.species == PetBreedSpecies.cat
          ? HomePetSpecies.cat
          : HomePetSpecies.dog,
    );
  }

  /// 当前受众：手动切过的那只优先，其次入口带进来的那只，再其次账号第一只 / 物种通用档。
  PetFoodAudience _resolveAudience(List<PetFoodAudience> pets) {
    final selectedId = _selectedAudienceId;
    if (selectedId != null) {
      for (final pet in pets) {
        if (pet.id == selectedId) return pet;
      }
      if (selectedId.startsWith(PetFoodAudience.breedIdPrefix)) {
        final breed = selectedId.substring(
          PetFoodAudience.breedIdPrefix.length,
        );
        final option = petBreedOptionFor(breed);
        if (option != null) return _audienceForBreed(option);
      }
    }
    final initial = widget.initialPet;
    if (initial != null) {
      for (final pet in pets) {
        if (pet.id == initial.petId) return pet;
      }
      return PetFoodAudience.fromHomePet(initial);
    }
    if (pets.isNotEmpty) return pets.first;
    return const PetFoodAudience.generic(species: HomePetSpecies.dog);
  }

  Future<void> _openAudiencePicker(PetFoodAudience current) async {
    final picked = await showPetFoodAudiencePicker(
      context,
      pets: _audiencesOf(ref.read(homePetsProvider)),
      selected: current,
      messages: PetFoodMessageCatalog(ref.read(appLanguageProvider)),
      commonMessages: ref.read(commonMessagesProvider),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedAudienceId = picked.id);
  }

  Future<void> _openDayCombo(
    PetFoodDayCombo combo,
    PetFoodMessageCatalog messages,
    PetFoodAudience audience,
  ) async {
    // 2026-10-27 用户口径：「为您推荐下面的套餐，点击进入，左下角还是再闪」——
    // 详情页里除了顶部那张 960×640 横幅，清单每行还有一枚 52dp 缩略图（底色是
    // `surfaceMuted`，第一次解码前只看到那块灰底）。这里把**横幅 + 这次清单里的所有
    // 缩略图**一起预解码，详情页首帧就都有图，不再从灰块跳到实拍图。
    final assets = <String>{
      PetAssets.petFoodMealPlanComboHero(combo.primaryNeed),
      for (final role in PetFoodPlanItemRole.values)
        for (final item in combo.itemsOfRole(role)) ?petFoodPlanItemAsset(item),
    };
    for (final asset in assets) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(asset), context);
      } on Object {
        // 单张失败不影响进入：卡片 / 缩略图自己都有 errorBuilder 兜底。
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => PetFoodDayComboPage(
          combo: combo,
          messages: messages,
          // 详情页里点食材要进介绍页，结论按这一只宠物给。
          audience: audience,
        ),
      ),
    );
  }

  Future<void> _openSafety(PetFoodAudience audience) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => PetFoodSafetyPage(initialAudience: audience),
      ),
    );
  }

  /// 营养说明：进独立页（用户口径 2026-10-21：「点击后到单独的页面」）。
  /// 用户口径 2026-10-22 去掉页底「去看本周搭配 / 换一只宠物」后，这一页不再回传
  /// 任何结果，也不需要回来滚到「为您推荐」。
  Future<void> _openNutrition(PetFoodAudience audience) async {
    await Navigator.of(context).push<void>(
      petSlideRoute<void>(
        pageBuilder: (_) => PetFoodNutritionPage(audience: audience),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = PetFoodMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final pets = _audiencesOf(ref.watch(homePetsProvider));
    final audience = _resolveAudience(pets);
    // 服务端档案里的当前体重：填过就按它算份量；未填写与品种档仍按品种参考体重。
    final petWeightKg = audience.weightKg;
    final week = petFoodWeekPlansFor(
      audience: audience,
      catalog: petFoodSafetyCatalog,
      weightKg: petWeightKg,
    );
    final dayPlan = week.dayOf(_selectedWeekday);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return HomeDetailFrame(
      title: messages.dailyPageTitle,
      messages: homeMessages,
      // 与「能不能吃」页同一枚顶栏免责说明入口。
      trailing: AppDisclaimerButton(
        title: messages.disclaimerTitle,
        message: messages.disclaimerCopy,
        messages: homeMessages,
        // 2026-10-28 用户口径：「能不能吃里面除了返回按钮，其他图片按钮一样大」——
        // 本页所有图片按钮统一到 **36dp**（免责 / 礼物盒 / 三枚入口主图）。
        iconSize: _petFoodVisualIconSize,
      ),
      trailingWidth: AppDisclaimerButton.width,
      centerTitleInHeader: true,
      child: ListView(
        key: const ValueKey('pet-food-daily-scroll'),
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          PetSizes.pageGutter,
          PetSpacing.s4,
          PetSizes.pageGutter,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          // ① 选择的宠物（「营养搭配」页保留换宠物）。
          PetFoodAudienceCard(
            audience: audience,
            messages: messages,
            onSwitch: () => _openAudiencePicker(audience),
            // 同一张卡内、身份区下面的「参考数据」：标题 + 一行体重 + 右侧「修改」
            // （用户口径 2026-10-23：「参考数据应该和顶部的切换宠物模块一体的」）。
            reference: _NutritionReferenceBlock(
              title: messages.weightReferenceTitle,
              value: audience.isGeneric
                  ? messages.referenceWeightLabel(
                      petWeightLabel(dayPlan.combo.referenceWeightKg),
                    )
                  : petWeightKg == null
                  ? messages.weightMissingLabel
                  : messages.currentWeightLabel(petWeightLabel(petWeightKg)),
              // 分享宠物只读：2026-10-27 起改体重仅宠物所有者，入口整体不展示。
              actionLabel: audience.isGeneric || !audience.isOwner
                  ? null
                  : petWeightKg == null
                  ? messages.weightAddLabel
                  : messages.weightEditLabel,
              onTap: audience.isGeneric || !audience.isOwner
                  ? null
                  : () => unawaited(_pickWeight(audience, messages)),
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          // ② 三枚入口并排：能不能吃 / 拍照查食物 / 营养说明（各占三分之一）。
          //
          // 用户口径 2026-10-21：「营养说明还是变为一个跟能不能吃一样的按钮入口，放在
          // 能不能吃的右边，然后点击后到单独的页面，里面就是针对这个品种的所需要的营养的
          // 具体说明页面」；2026-10-22：「去除抽签决定的入口和相关内容」——第三枚
          // 「摇吃的 / 抽签决定」整块下线（转盘页、结果弹窗与相关文案一并删除）。
          Row(
            children: [
              Expanded(
                child: _DailyEntryCard(
                  entryKey: const ValueKey('pet-food-daily-safety-entry'),
                  // 用户口径 2026-10-23：「继续更换营养搭配页面里面的能不能吃、拍照查食物、
                  // 营养说明和为您推荐的图标」——饭碗 + 勾/禁的 3D 成品图。
                  imageAsset: PetAssets.petFoodEntryCanEat,
                  label: messages.pageTitle,
                  semanticLabel: messages.pageTitle,
                  onTap: () => unawaited(_openSafety(audience)),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              // 拍照查食物：放在「能不能吃」**右边**（用户口径 2026-10-23：「拍照查食物的
              // 按钮放在能不能吃的右边呀」），点它直达拍摄页。色相用蓝：与「能不能吃」的绿、
              // 「营养说明」的紫分开，三枚一眼可辨。
              Expanded(
                child: _DailyEntryCard(
                  entryKey: const ValueKey('pet-food-daily-scan-entry'),
                  // 取景框 + 奶酪的 3D 成品图（蓝色一支，与「能不能吃」「营养说明」分开）。
                  imageAsset: PetAssets.petFoodEntryScan,
                  label: messages.scanEntryTitle,
                  semanticLabel: messages.scanEntryShortSemantic,
                  onTap: () => unawaited(
                    openPetFoodScanFlow(
                      context,
                      ref,
                      audience: audience,
                      messages: messages,
                      homePets: ref.read(homePetsProvider),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: _DailyEntryCard(
                  entryKey: const ValueKey('pet-food-daily-nutrition-entry'),
                  // 叶子 + 营养环的 3D 成品图（绿色一支，与另两枚分开）。
                  imageAsset: PetAssets.petFoodEntryNutrition,
                  label: messages.weekNutritionEntry,
                  semanticLabel: messages.weekNutritionEntrySemantic,
                  onTap: () => unawaited(_openNutrition(audience)),
                ),
              ),
            ],
          ),
          // 入口与上下两块统一成 s3（用户口径 2026-10-22：「能不能吃和营养说明和上面
          // 模块和下面模块的距离有点太大了，且上下间距应该一样」）——原来上面 s3、
          // 下面 s5，下方比上方松一档，读起来两枚入口像被下面推开。
          const SizedBox(height: PetSpacing.s3),
          // ③ 为您推荐：标题 + 周一到周日选择器 + 当天的**一份食物搭配**。
          //
          // 用户口径 2026-10-22：「把7日营养餐里面的三个套餐改掉，就变为一个搭配的概念，
          // 不是套餐了，就是一天需要什么食物搭配在一起」——原来早 / 中 / 晚三张套餐卡
          // 收成一张「一天的搭配」卡，点开看这一天按类别配好的食物与一天份量。
          // 标题前那枚**打开的礼物盒**（用户口径 2026-10-21：「推荐套餐前面加上这个
          // 图标」，区块标题为「为您推荐」）——包里的素材已去白底，压在奶油色页面上不会露出白方块。
          Row(
            key: const ValueKey('pet-food-meal-plans-title'),
            children: [
              Image.asset(
                PetAssets.petFoodEntryRecommend,
                width: _mealPlansTitleIconSize * petFoodVisualScaleOf(context),
                height: _mealPlansTitleIconSize * petFoodVisualScaleOf(context),
                filterQuality: FilterQuality.medium,
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  messages.mealPlansTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          _PetFoodWeekdaySelector(
            selected: _selectedWeekday,
            messages: messages,
            onSelected: (weekday) => setState(() => _selectedWeekday = weekday),
          ),
          const SizedBox(height: PetSpacing.s3),
          PetFoodDayComboCard(
            combo: dayPlan.combo,
            messages: messages,
            onTap: () =>
                unawaited(_openDayCombo(dayPlan.combo, messages, audience)),
          ),
        ],
      ),
    );
  }
}

/// 宠物卡**内部**、身份区下面的「参考数据」块（用户口径 2026-10-23）。
///
/// 用户口径（逐字）：「参考数据应该和顶部的切换宠物模块一体的」——所以它不是卡外独立一块，
/// 也不是卡里再套一层白卡：同一张宠物卡里先头像 / 名字 / 换宠物，再一行小号灰字标题
/// 「参考数据」，下面一行「体重：12.0 kg」，右侧「修改」；点整行进滚轮。
///
/// 参考体重档（品种 / 物种通用档）没有可改的记录：右侧不给动作、整行不可点。
class _NutritionReferenceBlock extends StatelessWidget {
  const _NutritionReferenceBlock({
    required this.title,
    required this.value,
    required this.actionLabel,
    required this.onTap,
  });

  /// 块标题（「参考数据」）。
  final String title;

  /// 数据行的值（`体重：12.0 kg` / `参考体重：4.0 kg` / `体重：未填写` / 读取中 / 失败）。
  final String value;

  /// 右侧动作词；`null` = 不可点（参考体重档 / 加载中）。
  final String? actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      // 行高收到 30：用户口径 2026-10-23「参考数据模块占了那么大的空间呀，上下太大」
      // ——原来按 44 的触控高度撑开，13 号字压在里面上下各空一大截；「修改」是次要动作，
      // 30dp 的整行点击区够用。
      constraints: const BoxConstraints(minHeight: 30),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              // 用户口径 2026-10-23：「参考数据是标题，体重那一行不要那么大、突出」——
              // 十六号半粗的一行压在标题下面，读起来比标题还像标题；收到 13 号常规字重，
              // 让「参考数据」保持标题位、体重只是一行资料。
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
          if (actionLabel case final action?) ...[
            const SizedBox(width: PetSpacing.s3),
            // 「修改」往左收（用户口径 2026-10-23：「体重右边的修改文位置稍微左移一些」，
            // 随后「再移一些」）：动作文字右侧先留 8dp、再收到 16dp，离卡片内边距更远一档。
            // 整行仍是点击区。
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                action,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.coralDeep,
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Column(
      key: const ValueKey('pet-food-reference-block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 标题加粗（用户口径 2026-10-23：「标题加粗」）；不再左右微调内缩——
        // 体重那一行的最左边要和标题最左边对齐（同一条 0 基线）。
        Text(
          title,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: 4),
        if (onTap == null)
          row
        else
          PetPressable(
            key: const ValueKey('pet-food-edit-weight'),
            onTap: onTap,
            semanticLabel: actionLabel == null ? value : '$value，$actionLabel',
            borderRadius: PetRadius.sm,
            child: row,
          ),
      ],
    );
  }
}

/// 「营养搭配」页里的一枚正方形入口卡（能不能吃 / 拍照查食物 / 营养说明共用）。
///
/// 用户口径 2026-10-21：「背景卡片也是正方形，然后图标在上，文案在下，不要那个小文案」
/// ——100dp 方卡里只有「图标 + 一行字」；并排时靠 [entryKey] 区分（行为与文案全由调用方给，
/// 组件不承担路由）。
///
/// 2026-10-23 用户口径：「继续更换营养搭配页面里面的能不能吃、拍照查食物、营养说明和
/// 为您推荐的图标」——三枚入口的图标统一换成需求方给的 3D 成品图（自带底板），组件不再
/// 自绘渐变底板，只展示 48dp 方图。
class _DailyEntryCard extends StatelessWidget {
  const _DailyEntryCard({
    required this.entryKey,
    required this.imageAsset,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final Key entryKey;

  /// 3D 成品图标（320×320 透明画布，自带圆角底板）。
  final String imageAsset;

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  /// 方形入口的边长。100dp 与首页快捷入口那一格（约 79dp 宽 + 44dp 图标）同量级，
  /// 放进这一页的整宽列表里读起来就是一枚独立入口，不再是一条横条。
  ///
  /// 2026-10-21 用户口径：「能不能吃和抽签决定不要白色的背景卡片」——外层那层
  /// 白卡 / 描边 / 落影整块下线，只留方形图标 + 一行文案，直接落在页面上。
  /// 入口卡高度（基准）：主图 48 → 36 后，卡高同步 100 → 88。
  static const double _baseSize = 88;

  /// 入口主图基准边长——与页面里其它图片按钮同一档（见 [_petFoodVisualIconSize]）。
  static const double _baseIconSize = _petFoodVisualIconSize;

  @override
  Widget build(BuildContext context) {
    // 2026-10-28 用户口径「能不能吃页面的…其他图片图标也适配一下页面」：卡片高与图标
    // 都乘页面比例（基准 100 / 48），窄屏收、宽屏放，三枚入口的相对比例不变。
    final scale = petFoodVisualScaleOf(context);
    final size = _baseSize * scale;
    final iconSize = _baseIconSize * scale;
    return PetPressable(
      key: entryKey,
      onTap: onTap,
      borderRadius: PetRadius.card,
      semanticLabel: semanticLabel,
      child: SizedBox(
        width: double.infinity,
        height: size,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 图标在上、文案在下（与首页快捷入口同一套「方图 + 一行字」）。
            Image.asset(
              imageAsset,
              width: iconSize,
              height: iconSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              cacheWidth: (iconSize * 3).round(),
              excludeFromSemantics: true,
            ),
            const SizedBox(height: PetSpacing.s2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 周一到周日选择器：7 等分小胶囊，选中档 3D 珊瑚片（主面 + 底座），未选中白卡。
///
/// 用户口径 2026-10-21：「你看是不是要弄一个周一到周日的选择器」——7 天排期的入口
/// 放在「为您推荐」标题下方，默认落在今天（`DateTime.now().weekday`），切换只改
/// 当天展示的三餐，不重拉数据。
///
/// 2026-11-24 用户口径（逐字）：「为您推荐的周一到周日的切换也是，需要重写一下」——
/// 与「一周所需营养」那排营养元素标题条**同一套几何与阴影**：档位盒 44（主面 40 +
/// 4dp 底座），选中片走 `PetSolidActionFace` 默认柔影（与全 App 红色主按钮同档），
/// 未选中胶囊白底 + 中性灰字（原 `secondaryInk` 是近黑，读起来比选中档还重）。
class _PetFoodWeekdaySelector extends StatelessWidget {
  const _PetFoodWeekdaySelector({
    required this.selected,
    required this.messages,
    required this.onSelected,
  });

  /// 1 = 周一 … 7 = 周日。
  final int selected;
  final PetFoodMessageCatalog messages;
  final ValueChanged<int> onSelected;

  /// 档位主面高度（未选中胶囊的高度）。
  static const double _faceHeight = 40;

  /// 选中片的 3D 底座厚度（与营养元素标题条同值）。
  static const double _thumbDepth = 4;

  /// 档位盒高 = 主面 + 底座。
  static const double _boxHeight = _faceHeight + _thumbDepth;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Row(
      children: <Widget>[
        for (var index = 0; index < 7; index++) ...[
          if (index > 0) const SizedBox(width: PetSpacing.s1),
          Expanded(
            child: Semantics(
              selected: selected == index + 1,
              child: PetPressable(
                onTap: () => onSelected(index + 1),
                borderRadius: PetRadius.sm,
                semanticLabel: messages.weekdaySemantic(index + 1),
                // 选中片的底座与柔影画到档位盒下沿，这层不能裁。
                clip: false,
                child: SizedBox(
                  height: _boxHeight,
                  child: selected == index + 1
                      // 2026-10-28 用户口径（逐字）：「为您推荐的周几选择的按钮，怎么
                      // 按钮还不是3d的」——选中档走 3D 面片（珊瑚主行动 + 4dp 底座）。
                      ? PetSolidActionFace(
                          height: _boxHeight,
                          depth: _thumbDepth,
                          radius: PetRadius.sm,
                          tone: PetSolidActionTone.primary,
                          child: Text(
                            messages.weekdayShort(index + 1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.onCoral,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(bottom: _thumbDepth),
                          child: AnimatedContainer(
                            duration: reduceMotion
                                ? Duration.zero
                                : PetMotion.fast,
                            height: _faceHeight,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: PetFlatButtons.secondaryFace,
                              borderRadius: BorderRadius.circular(PetRadius.sm),
                              border: Border.all(
                                color: const Color(0xFFF3F4F6),
                                width: PetFlatButtons.borderWidth,
                              ),
                            ),
                            child: Text(
                              messages.weekdayShort(index + 1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: PetType.fixedTextScaler,
                              style: const TextStyle(
                                // 2026-11-24：未选中文案用中性灰，别比选中档还重。
                                color: PetColors.textNeutral,
                                fontSize: PetTextSize.caption,
                                height: PetTextHeight.single,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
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
