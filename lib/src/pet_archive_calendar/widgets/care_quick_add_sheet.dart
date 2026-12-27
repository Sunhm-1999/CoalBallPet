import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/infrastructure_providers.dart';
import '../../app/providers/navigation_providers.dart';
import '../../app/providers/pet_archive_calendar_providers.dart';
import '../../home/home_models.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/furball_toast.dart';
import '../../widgets/pet_bottom_sheet_surface.dart';
import '../../widgets/pet_flat_button.dart';
import '../../widgets/pet_pressable.dart';
import '../../widgets/pet_row_avatar.dart';
import '../care_archive_messages.dart';
import '../care_archive_models.dart';
import '../care_quick_types.dart';
import 'care_page_widgets.dart';
import 'care_quick_type_sheet.dart';

/// 点右下角加号后升起的快捷记录弹窗；保存成功时返回写入的日期（日历选中的日期）。
Future<DateTime?> showCareQuickAddSheet(
  BuildContext context, {
  required DateTime initialDate,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final viewInsets = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final screenSize = MediaQuery.sizeOf(sheetContext);
      final screenPadding = MediaQuery.paddingOf(sheetContext);
      final width = math.min(
        screenSize.width,
        PetArchiveCalendarStyle.quickSheetMaxWidth,
      );
      final availableHeight =
          screenSize.height -
          viewInsets -
          screenPadding.top -
          PetArchiveCalendarStyle.smallGap;
      // 键盘弹出时按键盘上方的剩余空间取 55%，避免弹窗继续向屏幕顶部铺开；
      // 键盘收起时仍按整屏高度的 55% 限制。
      final heightBase = viewInsets > 0 ? availableHeight : screenSize.height;
      final maxHeight =
          heightBase * PetArchiveCalendarStyle.quickSheetMaxHeightFactor;
      final height = math.max(0.0, math.min(maxHeight, availableHeight));
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: width,
            height: height,
            child: CareQuickAddSheet(initialDate: initialDate),
          ),
        ),
      );
    },
  );
}

class CareQuickAddSheet extends ConsumerStatefulWidget {
  const CareQuickAddSheet({required this.initialDate, super.key});

  final DateTime initialDate;

  @override
  ConsumerState<CareQuickAddSheet> createState() => _CareQuickAddSheetState();
}

