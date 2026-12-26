// 项圈设置页「绑定宠物」弹层：从自己管理的宠物里选一只，绑定 / 换绑到这台项圈。
//
// 数据来自共享的 `homePetsProvider`（服务端 `GET /furball_home/users/home/pets`），
// 不额外请求；提交走 `POST /furball_home/devices/items/{deviceId}/pet_rebind`。
//
// 2026-12-02 用户口径（逐字）：「项圈设备，在没有绑定宠物情况下，点击去绑定，然后弹出
// 如图的选择宠物的一个弹窗，这个弹窗实在是太丑，太简陋了，没有任何 UI 设计和美工在这，
// 然后列表条目给的特别小，也没有标题，头像也特别小。总之这个去绑定有宠物的弹窗要好好
// 优化一下。」——本文件按下面五条重做观感；绑定 / 换绑的业务行为（选中、换绑二次确认、
// 在途时不可关闭）一行没改：
//   1. 顶部补上标题「选择宠物」，左侧一枚项圈 3D 贴纸、右侧仍是全 App 统一关闭键；
//   2. 绑定在途时标题下给一句「正在绑定…」；其余时刻不摆引导句（未绑定的
//      「为这台项圈选择一只宠物」2026-12-03 去掉，已绑定换绑的「当前已绑定…」同日去掉）；
//   3. 列表行从命名页那种 42dp 紧凑行换成 76dp 卡片行：54dp 头像（带性别徽标）、
//      宠物名 + 品种/年龄副标题、行尾「绑定 / 换绑」胶囊或当前绑定的珊瑚对勾；
//   4. 列表最高一屏四行、再高在弹层内滚动，矮屏按可用高度收窄，不把弹层撑出屏幕；
//   5. 空态给成品贴纸 + 说明 + 主按钮；有宠物时底部常驻「去添加宠物」入口
//      （此前只有空态才能新增宠物）。
//
// 2026-12-03 用户口径（逐字）：「项圈设备设置界面-点击去绑定，弹出的底部弹窗，把
// 宠物右边的绑定胶囊文案样式去掉。把选择宠物左边的图标去掉。然后选择宠物靠左侧
// 显示。」——顶栏不再摆项圈贴纸、标题贴左；列表行只留头像 + 名字 / 副标题，
// 行尾不再挂「绑定 / 换绑」胶囊（当前绑定的珊瑚对勾保留，绑定在途仍有小转圈）。
// 选宠后的二次确认不在这张弹层里，见 `devices_collar_pet_binding_flow.dart`。
//
// 行视觉直接复用共享的 `PetRowAvatar`（与毛球小屋「切换宠物」弹层同一枚头像口径）
// 与 `PetSexBadge`；命名页的 `DeviceAddPetChoiceRow`（42dp、无副标题、无动作区）
// 差异大于共性，按 §59 保留各自实现，本弹层不再复用它。
//
// 弹层拆成「遮罩壳 + 本体」两层：设置页用 [CollarPetBindingSheet]（页内遮罩层），
// 地图空态「去绑定宠物」用 `showModalBottomSheet` 里的 [CollarPetBindingSheetCard]
// （遮罩与入场动画由 ModalBottomSheet 提供），两边是同一份本体实现（§56）。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';
import '../device/device_messages.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/comic_icon.dart';
import '../widgets/common_messages.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_row_avatar.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common_constants.dart';

/// 页内遮罩壳：设置页的「选择宠物」浮层（遮罩 + 底部弹层本体）。
///
/// 地图入口不用这层壳——它把 [CollarPetBindingSheetCard] 直接放进
/// `showModalBottomSheet`，遮罩与滑入动画交给 ModalBottomSheet。
class CollarPetBindingSheet extends StatelessWidget {
  const CollarPetBindingSheet({
    super.key,
    required this.pets,
    required this.boundPetId,
    required this.bindingPetId,
    required this.messages,
    required this.safeBottom,
    required this.onClose,
    required this.onSelectPet,
    required this.onAddPet,
    this.canAddPet = true,
  });

