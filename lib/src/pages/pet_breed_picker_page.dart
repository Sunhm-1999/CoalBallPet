import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';
import '../first_use/first_use_messages.dart';
import '../pet_breed_wiki/pet_breed_wiki_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_breed_wiki_widgets.dart';
import '../widgets/pet_centered_content.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_search_field.dart';

import '../theme/pet_typography.dart';

// —— 版式常量（2026-11-02 物种品种选择页改版：物种选择卡 + 单列品种行）——
//
// 页面里所有间距 / 尺寸只在这一个区段里定义，下面的组件一律引用它们（AGENTS §51：
// 不在 UI 里散落字面量）。改动几何先改这里。

/// 内容区左右留白（搜索框、物种卡、品种行同一份，保证左边缘一条线）。
const double _sideInset = 20;

/// 顶栏高度：标题 + 返回键一行（`_PickerHeader` 的 `Positioned` 几何按它排）。
const double _pickerHeaderHeight = PetSizes.pageHeaderHeight;

/// 品种行：`Container` 高 54 + 行距 8 ⇒ 行槽位恒为 **62dp**。
///
/// 行槽位与文案长度、字号缩放都无关，所以列表能给出固定 `itemExtent`：滚动偏移 ↔ 下标
/// 直接换算（开页定位用），滚动条几何也更精确。行高 54dp 配 32dp 品种头像，上下各留 11dp。
const double _breedRowHeight = 54;
const double _breedRowGap = 8;
const double _breedRowExtent = _breedRowHeight + _breedRowGap;

/// 行前品种头像边长（取用一律走 [PetBreedOption.avatarAsset]：专属图 → 通用犬 → 通用猫）。
const double _breedAvatar = 32;