class _CareQuickAddSheetState extends ConsumerState<CareQuickAddSheet> {
  final TextEditingController _contentController = TextEditingController();
  final FocusNode _contentFocusNode = FocusNode();
  final Set<String> _selectedPetIds = <String>{};
  String _typeId = careQuickTypeNoneId;
  bool _saving = false;
  Timer? _clockTimer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = ref.read(appClockProvider)().toLocal();
    _clockTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() => _now = ref.read(appClockProvider)().toLocal());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _contentController.dispose();
    _contentFocusNode.dispose();
    super.dispose();
  }

  String _effectiveTypeId(List<CareCustomType> customTypes) {
    if (careIsQuickBuiltinType(_typeId)) return _typeId;
    for (final type in customTypes) {
      if (type.id == _typeId) return _typeId;
    }
    return careQuickTypeNoneId;
  }

  CareCustomType? _customTypeById(List<CareCustomType> customTypes, String id) {
    for (final type in customTypes) {
      if (type.id == id) return type;
    }
    return null;
  }

  Future<void> _pickType() async {
    _contentFocusNode.unfocus();
    final customTypes = ref.read(careArchiveProvider).value.customTypes;
    await showCareQuickTypeSheet(
      context,
      selectedTypeId: _effectiveTypeId(customTypes),
      onSelected: (id) {
        if (!mounted) return;
        setState(() => _typeId = id);
      },
    );
    if (!mounted) return;
    _contentFocusNode.requestFocus();
  }

  Future<void> _pickPets(List<HomePet> pets, List<String> petIds) async {
    _contentFocusNode.unfocus();
    final result = await showCareQuickPetSheet(
      context,
      pets: pets,
      initialSelectedIds: _selectedPetIds.intersection(petIds.toSet()),
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _selectedPetIds
          ..clear()
          ..addAll(result);
      });
    }
    _contentFocusNode.requestFocus();
  }

  Future<void> _save(PetArchiveCalendarMessages messages) async {
    if (_saving) return;
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      showFurballToast(context, message: messages.quickAddContentRequired);
      _contentFocusNode.requestFocus();
      return;
    }
    final customTypes = ref.read(careArchiveProvider).value.customTypes;
    final typeId = _effectiveTypeId(customTypes);
    final customType = _customTypeById(customTypes, typeId);
    final selectedDate = dateOnly(widget.initialDate);
    final availablePetIds = <String>{
      for (final pet in ref.read(homePetsProvider)) pet.petId,
    };
    setState(() => _saving = true);
    final saved = await ref
        .read(careArchiveProvider.notifier)
        .createCalendarEntry(
          title: content,
          type: careQuickEntryType(typeId),
          date: selectedDate,
          petIds: _selectedPetIds
              .where(availablePetIds.contains)
              .toList(growable: false),
          quickTypeId: typeId,
          quickTypeLabel: customType?.name,
        );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(selectedDate);
      return;
    }
    setState(() => _saving = false);
    showFurballToast(context, message: messages.saveFailed);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final pets = ref.watch(homePetsProvider);
    final customTypes = ref.watch(
      careArchiveProvider.select((state) => state.value.customTypes),
    );
    final petIds = <String>{for (final pet in pets) pet.petId};
    final selectedPets = <HomePet>[
      for (final pet in pets)
        if (_selectedPetIds.contains(pet.petId)) pet,
    ];
    final typeId = _effectiveTypeId(customTypes);
    final typeLabel = messages.quickTypeOptionLabel(
      typeId,
      customTypes: customTypes,
    );
    final petSummary = selectedPets.isEmpty
        ? messages.unassignedPetLabel
        : messages.joinNames(selectedPets.map((pet) => pet.name));
    final selectedDate = dateOnly(widget.initialDate);
    final today = dateOnly(_now);
    final rangeStart = _quickRangeStart(_now);
    final rangeEnd = rangeStart.add(const Duration(hours: 1));
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        const tabHeight = PetArchiveCalendarStyle.quickSheetTabHeight;
        final tabWidth = math.min(
          PetArchiveCalendarStyle.quickSheetTabWidth,
          constraints.maxWidth * 0.4,
        );
        const leftInset = PetArchiveCalendarStyle.pageGutter;
        final pillMaxWidth = math.max(
          0.0,
          constraints.maxWidth -
              tabWidth -
              leftInset -
              PetArchiveCalendarStyle.smallGap,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: ClipPath(
                clipper: _CareQuickSheetClipper(
                  tabWidth: tabWidth,
                  tabHeight: tabHeight,
                  cornerRadius:
                      PetArchiveCalendarStyle.quickSheetTabCornerRadius,
                ),
                child: Material(
                  color: PetColors.surface,
                  child: Column(
                    children: [
                      const SizedBox(height: tabHeight),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            PetArchiveCalendarStyle.pageGutter,
                            PetArchiveCalendarStyle.quickSheetInputTopGap,
                            PetArchiveCalendarStyle.pageGutter,
                            0,
                          ),
                          child: Semantics(
                            textField: true,
                            label: messages.quickAddContentLabel,
                            child: TextField(
                              controller: _contentController,
                              focusNode: _contentFocusNode,
                              autofocus: true,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              maxLines: null,
                              minLines: null,
                              expands: true,
                              textAlignVertical: TextAlignVertical.top,
                              style: PetTypography.bodyLarge.copyWith(
                                color: PetColors.text,
                                fontWeight: PetTextWeight.medium,
                                height: PetTextHeight.body,
                              ),
                              decoration: InputDecoration(
                                hintText: messages.quickAddContentHint,
                                hintStyle: PetTypography.bodyLarge.copyWith(
                                  color: PetColors.textTertiary,
                                  fontWeight: PetTextWeight.regular,
                                ),
                                border: InputBorder.none,
                                isCollapsed: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          PetArchiveCalendarStyle.pageGutter,
                          PetArchiveCalendarStyle.quickSheetIconBarTopGap,
                          PetArchiveCalendarStyle.pageGutter,
                          math.max(
                            PetArchiveCalendarStyle.smallGap,
                            bottomInset,
                          ),
                        ),
                        child: Row(
                          children: [
                            _QuickIconButton(
                              visual: (
                                icon: LucideIcons.pawPrint,
                                soft: PetColors.peach,
                                ink: PetColors.coralDeep,
                              ),
                              semanticLabel:
                                  '${messages.quickAddPetsLabel}：$petSummary',
                              badgeCount: selectedPets.length,
                              onTap: _saving
                                  ? null
                                  : () => unawaited(
                                      _pickPets(pets, petIds.toList()),
                                    ),
                            ),
                            const SizedBox(
                              width: PetArchiveCalendarStyle.quickSheetIconGap,
                            ),
                            _QuickIconButton(
                              visual: careQuickTypeVisual(typeId),
                              semanticLabel:
                                  '${messages.quickAddTypeLabel}：$typeLabel',
                              onTap: _saving
                                  ? null
                                  : () => unawaited(_pickType()),
                            ),
                            const Spacer(),
                            _QuickIconButton(
                              visual: (
                                icon: LucideIcons.send,
                                soft: PetColors.coral,
                                ink: PetColors.onCoral,
                              ),
                              semanticLabel: messages.quickAddSaveAction,
                              loading: _saving,
                              onTap: _saving
                                  ? null
                                  : () => unawaited(_save(messages)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: leftInset,
              top: PetArchiveCalendarStyle.quickSheetPillTop,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: pillMaxWidth),
                child: IgnorePointer(
                  child: Container(
                    height: PetArchiveCalendarStyle.quickSheetPillHeight,
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetArchiveCalendarStyle
                          .quickSheetPillHorizontalPadding,
                    ),
                    decoration: BoxDecoration(
                      color: PetArchiveCalendarStyle.quickSheetPillSurface,
                      borderRadius: BorderRadius.circular(PetRadius.round),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          messages.quickAddDateRange(
                            selectedDate,
                            today: today,
                            start: rangeStart,
                            end: rangeEnd,
                          ),
                          maxLines: 1,
                          style:
                              PetArchiveCalendarStyle.quickSheetPillTextStyle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              width: tabWidth,
              height: tabHeight,
              child: IgnorePointer(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      messages.quickAddScheduleTab,
                      maxLines: 1,
                      style: PetArchiveCalendarStyle.quickSheetTabTextStyle,
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Container(
                      width:
                          PetArchiveCalendarStyle.quickSheetTabUnderlineWidth,
                      height:
                          PetArchiveCalendarStyle.quickSheetTabUnderlineHeight,
                      decoration: BoxDecoration(
                        color: PetArchiveCalendarStyle.quickSheetTabUnderline,
                        borderRadius: BorderRadius.circular(PetRadius.round),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 顶部浮着的「今天 11:25~12:25」胶囊起点：把当前时间向上取整到 5 分钟，
/// 让这一小时段落在当前时间之后。
DateTime _quickRangeStart(DateTime now) {
  final minute = ((now.minute + 4) ~/ 5) * 5;
  final totalMinutes = math.min(now.hour * 60 + minute, 24 * 60 - 5);
  return DateTime(
    now.year,
    now.month,
    now.day,
    totalMinutes ~/ 60,
    totalMinutes % 60,
  );
}

/// 顶边右侧抬起的「日程」标签形状：左边是较低的平顶，向右光滑抬起成标签。
class _CareQuickSheetClipper extends CustomClipper<Path> {
  const _CareQuickSheetClipper({
    required this.tabWidth,
    required this.tabHeight,
    required this.cornerRadius,
  });

  final double tabWidth;
  final double tabHeight;
  final double cornerRadius;

  @override
  Path getClip(Size size) {
    final width = size.width;
    final height = size.height;
    final tabLeft = math.max(0.0, width - tabWidth);
    final tabCorner = math.min(
      cornerRadius,
      math.min(tabWidth / 2, tabHeight / 2),
    );
    final flatCorner = math.min(
      cornerRadius,
      math.max(0.0, height - tabHeight),
    );
    final fillet = math.min(
      PetArchiveCalendarStyle.quickSheetTabFilletRadius,
      math.max(0.0, tabHeight - tabCorner),
    );
    final path = Path()
      ..moveTo(0, height)
      ..lineTo(0, tabHeight + flatCorner)
      ..quadraticBezierTo(0, tabHeight, flatCorner, tabHeight)
      ..lineTo(math.max(flatCorner, tabLeft - fillet), tabHeight)
      ..quadraticBezierTo(tabLeft, tabHeight, tabLeft, tabHeight - fillet)
      ..lineTo(tabLeft, tabCorner)
      ..quadraticBezierTo(tabLeft, 0, tabLeft + tabCorner, 0)
      ..lineTo(width - tabCorner, 0)
      ..quadraticBezierTo(width, 0, width, tabCorner)
      ..lineTo(width, height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant _CareQuickSheetClipper oldClipper) {
    return oldClipper.tabWidth != tabWidth ||
        oldClipper.tabHeight != tabHeight ||
        oldClipper.cornerRadius != cornerRadius;
  }
}

class _QuickIconButton extends StatelessWidget {
  const _QuickIconButton({
    required this.visual,
    required this.semanticLabel,
    required this.onTap,
    this.badgeCount = 0,
    this.loading = false,
  });

  final CareTypeVisual visual;
  final String semanticLabel;
  final VoidCallback? onTap;
  final int badgeCount;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.round,
        feedback: PetPressFeedback.subtle,
        child: SizedBox.square(
          dimension: PetArchiveCalendarStyle.quickSheetIconTouchSize,
          child: Center(
            child: Container(
              width: PetArchiveCalendarStyle.quickSheetIconBadgeSize,
              height: PetArchiveCalendarStyle.quickSheetIconBadgeSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: visual.soft,
                shape: BoxShape.circle,
              ),
              child: loading
                  ? SizedBox.square(
                      dimension:
                          PetArchiveCalendarStyle.quickSheetIconGlyphSize,
                      child: CircularProgressIndicator(
                        strokeWidth:
                            PetArchiveCalendarStyle.selectedCellBorderWidth,
                        color: visual.ink,
                      ),
                    )
                  : Icon(
                      visual.icon,
                      size: PetArchiveCalendarStyle.quickSheetIconGlyphSize,
                      color: visual.ink,
                    ),
            ),
          ),
        ),
      ),
    );
    if (badgeCount <= 0) return button;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          top: PetArchiveCalendarStyle.tinyGap,
          right: PetArchiveCalendarStyle.tinyGap,
          child: ExcludeSemantics(
            child: Container(
              width: PetArchiveCalendarStyle.quickSheetBadgeSize,
              height: PetArchiveCalendarStyle.quickSheetBadgeSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PetColors.coral,
                shape: BoxShape.circle,
                border: Border.all(
                  color: PetColors.surface,
                  width: PetArchiveCalendarStyle.borderWidth,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$badgeCount',
                  maxLines: 1,
                  style: PetArchiveCalendarStyle.quickSheetBadgeTextStyle,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 选择宠物：可 0 / 1 / 多只，不选即「家里的小事」。
Future<Set<String>?> showCareQuickPetSheet(
  BuildContext context, {
  required List<HomePet> pets,
  required Set<String> initialSelectedIds,
}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      final viewInsets = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: PetArchiveCalendarStyle.quickSheetMaxWidth,
              ),
              child: PetBottomSheetSurface(
                padding: EdgeInsets.fromLTRB(
                  PetArchiveCalendarStyle.pageGutter,
                  PetArchiveCalendarStyle.smallGap,
                  PetArchiveCalendarStyle.pageGutter,
                  PetArchiveCalendarStyle.blockGap + bottom,
                ),
                child: _CareQuickPetSheetBody(
                  pets: pets,
                  initialSelectedIds: initialSelectedIds,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _CareQuickPetSheetBody extends ConsumerStatefulWidget {
  const _CareQuickPetSheetBody({
    required this.pets,
    required this.initialSelectedIds,
  });

  final List<HomePet> pets;
  final Set<String> initialSelectedIds;

  @override
  ConsumerState<_CareQuickPetSheetBody> createState() =>
      _CareQuickPetSheetBodyState();
}

class _CareQuickPetSheetBodyState
    extends ConsumerState<_CareQuickPetSheetBody> {
  late final Set<String> _selected = Set<String>.of(widget.initialSelectedIds);

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petArchiveCalendarMessagesProvider);
    final pets = widget.pets;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                messages.quickAddPetsLabel,
                style: PetTypography.section,
              ),
            ),
            Semantics(
              button: true,
              label: messages.close,
              child: PetPressable(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: PetRadius.round,
                child: const SizedBox.square(
                  dimension: PetArchiveCalendarStyle.touchTarget,
                  child: Icon(
                    LucideIcons.x,
                    size: PetArchiveCalendarStyle.icon,
                    color: PetColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PetArchiveCalendarStyle.smallGap),
        Text(messages.quickAddPetsHint, style: PetTypography.caption),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        if (pets.isEmpty)
          Text(messages.quickAddNoPetsHint, style: PetTypography.caption)
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  MediaQuery.sizeOf(context).height *
                  PetArchiveCalendarStyle.quickPetListMaxHeightFactor,
            ),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: PetArchiveCalendarStyle.smallGap,
                runSpacing: PetArchiveCalendarStyle.smallGap,
                children: [
                  _PetNoneChoice(
                    label: messages.unassignedPetLabel,
                    selected: _selected.isEmpty,
                    onTap: () => setState(_selected.clear),
                  ),
                  for (final pet in pets)
                    _PetChoiceChip(
                      pet: pet,
                      selected: _selected.contains(pet.petId),
                      onTap: () => setState(() {
                        if (!_selected.remove(pet.petId)) {
                          _selected.add(pet.petId);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: PetArchiveCalendarStyle.blockGap),
        PetFlatButton(
          label: messages.quickAddPetsDone,
          onTap: () => Navigator.of(context).pop(Set<String>.of(_selected)),
          expand: true,
          height: PetArchiveCalendarStyle.touchTarget,
        ),
      ],
    );
  }
}

class _PetNoneChoice extends StatelessWidget {
  const _PetNoneChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: PetArchiveCalendarStyle.smallGap,
          ),
          decoration: PetArchiveCalendarStyle.fieldDecoration(
            color: selected ? PetColors.peach : PetColors.surface,
            border: selected ? PetColors.coral : PetColors.surfaceBorder,
            radius: PetRadius.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.house,
                size: PetArchiveCalendarStyle.iconSmall,
                color: selected ? PetColors.coralDeep : PetColors.textSecondary,
              ),
              const SizedBox(width: PetArchiveCalendarStyle.tightGap),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PetTypography.caption.copyWith(
                    color: selected
                        ? PetColors.coralDeep
                        : PetColors.textSecondary,
                    fontWeight: selected
                        ? PetTextWeight.bold
                        : PetTextWeight.medium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetChoiceChip extends StatelessWidget {
  const _PetChoiceChip({
    required this.pet,
    required this.selected,
    required this.onTap,
  });

  final HomePet pet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: pet.name,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.sm,
        feedback: PetPressFeedback.subtle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PetArchiveCalendarStyle.quickPetChipMinHeight,
            maxWidth: PetArchiveCalendarStyle.quickPetChipMaxWidth,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: PetArchiveCalendarStyle.smallGap,
            ),
            decoration: PetArchiveCalendarStyle.fieldDecoration(
              color: selected ? PetColors.peach : PetColors.surface,
              border: selected ? PetColors.coral : PetColors.surfaceBorder,
              radius: PetRadius.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PetRowAvatar(
                  size: PetArchiveCalendarStyle.quickPetAvatarSize,
                  asset: carePetAvatarAsset(pet),
                  networkUrl: pet.avatarUrl,
                  paw: pet.species == HomePetSpecies.unknown,
                ),
                const SizedBox(width: PetArchiveCalendarStyle.tightGap),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PetTypography.caption.copyWith(
                        color: selected
                            ? PetColors.coralDeep
                            : PetColors.textSecondary,
                        fontWeight: selected
                            ? PetTextWeight.bold
                            : PetTextWeight.medium,
                      ),
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: PetArchiveCalendarStyle.tinyGap),
                  const Icon(
                    LucideIcons.circleCheck,
                    size: PetArchiveCalendarStyle.iconSmall,
                    color: PetColors.coralDeep,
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