  final List<HomePet> pets;
  final String boundPetId;
  final String? bindingPetId;
  final DeviceMessageCatalog messages;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onSelectPet;
  final VoidCallback onAddPet;
  final bool canAddPet;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('collar-pet-binding-sheet'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 绑定在途时点遮罩不关闭，避免用户以为没生效。
            onTap: bindingPetId != null ? null : onClose,
            child: const ColoredBox(color: PetColors.modalScrim),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: CollarPetBindingSheetCard(
            pets: pets,
            boundPetId: boundPetId,
            bindingPetId: bindingPetId,
            messages: messages,
            safeBottom: safeBottom,
            onClose: onClose,
            onSelectPet: onSelectPet,
            onAddPet: onAddPet,
            canAddPet: canAddPet,
          ),
        ),
      ],
    );
  }
}

/// 弹层本体（无遮罩、无入场动画）：设置页浮层与地图 `showModalBottomSheet`
/// 共用这一份，两张入口不会各自漂移。
class CollarPetBindingSheetCard extends StatelessWidget {
  const CollarPetBindingSheetCard({
    super.key,
    required this.pets,
    required this.boundPetId,
    required this.bindingPetId,
    required this.messages,
    required this.safeBottom,
    required this.onClose,
    required this.onSelectPet,
    required this.onAddPet,
    this.canAddPet = true,
  });

  /// 只包含**自己管理**的宠物（调用方已按 `HomePetRelationship.owner` 过滤）。
  final List<HomePet> pets;

  /// 当前已绑定的宠物 ID；空串表示还没绑定。
  final String boundPetId;

  /// 正在绑定（换绑）的宠物 ID；null 表示空闲。
  final String? bindingPetId;

  final DeviceMessageCatalog messages;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onSelectPet;
  final VoidCallback onAddPet;

  /// 建档能力不可用（预览 / 平台不支持）时不渲染「去添加宠物」，避免点了没反应。
  final bool canAddPet;