/// 建档页「修改物种与品种」的**整页选择器**。
///
/// ## 页面结构（用户口径 2026-11-02）
///
/// 顶部返回 + 标题，下面是一列**搜索框 → 两张物种卡 → 单列品种行**：
///
/// 1. **物种卡**（狗 / 猫两张平分，各带自己的物种头像）——物种是最外层的分类，页内一眼
///    看得见、一下点得动；卡上**不显示条目数**（用户口径 2026-11-02 去掉数量展示）；
/// 2. **品种行**（单列：品种头像 + 品种名 + 色号 + 选中对勾）——一行一个品种读起来就是
///    一份名称列表，长名字（`边境牧羊犬-咖啡/红棕`）不再被三列格子挤到省略号；
///    行槽位恒定 [_breedRowExtent]，开页定位按它精确换算。
///
/// **品种里不带年龄**（用户口径 2026-11-02）：页内那排「全部 / 幼年 / 成年」胶囊已删除，
/// 而且目录里的 `xx-幼犬` / `xx-幼猫` **年龄档条目本身也不进列表**（[petBreedIsYoungStage]
/// 过滤）——同一品种只出现成年那一条（`哈士奇`，不会再有 `哈士奇-幼犬` 这一行）。年龄是
/// **独立维度**：建档页的「年龄阶段」那一栏给档位（识别建议或用户手选），宠物卡按宠物年龄
/// 推导档位，帧动画再按档位取幼年素材（幼犬 / 幼猫的云端与包内素材一支都没少）。
/// 老落库值 / 老识别文案里的年龄后缀，展示与打勾都按 [petBreedCanonicalName] 归一到成年
/// 条目。[PetBreedPickerPage.ageStage] 因此变成**只作记载、既不收窄列表也不参与选项**的
/// 入参（见其注释）。
///
/// 这同时修掉了「搜一个「银」只看到一半银毛品种」的观感：以前默认档位落在幼年时，
/// `英国短毛猫-银渐层` 会被挡在外面。
///
/// 为什么还是整页而不是底部弹层：品种有 200+ 条，弹层高度装不下、搜索时列表还要能一直滚；
/// 整页也让「改完就回去」这条路径一眼可见（左上角返回）。
///
/// 它是**流程内的一层**（与相机页、年龄选择弹层同一套做法：由建档页的 Stack 按
/// `pickerMode` 挂载），不走 `Navigator.push`——建档流程整体是「单路由 + 阶段机」，
/// 插一条真实路由会让返回栈语义与 `PopScope` 拦截逻辑分叉（见 AGENTS §35）。
///
/// ## 选中回调
///
/// 选中后回调**物种 + 品种**两项：目录里每行本来就带物种，所以选「狗狗 · 柴犬」会同时把
/// 物种和品种交回调用方（建档页据此允许跨物种；详情页用 [species] 把列表收窄到当前物种内，
/// 见该字段的注释）。
///
/// ## 搜索（模糊匹配）
///
/// 搜索框走 [PetBreedOption.matches]，命中分三层：**整串包含** → 「品种词 + 毛色词」分段
/// → **全字包含**（查询里每一个字都在本项的名字 / 别名 / 英文名 / 毛色里出现过，顺序不限）。
/// 于是输入「银」就会列出当前物种下**所有带银的品种**——狗只剩 `银狐犬`（「雪纳瑞犬-黑银色」
/// 2026-11-02 已按用户口径从目录里删掉，带银的雪纳瑞写法一律归一到裸名「雪纳瑞犬」，见
/// `petBreedOptionFor` 的特征词特例；「雪纳瑞犬」本身不带银字，不会被这一笔画出来）；
/// 猫：`英国短毛猫-银渐层` / `-银点`、`缅因猫-银白`，以及它们各自的 `-幼猫` 条目；
/// 「银猫」「英短银」这类记不全的名字也能命中。搜索**只在当前物种内**做（物种卡是浏览
/// 用的分类），一个都没命中时空态会给一枚**跨物种**的近似建议（见 `_suggestion`）。
///
/// ## 打开定位（用户口径 2026-10-26，保留）
///
/// **一进来就把当前选中的品种顶到列表顶部**——在档案页点「修改」跳进来、或在宠物详情页
/// 点「品种」行，看到的都是"现在选的是哪一支"，不用自己从 200 条里翻。行槽位恒定
/// [_breedRowExtent]，所以「下标 → 滚动偏移」是一次精确换算（[_jumpToOffset]）；选中项
/// **不在当前列表里**（目录认不出的服务端自由文本、或属于另一个物种）时不定位，停在顶部。
///
/// ## 国际化（2026-10-08）
///
/// `PetBreedOption.name` 与 `PetBreedSpecies.label` 是**落库值与关键词匹配值**，任何语言下
/// 都不变（`ValueKey` / 打勾判定 / 回传值都用它）；界面上的**展示名**走
/// `displayName(language)` / `displayLabel(language)`，色号走
/// [PetBreedOption.hairColorDisplayName]。
class PetBreedPickerPage extends StatefulWidget {
  const PetBreedPickerPage({
    required this.safeTop,
    required this.safeBottom,
    required this.petType,
    required this.selectedBreed,
    required this.onBack,
    required this.onSelected,
    this.species,
    this.messages = const FirstUseMessageCatalog.chinese(),
    this.creationWizard = false,
    this.onNext,
    this.backSemanticLabel,
    this.subtitle,
    this.belowHeader,
    super.key,
  });

  final double safeTop;
  final double safeBottom;

  /// 当前物种文案（`'狗狗' / '猫咪'`），用来给已选项打勾、并作为物种卡的初始档。
  final String petType;

  /// 当前品种名，用来给已选项打勾。
  final String selectedBreed;

  /// **只展示该物种的品种**；`null` = 列表默认按 [petType] 推（认不出物种时落狗）。
  ///
  /// 为什么需要它（2026-10-19 产品口径）：**不允许跨物种修改**。建档时用户可以自由
  /// 选狗或猫，但宠物详情页改的是"这只已经存在的宠物"，服务端对物种与当前宠物不一致的
  /// 请求一律 `400 USER_REQUEST_FIELD_INVALID`。因此详情页传当前宠物物种把列表收窄到
  /// 同物种内 —— 用户看得见的只有能选的那些，不会选了才被服务端拒掉。
  ///
  /// 它同时是**物种卡的初始档**：页面顶部那两张物种卡默认选中它，用户想改就点另一张
  /// （建档页不传 = 默认选中 [petType]，两张都可点）。
  final PetBreedSpecies? species;

  /// 页面文案与展示语言；默认中文，保持既有调用点与测试的中文口径。
  final FirstUseMessageCatalog messages;

  /// 「添加宠物」向导模式：只展示 [petType] 对应物种的品种，不显示猫狗切换卡，
  /// 点一行只选中不关闭，底部依次出现「拍照识别」与「下一步」。
  ///
  /// 默认为 `false` 时保持现有宠物详情页的选品种行为不变。
  final bool creationWizard;

  /// 向导模式底部的「下一步」；是否允许空选由调用方校验并提示。
  final VoidCallback? onNext;