  bool get _busy => bindingPetId != null;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(
        PetSizes.pageGutter,
        PetSpacing.s4,
        PetSizes.pageGutter,
        PetSpacing.s5 + safeBottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          if (pets.isEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: _emptyStateMaxHeight(context),
              ),
              child: SingleChildScrollView(child: _buildEmptyState()),
            )
          else ...[
            ..._buildLeadSection(),
            _buildList(context),
            if (canAddPet) ...[
              const SizedBox(height: PetSpacing.s3),
              _buildAddPetEntry(),
            ],
          ],
        ],
      ),
    );
  }

  /// 弹层顶栏：标题左对齐、右侧统一关闭键。
  ///
  /// 用户口径 2026-12-03（逐字）：「把选择宠物左边的图标去掉。然后选择宠物靠左侧
  /// 显示。」——此前标题左侧有一枚项圈 3D 贴纸、标题整行居中；现在不摆贴纸，
  /// 标题贴着弹层左内距（与「添加宠物」等清单弹层同一口径）。
  ///
  /// 绑定在途时关闭键换成一颗小转圈（此时控制器也不允许关闭，见
  /// `CollarSettingsControllerNotifier.closePetBinding`），标题仍左对齐。
  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Text(
            messages.linkedPetSheetTitle,
            key: const ValueKey('collar-pet-binding-title'),
            textAlign: TextAlign.left,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: deviceTextScaler,
            style: PetTypography.pageTitle,
          ),
        ),
        const SizedBox(width: PetSpacing.s2),
        if (_busy)
          const SizedBox(
            width: PetSizes.controlSmall,
            height: PetSizes.controlSmall,
            child: Center(
              child: SizedBox.square(
                dimension: _CollarPetBindingSheetStyle.busyGlyph,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: PetColors.coralDeep,
                ),
              ),
            ),
          )
        else
          PrototypeDialogCloseButton(
            key: const ValueKey('collar-pet-binding-close'),
            // 关闭键的读屏文案跟随当前语言（共享关闭钮默认中文；其余设备弹层同口径）。
            messages: CommonMessageCatalog(messages.language),
            onPressed: onClose,
          ),
      ],
    );
  }

  /// 标题下的引导句：只在绑定在途时讲「正在绑定…」；其余时刻整段不渲染，
  /// 只留标题与列表之间的一根间距。
  ///
  /// 已绑定换绑那一档不再摆说明——用户口径 2026-12-03（逐字）：「把这个当前已绑定xx，
  /// 点击其他宠物即可换绑的文案去掉。」；未绑定档的「为这台项圈选择一只宠物」更早已去掉。
  List<Widget> _buildLeadSection() {
    if (!_busy) return const [SizedBox(height: PetSpacing.s4)];
    return [
      const SizedBox(height: PetSpacing.s1),
      _buildLead(messages.linkedPetBinding),
      const SizedBox(height: PetSpacing.s4),
    ];
  }

  /// 绑定在途的引导句。
  Widget _buildLead(String text) {
    return Text(
      text,
      key: const ValueKey('collar-pet-binding-lead'),
      textAlign: TextAlign.center,
      textScaler: deviceTextScaler,
      style: PetTypography.caption.copyWith(
        color: PetColors.coralDeep,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }

  /// 宠物列表：每行一张 76dp 卡片，行间 8dp；最高一屏四行，超出后在弹层内滚动。
  Widget _buildList(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: _listMaxHeight(context)),
      child: ListView.separated(
        key: const ValueKey('collar-pet-binding-list'),
        shrinkWrap: true,
        primary: false,
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        itemCount: pets.length,
        separatorBuilder: (_, _) => const SizedBox(height: PetSpacing.s2),
        itemBuilder: (context, index) {
          final pet = pets[index];
          return _CollarPetBindingRow(
            pet: pet,
            messages: messages,
            selected: pet.petId == boundPetId,
            binding: pet.petId == bindingPetId,
            onTap: _busy ? null : () => onSelectPet(pet.petId),
          );
        },
      ),
    );
  }

  /// 列表可用高度：弹层里除列表以外的固定内容（标题行 / 引导句 / 底部入口 / 内距）
  /// 先扣掉，再按屏高收窄——矮屏 / 横屏下弹层不会被撑出屏幕。
  double _listMaxHeight(BuildContext context) {
    final available =
        MediaQuery.sizeOf(context).height -
        safeBottom -
        _CollarPetBindingSheetStyle.listChromeReserve;
    return available.clamp(
      _CollarPetBindingSheetStyle.listMinHeight,
      _CollarPetBindingSheetStyle.listMaxHeight,
    );
  }

  /// 空态可用高度：扣掉顶栏与弹层内距后剩下的高度；矮屏（横屏）里空态在这段
  /// 高度内滚动，不会把弹层撑出屏幕（正常竖屏下内容不足此高，直接按内容收缩）。
  double _emptyStateMaxHeight(BuildContext context) {
    final available =
        MediaQuery.sizeOf(context).height -
        safeBottom -
        _CollarPetBindingSheetStyle.emptyChromeReserve;
    return available < _CollarPetBindingSheetStyle.emptyMinHeight
        ? _CollarPetBindingSheetStyle.emptyMinHeight
        : available;
  }

  /// 空态：成品贴纸 + 标题 + 说明 + 主按钮（无建档能力时只留说明，不摆死按钮）。
  Widget _buildEmptyState() {
    return Column(
      children: [
        const SizedBox(height: PetSpacing.s5),
        Image.asset(
          PetAssets.newUserCreatePetIcon,
          width: _CollarPetBindingSheetStyle.emptySticker,
          height: _CollarPetBindingSheetStyle.emptySticker,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: PetSpacing.s3),
        Text(
          messages.linkedPetEmptyTitle,
          key: const ValueKey('collar-pet-binding-empty-title'),
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: PetTypography.section.copyWith(
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: PetSpacing.s2),
        Text(
          messages.linkedPetEmptyHint,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: PetTypography.caption.copyWith(color: PetColors.textWarmMuted),
        ),
        if (canAddPet) ...[
          const SizedBox(height: PetSpacing.s5),
          SizedBox(
            width: double.infinity,
            height: _CollarPetBindingSheetStyle.emptyActionHeight,
            child: PetPrimaryActionButton(
              key: const ValueKey('collar-pet-binding-add'),
              label: messages.linkedPetAddPetAction,
              onTap: _busy ? null : onAddPet,
              height: _CollarPetBindingSheetStyle.emptyActionHeight,
              radius: PetRadius.glassControl,
              fontSize: PetTextSize.button,
              semanticLabel: messages.linkedPetAddPetAction,
            ),
          ),
        ],
        const SizedBox(height: PetSpacing.s1),
      ],
    );
  }

  /// 有宠物时底部的「去添加宠物」入口：建完档直接绑到这台项圈。
  Widget _buildAddPetEntry() {
    return PetPressable(
      key: const ValueKey('collar-pet-binding-add-row'),
      onTap: _busy ? null : onAddPet,
      enabled: !_busy,
      borderRadius: PetRadius.control,
      child: Container(
        height: _CollarPetBindingSheetStyle.addEntryHeight,
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: Border.all(color: PetColors.hairlineWarm),
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: _CollarPetBindingSheetStyle.addEntryIconSlot,
              child: Center(
                child: Image.asset(
                  PetAssets.newUserCreatePetIcon,
                  width: _CollarPetBindingSheetStyle.addEntryIcon,
                  height: _CollarPetBindingSheetStyle.addEntryIcon,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                messages.linkedPetAddPetAction,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: PetTypography.cardTitle.copyWith(
                  color: PetColors.coralDeep,
                ),
              ),
            ),
            const SizedBox(width: PetSpacing.s2),
            const PetChevron(),
          ],
        ),
      ),
    );
  }
}

/// 弹层列表里的一行：54dp 头像 + 名字 / 品种·年龄。
///
/// 用户口径 2026-12-03（逐字）：「把宠物右边的绑定胶囊文案样式去掉」——行尾
/// 不再挂「绑定 / 换绑」胶囊。选中 = 这台项圈当前绑定的宠物（白卡面 + 1.5dp
/// 珊瑚框 + 珊瑚对勾，与全 App「列表选中」口径 `PetListSelectStyle` 一致）；
/// 绑定在途时该行行尾仍是小转圈。
class _CollarPetBindingRow extends StatelessWidget {
  const _CollarPetBindingRow({
    required this.pet,
    required this.messages,
    required this.selected,
    required this.binding,
    required this.onTap,
  });

  final HomePet pet;
  final DeviceMessageCatalog messages;
  final bool selected;

  /// 这一行就是正在提交的宠物：行尾换成小转圈。
  final bool binding;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final meta = messages.linkedPetMeta(_kindLabel(), ageYears: pet.ageYears);
    return Semantics(
      button: true,
      selected: selected,
      child: PetPressable(
        key: ValueKey('device-add-collar-pet-${pet.petId}'),
        onTap: onTap,
        enabled: onTap != null,
        borderRadius: PetRadius.toast,
        child: Container(
          height: _CollarPetBindingSheetStyle.rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
          decoration: BoxDecoration(
            color: selected ? PetListSelectStyle.face : PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.toast),
            border: selected
                ? PetListSelectStyle.border
                : Border.all(color: PetColors.hairlineWarm),
          ),
          child: Row(
            children: [
              _CollarPetBindingAvatar(pet: pet, language: messages.language),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: PetTypography.bodyLarge.copyWith(
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: PetTypography.caption.copyWith(
                        color: PetColors.textWarmMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (_buildTrailing() case final trailing?) ...[
                const SizedBox(width: PetSpacing.s2),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 行尾：正在绑定 → 小转圈；当前绑定 → 珊瑚对勾；其它 → 不占位。
  Widget? _buildTrailing() {
    if (binding) {
      return const SizedBox(
        width: _CollarPetBindingSheetStyle.rowActionSlot,
        child: Center(
          child: SizedBox.square(
            dimension: _CollarPetBindingSheetStyle.busyGlyph,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: PetColors.coralDeep,
            ),
          ),
        ),
      );
    }
    if (selected) {
      return Container(
        width: _CollarPetBindingSheetStyle.checkBadge,
        height: _CollarPetBindingSheetStyle.checkBadge,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: PetColors.coral,
          shape: BoxShape.circle,
        ),
        child: const ComicIcon(
          LucideIcons.check,
          size: _CollarPetBindingSheetStyle.checkGlyph,
          color: PetColors.onCoral,
        ),
      );
    }
    return null;
  }

  /// 副标题前半段：有品种用品种展示名，没有品种用物种名（宠物没填档案时兜底）。
  String _kindLabel() {
    final breed = pet.breed?.trim() ?? '';
    if (breed.isNotEmpty) {
      return petBreedDisplayName(breed, messages.language);
    }
    return switch (pet.species) {
      HomePetSpecies.dog => messages.linkedPetKindDog,
      HomePetSpecies.cat => messages.linkedPetKindCat,
      HomePetSpecies.unknown => messages.linkedPetKindPet,
    };
  }
}

/// 列表行头像：共享的 `PetRowAvatar`（与切换宠物弹层同一枚）+ 性别徽标。
class _CollarPetBindingAvatar extends StatelessWidget {
  const _CollarPetBindingAvatar({required this.pet, required this.language});

  final HomePet pet;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = pet.avatarUrl?.trim() ?? '';
    return SizedBox.square(
      dimension: _CollarPetBindingSheetStyle.avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: PetRowAvatar(
              size: _CollarPetBindingSheetStyle.avatarSize,
              asset: pet.species == HomePetSpecies.cat
                  ? PetAssets.petCat
                  : PetAssets.petSamoyed,
              networkUrl: avatarUrl,
              // 没头像且物种未知：不摆一张「别人的照片」，退回爪印底。
              paw: avatarUrl.isEmpty && pet.species == HomePetSpecies.unknown,
            ),
          ),
          if (pet.sex.isKnown)
            Positioned(
              left: _CollarPetBindingSheetStyle.sexBadgeOffset,
              bottom: _CollarPetBindingSheetStyle.sexBadgeOffset,
              child: PetSexBadge(
                sex: pet.sex,
                size: _CollarPetBindingSheetStyle.sexBadgeSize,
                language: language,
              ),
            ),
        ],
      ),
    );
  }
}

/// 「绑定宠物」弹层的几何常量（§51：不在 build 里散写字面量）。
abstract final class _CollarPetBindingSheetStyle {
  /// 顶栏 / 行尾的转圈直径。
  static const double busyGlyph = 18;