  /// 返回键语义覆盖。继续完善流程里用通用的「返回」，不再沿用建档向导的说法。
  final String? backSemanticLabel;

  /// 可选的页头副标题（继续完善流程显示「第 N 步 / 共 5 步」）。
  final String? subtitle;

  /// 页头与搜索框之间的可选内容（继续完善流程放步骤条）。
  final Widget? belowHeader;

  final VoidCallback onBack;
  final void Function(PetBreedSpecies species, String breed) onSelected;

  @override
  State<PetBreedPickerPage> createState() => _PetBreedPickerPageState();
}

class _PetBreedPickerPageState extends State<PetBreedPickerPage> {
  final TextEditingController _search = TextEditingController();
  final ScrollController _list = ScrollController();

  /// 物种卡当前选中档：调用方传了 [PetBreedPickerPage.species] 就用它，否则按
  /// [PetBreedPickerPage.petType] 推（认不出物种时**不猜**，落回狗——目录里狗在前）。
  late PetBreedSpecies _species;

  @override
  void initState() {
    super.initState();
    _species =
        widget.species ??
        petBreedSpeciesOf(widget.petType) ??
        PetBreedSpecies.dog;
    // 打开定位（见类注释）：把当前选中项滚到列表顶部。放在**首帧之后**做，是因为列表高度
    // 由 `Expanded` 决定、布局前拿不到 `maxScrollExtent`，夹取偏移要用它。只做一次：选中
    // 一项后调用方就关掉这一页（`pickerMode = null`），下一帧是新的 `State`。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _locateSelectedBreed();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _list.dispose();
    super.dispose();
  }

  /// 当前**能选什么**：物种收窄在前、搜索过滤在后。
  /// `build()` 与开页定位 [_locateSelectedBreed] 共用这一份判定（不能漂）。
  ///
  /// **年龄档条目不进选项**（用户口径 2026-11-02：品种里不带年龄）：目录里那些 `xx-幼犬` /
  /// `xx-幼猫` 条目（[petBreedIsYoungStage]）一律过滤掉，同一品种只出现成年那一条；老落库值 /
  /// 老识别文案里的年龄后缀由 [petBreedCanonicalName] 归一到成年条目，所以打勾也落在成年
  /// 那一条上。幼年形象不在这里选——建档页的「年龄阶段」给档位（识别建议或用户手选），
  /// 宠物卡按宠物年龄推导档位，帧动画再按档位取幼年素材（见 `pet_idle_animations.dart`）。
  List<PetBreedOption> _visibleOptions() {
    return petBreedCatalog
        .where(
          (option) =>
              option.species == _species &&
              !petBreedIsYoungStage(option) &&
              option.matches(_search.text),
        )
        .toList(growable: false);
  }

  /// 当前选中品种在 [options] 里的下标；不在这一份列表里时返回 `null`
  /// （**目录认不出**的旧落库值 / 服务端自由文本，或属于另一个物种）。
  int? _selectedOptionIndex(List<PetBreedOption> options) {
    // 与打勾同一份判定：目录规范名（旧值由 `legacyNames` 归一），再按物种 + 名字同时匹配。
    final selectedBreed = petBreedCanonicalName(widget.selectedBreed);
    final index = options.indexWhere(
      (option) => option.species == _species && option.name == selectedBreed,
    );
    return index < 0 ? null : index;
  }

  /// 把当前选中的那一行**顶到列表顶部**（与 [_jumpToOffset] 同一套换算与夹取口径）。
  void _locateSelectedBreed() {
    final options = _visibleOptions();
    final index = _selectedOptionIndex(options);
    if (index == null || index == 0) return;
    _jumpToOffset(index * _breedRowExtent);
  }

  /// 筛选 / 搜索变了：结果一律从**列表顶部**看起（开页定位可能已经把列表滚到很靠后，
  /// 留着那个偏移筛选结果会停在中间 / 底部，用户前后都看不全）。
  void _resetListForSearch() {
    if (_list.hasClients && _list.offset != 0) _list.jumpTo(0);
  }

  /// 跳到指定偏移（夹在可滚动范围内）：开页定位用。
  void _jumpToOffset(double offset) {
    if (!_list.hasClients) return;
    _list.jumpTo(offset.clamp(0.0, _list.position.maxScrollExtent));
  }

  /// 切物种：物种换了列表跟着换，回到顶部。
  void _selectSpecies(PetBreedSpecies species) {
    if (species == _species) return;
    setState(() => _species = species);
    _resetListForSearch();
  }

  /// 搜索一条都命中不到时给出的**近似品种**建议（用户口径 2026-11-01：空态不留死路）。
  ///
  /// 判据是"用户敲的这一串**包含**某一支的名字"——空态只发生在没有任何一支名字里含用户输入
  /// 时，所以这里必须反着比：`哈士奇犬` / `金毛狗狗` / `布偶猫咪` 这类**多打了一个后缀字**的
  /// 写法都含得住目录里的「哈士奇」/「金毛巡回犬」/「布偶猫」。命中多支时取**名字最长**的
  /// 那一支（`英短蓝猫` 同时含「英短」与「蓝猫」，取更具体的「英国短毛猫-蓝猫」）。
  ///
  /// ⚠ **跨物种找**（与列表收窄刻意相反）：物种卡是"浏览"用的收窄，用户在搜索框里敲什么才是
  /// 他真想要的那一支。不给跨物种建议的话，"狗狗"档里敲「布偶」会是一片死路（空态 + 让用户
  /// 换词），而这在**建档页**（不传 [PetBreedPickerPage.species]、物种卡可切）是最常走的一条：
  /// 用户先把物种留在狗上开始挑，想起自家是猫就直接搜了。建议按钮上会写明物种
  /// （`猫咪 · 布偶猫`），点下去物种与品种一起回传。
  ///
  /// **不做拼写纠错**、也不建议目录外的自由文本：回传值必须是目录里的落库名，否则服务端
  /// `petBreed` 与宠物卡的素材匹配都会漂。
  PetBreedOption? _suggestion() {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return null;
    PetBreedOption? best;
    for (final option in petBreedCatalog) {
      // 向导模式只能选到当前类型的品种，近似建议也不能把用户带到另一个物种。
      if (widget.creationWizard && option.species != _species) continue;
      final needles = <String>[
        option.name.toLowerCase(),
        option.englishName.toLowerCase(),
        for (final alias in option.aliases) alias.toLowerCase(),
      ].where((needle) => needle.isNotEmpty);
      // 名字太短（单字）时"包含"几乎没有区分度，跳过。
      if (!needles.any(
        (needle) => needle.length >= 2 && query.contains(needle),
      )) {
        continue;
      }
      if (best == null || option.name.length > best.name.length) best = option;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.messages.language;
    // 打勾按**目录里的规范名**比：目录项改名（如「高加索犬」→「高加索犬-幼犬」）后，
    // 老数据 / 识别文案仍能把对应那一行打上勾（旧值由 `legacyNames` 归一）。
    final selectedBreed = petBreedCanonicalName(widget.selectedBreed);
    // 物种 → 搜索（与开页定位共用同一份判定，见 [_visibleOptions]）。
    final options = _visibleOptions();

    return Material(
      key: const ValueKey('pet-breed-picker-page'),
      color: Colors.transparent,
      child: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          // 宽屏（折叠屏展开 / iPad）下内容限宽居中，背景仍铺满；手机竖屏原样透传。
          PetCenteredContent(
            child: Column(
              children: [
                SizedBox(height: widget.safeTop),
                SizedBox(
                  height: _pickerHeaderHeight,
                  child: _PickerHeader(
                    title: widget.messages.chooseBreedTitle,
                    backLabel:
                        widget.backSemanticLabel ??
                        (widget.creationWizard
                            ? widget.messages.backToPetTypeSemantic
                            : widget.messages.backToPetProfileSemantic),
                    subtitle: widget.subtitle,
                    onBack: widget.onBack,
                  ),
                ),
                if (widget.belowHeader != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      _sideInset,
                      PetSpacing.s1,
                      _sideInset,
                      PetSpacing.s2,
                    ),
                    child: widget.belowHeader,
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    _sideInset,
                    0,
                    _sideInset,
                    widget.creationWizard ? 0 : 12,
                  ),
                  child: PetSearchField(
                    fieldKey: const ValueKey('pet-breed-picker-search'),
                    clearKey: const ValueKey('pet-breed-picker-search-clear'),
                    controller: _search,
                    hintText: widget.messages.breedSearchHint,
                    clearSemanticLabel:
                        widget.messages.breedSearchClearSemantic,
                    onChanged: (_) {
                      _resetListForSearch();
                      setState(() {});
                    },
                  ),
                ),
                if (!widget.creationWizard) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _sideInset),
                    // 2026-10-26 用户口径：「布局和文案要跟品种百科里面的一样」——直接用
                    // 品种百科那一份物种分段条 [PetBreedWikiSpeciesTabs]（胶囊轨道 + 珊瑚
                    // 高光胶囊 + 28→42dp 的 3D 头像、档名「汪星人 / 喵星人」）；本页不再
                    // 自己画两张平分大卡，布局与文案都只有一处定义。
                    child: PetBreedWikiSpeciesTabs(
                      selected: _species,
                      messages: PetBreedWikiMessageCatalog(language),
                      onSelected: _selectSpecies,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Expanded(
                  child: options.isEmpty
                      ? _PickerEmpty(
                          message: widget.messages.breedSearchEmpty,
                          suggestion: _suggestion(),
                          suggestionPrefix:
                              widget.messages.breedSuggestionPrefix,
                          language: language,
                          onSuggestion: (option) =>
                              widget.onSelected(option.species, option.name),
                        )
                      : ListView.builder(
                          key: const ValueKey('pet-breed-picker-list'),
                          controller: _list,
                          padding: EdgeInsets.fromLTRB(
                            _sideInset,
                            0,
                            _sideInset,
                            widget.creationWizard
                                ? PetSpacing.s4
                                : PetSpacing.s4 + widget.safeBottom,
                          ),
                          // 行槽位**恒定**（[_breedRowExtent]，与文案 / 字号缩放无关）⇒
                          // 「下标 → 滚动偏移」是一次精确换算，开页定位与列表几何不受条目
                          // 文案影响。
                          itemExtent: _breedRowExtent,
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options[index];
                            final displayName = option.displayName(language);
                            return _BreedRow(
                              option: option,
                              displayName: displayName,
                              speciesLabel: option.species.displayLabel(
                                language,
                              ),
                              selected:
                                  option.species == _species &&
                                  selectedBreed == option.name,
                              onTap: () => widget.onSelected(
                                option.species,
                                option.name,
                              ),
                            );
                          },
                        ),
                ),
                if (widget.creationWizard)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _sideInset,
                      PetSpacing.s2,
                      _sideInset,
                      PetSpacing.s4 + widget.safeBottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PetPrimaryActionButton(
                          key: const ValueKey('pet-breed-picker-next'),
                          label: widget.messages.nextStepAction,
                          onTap: widget.onNext,
                          height: PetSizes.controlLarge,
                          fontSize: PetTextSize.cardTitle,
                          fontWeight: PetTextWeight.heavy,
                          keepPrimaryFaceWhenDisabled: true,
                          feedback: PetPressFeedback.none,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerHeader extends StatelessWidget {
  const _PickerHeader({
    required this.title,
    required this.backLabel,
    required this.onBack,
    this.subtitle,
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.micro.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          left: _sideInset,
          child: Center(
            child: Semantics(
              button: true,
              label: backLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBack,
                // 返回键自带整枚面片（`BackArrowIcon`：奶白圆面 + 白边 + 深墨细箭头 +
                // 暖影），这里不再画白底 / 白描边 / 落影，避免圆钮外面再套一圈方框。
                child: const SizedBox.square(
                  key: ValueKey('pet-breed-picker-back'),
                  dimension: PetSizes.touchTarget,
                  child: BackArrowIcon(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PickerEmpty extends StatelessWidget {
  const _PickerEmpty({
    required this.message,
    required this.suggestion,
    required this.suggestionPrefix,
    required this.language,
    required this.onSuggestion,
  });

  final String message;

  /// 近似品种（`null` = 连近似都没有，只留一句换词的提示）。
  final PetBreedOption? suggestion;

  final String suggestionPrefix;
  final AppLanguage language;
  final ValueChanged<PetBreedOption> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final option = suggestion;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 2026-11-23 用户口径（逐字）：「没有找到相关品种的提示也要是一个毛小球和提示
          // 文案呀，提示文案的颜色也不对现在」——空态改用全 App 同一份毛球空态
          // （毛小球 84 + 一句正文黑文案），不再是一句孤立灰绿小字；左右留白由外层
          // `_sideInset` 承担，这里传零内衬，底部间距单独给（下面可能挂近似品种胶囊）。
          MaoqiuOrbEmptyState(
            key: const ValueKey('pet-breed-picker-empty'),
            message: message,
            padding: EdgeInsets.zero,
            keyPrefix: 'pet-breed-picker',
          ),
          // 空态不留死路（用户口径 2026-11-01）：能猜出用户想找哪一支就给一枚可点的建议，
          // 点一下直接选中——省掉"换个关键词再试一次"的往返。
          if (option != null) ...[
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    MediaQuery.sizeOf(context).width -
                    (_sideInset * 2) -
                    (16 * 2) -
                    24,
              ),
              child: PetPressable(
                key: const ValueKey('pet-breed-picker-suggestion'),
                onTap: () => onSuggestion(option),
                borderRadius: PetRadius.round,
                feedback: PetPressFeedback.subtle,
                semanticLabel:
                    '$suggestionPrefix '
                    '${option.species.displayLabel(language)} '
                    '${option.displayName(language)}',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: PetColors.peach,
                    borderRadius: BorderRadius.circular(PetRadius.round),
                  ),
                  child: Text(
                    '$suggestionPrefix · '
                    '${option.species.displayLabel(language)} · '
                    '${option.displayName(language)}',
                    // 建议里带上了物种，最长的组合（`是不是要找 · 狗狗 · 边境牧羊犬-咖啡/红棕`）
                    // 在 320dp 窄屏上放不下：整页留白 20 ×2 + 胶囊内边距 16 ×2 之外，
                    // 再留 24dp 余量给胶囊外沿，超出就省略，绝不撑破版式。
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.coral,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 品种列表里的一行：品种头像 + 品种名 +（有色号时）行尾色号 + 选中对勾。
///
/// 为什么是单列行而不是三列格子（用户口径 2026-11-02）：品种名的长度差异很大
/// （`泰迪犬` ↔ `边境牧羊犬-咖啡/红棕`），一行一个品种既不截断名字、也不必把名字
/// 拆成"短名 + 色号"两行，顺着读下来就是一份品种名单；行槽位恒定 [_breedRowExtent]，
/// 开页定位仍是一次精确换算。
///
/// 行前用**该品种自己的头像**（2026-10-10 用户口径）：取用一律走
/// [PetBreedOption.avatarAsset]（专属图 → 犬种兜底「通用犬」→ 猫头）。这些图都是美术出的
/// 200×200 **透明底** PNG，**不衬任何底色**——蓝 / 粉胶囊会跟白底行、选中行的暖底互相
/// 打架，直接贴在行上最干净。无障碍不受影响：整行的 `Semantics.label` 里已经带了物种文字。
class _BreedRow extends StatelessWidget {
  const _BreedRow({
    required this.option,
    required this.displayName,
    required this.speciesLabel,
    required this.selected,
    required this.onTap,
  });

  final PetBreedOption option;

  /// 展示名（按语言取；`option.name` 仍是落库值，见 [PetBreedOption.displayName]）。
  final String displayName;

  /// 物种展示名（按语言取；`option.species.label` 仍是判定值）。
  final String speciesLabel;

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: _breedRowGap),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$speciesLabel $displayName',
        child: PetPressable(
          key: ValueKey(
            'pet-breed-option-${option.species.name}-${option.name}',
          ),
          onTap: onTap,
          borderRadius: PetRadius.card,
          feedback: PetPressFeedback.subtle,
          clip: false,
          child: Container(
            height: _breedRowHeight,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
              // 行尾勾号、字号和素材全部保留。
              color: selected ? PetListSelectStyle.face : PetColors.surface,
              border: selected
                  ? PetListSelectStyle.border
                  : Border.all(color: PetColors.surfaceBorder),
              borderRadius: BorderRadius.circular(PetRadius.card),
              boxShadow: PetShadows.xs,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Image.asset(
                    option.avatarAsset,
                    key: ValueKey(
                      'pet-breed-avatar-${option.species.name}-${option.name}',
                    ),
                    width: _breedAvatar,
                    height: _breedAvatar,
                    // 按展示盒给解码宽度：32dp × 3 倍屏 = 96，留一点余量给 120。
                    cacheWidth: 120,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.regular,
                    ),
                  ),
                ),
                // 2026-11-23 用户口径（逐字）：「去掉品种列表右边显示的颜色文案，
                // 例如陨石色」——行尾那枚色号（如「陨石色」）整块下线，只留品种名；
                // 读屏文案同步不再念色号。
                if (selected) ...[
                  const SizedBox(width: 10),
                  const ComicIcon(
                    LucideIcons.circleCheck,
                    size: 20,
                    color: PetColors.coral,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