  static const double rowHeight = 76;
  static const double avatarSize = 54;

  /// 性别徽标：20dp，压在头像左下角外侧 3dp（与切换宠物弹层同一口径）。
  static const double sexBadgeSize = 20;
  static const double sexBadgeOffset = -3;

  /// 选中态的珊瑚对勾圆牌与勾号笔形。
  static const double checkBadge = 24;
  static const double checkGlyph = 15;

  /// 行尾转圈槽位：与选中态的对勾圆牌同宽，切换状态时行内不跳。
  static const double rowActionSlot = 24;

  /// 列表高度：一屏四行（4 × 76 + 3 × 8 = 328），再高就在弹层内滚动；
  /// 矮屏 / 横屏按屏高收窄到 [listMinHeight]（约一行 + 一点下一行，可继续滚）。
  static const double listMaxHeight = 340;
  static const double listMinHeight = 96;

  /// 弹层里列表以外的固定内容预留（标题行 40 + 引导句与间距 + 底部入口 52 + 内距）。
  static const double listChromeReserve = 200;

  /// 空态可用高度：弹层顶栏 + 上下内距之外都留给空态，矮屏里在 [emptyMinHeight]
  /// 以下的屏幕上空态自己滚动。
  static const double emptyChromeReserve = 76;
  static const double emptyMinHeight = 180;

  /// 空态贴纸与主按钮高度。
  static const double emptySticker = 84;
  static const double emptyActionHeight = 48;

  /// 底部「去添加宠物」入口：52dp 行里一枚 30dp 贴纸。
  static const double addEntryHeight = 52;
  static const double addEntryIconSlot = 36;
  static const double addEntryIcon = 30;
}
