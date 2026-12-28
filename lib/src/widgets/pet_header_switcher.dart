import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/profile_providers.dart';
import '../data/pet_demo_data.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/home_pet_display.dart';
import '../theme/pet_header_identity_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'pet_avatar_frame.dart';
import 'pet_avatar_image.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_gender.dart';
import 'pet_header_press_feedback.dart';
import 'pet_pressable.dart';
import 'pet_row_avatar.dart';
import 'prototype_dialog_close_button.dart';
import 'shared_pet_owner_tag.dart';

/// 主页与健康页顶部 Action Bar 的宠物身份入口。
///
/// 头像右侧展示名字、性别与下拉箭头，下一行展示年龄；整块可点，点击后打开共享的
/// 「切换宠物」底部弹层。弹层内选择宠物后关闭，沿用既有切换流程：写入交接态 →
/// 刷新首页快照 → 失败回滚。
class PetHeaderSwitcher extends ConsumerStatefulWidget {
  const PetHeaderSwitcher({required this.keyPrefix, super.key});

  /// 测试 / 语义键前缀，区分主页与健康页上的两份实例。
  final String keyPrefix;

  /// 顶栏内容行高（不含状态栏）。
  static const double height = PetHeaderIdentityStyle.height;

  /// 实际行高：默认 [height]，系统字号放大到文案装不下时随文案撑高。
  static double heightFor(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double textExtent =
        scaler.scale(PetTextSize.section) * PetTextHeight.title +
        PetHeaderIdentityStyle.nameAgeGap +
        scaler.scale(PetTextSize.label) * PetTextHeight.single;
    return math
        .max(height, textExtent + PetHeaderIdentityStyle.verticalPadding * 2)
        .toDouble();
  }

  @override
  ConsumerState<PetHeaderSwitcher> createState() => _PetHeaderSwitcherState();
}

class _PetHeaderSwitcherState extends ConsumerState<PetHeaderSwitcher> {
  /// 连续点击时只允许最后一次切换写回失败回滚。
  int _switchAttempt = 0;

  String? _resolveSelectedId() {
    final HomePet? handoff = ref.read(petHandoffProvider);
    if (handoff != null) return handoff.petId;
    final String? profileId = ref.read(profileSelectedPetProvider)?.petId;
    if (profileId != null && profileId.isNotEmpty) return profileId;
    final HomePageState state = ref.read(homePageStateProvider);
    return state.snapshot?.pet.petId ??
        (state.pets.isNotEmpty ? state.pets.first.petId : null);
  }

  Future<void> _selectPet(HomePet pet) async {
    final String petId = pet.petId;
    if (_resolveSelectedId() == petId) return;

    final int attempt = ++_switchAttempt;
    final previousProfile = ref.read(profileSelectedPetProvider);
    final HomePet? previousHandoff = ref.read(petHandoffProvider);

    // 立即让顶部入口、宠物卡、健康页和底部导航切到目标宠物；dashboard
    // 到达后由首页快照接管。
    ref.read(petHandoffProvider.notifier).set(pet);
    ref
        .read(profileSelectedPetProvider.notifier)
        .set(petDemoProfileFromHomePet(pet));

    await ref
        .read(homePageStateProvider.notifier)
        .refresh(preferredPetId: petId);
    if (!mounted || attempt != _switchAttempt) return;

    final HomePet? snapshotPet = ref.read(homePageStateProvider).snapshot?.pet;
    if (snapshotPet?.petId == petId) {
      if (ref.read(petHandoffProvider)?.petId == petId) {
        ref.read(petHandoffProvider.notifier).set(null);
      }
      return;
    }

    // 刷新失败、被取消或被服务端回落到另一只：把交接态与当前选中恢复原样。
    if (ref.read(petHandoffProvider)?.petId == petId) {
      ref.read(petHandoffProvider.notifier).set(previousHandoff);
    }
    if (snapshotPet != null) {
      ref
          .read(profileSelectedPetProvider.notifier)
          .set(petDemoProfileFromHomePet(snapshotPet));
    } else {
      ref.read(profileSelectedPetProvider.notifier).set(previousProfile);
    }
  }

  Future<void> _openSwitcher(List<HomePet> pets, HomePet selected) async {
    final CommonMessageCatalog commonMessages = ref.read(
      commonMessagesProvider,
    );
    final HomeMessageCatalog homeMessages = ref.read(homeMessagesProvider);

    final HomePet? picked = await showModalBottomSheet<HomePet>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      constraints: const BoxConstraints(maxWidth: 600),
      sheetAnimationStyle: const AnimationStyle(
        duration: PetMotion.slow,
        reverseDuration: PetMotion.normal,
      ),
      builder: (BuildContext sheetContext) => _PetSwitchSheet(
        pets: pets,
        selectedId: selected.petId,
        messages: commonMessages,
        homeMessages: homeMessages,
      ),
    );
    if (!mounted || picked == null) return;
    if (_resolveSelectedId() == picked.petId) return;
    await _selectPet(picked);
  }

  @override
  Widget build(BuildContext context) {
    final List<HomePet> statePets = ref.watch(
      homePageStateProvider.select((HomePageState s) => s.pets),
    );
    final HomePet? handoff = ref.watch(petHandoffProvider);
    final String? profileSelectedId = ref.watch(
      profileSelectedPetProvider.select((PetDemoProfile? pet) => pet?.petId),
    );
    final String? snapshotPetId = ref.watch(
      homePageStateProvider.select((HomePageState s) => s.snapshot?.pet.petId),
    );
    final CommonMessageCatalog commonMessages = ref.watch(
      commonMessagesProvider,
    );
    final HomeMessageCatalog homeMessages = ref.watch(homeMessagesProvider);

    // 刚创建 / 刚加入的宠物可能还没进列表，先补到最前。
    final List<HomePet> pets = <HomePet>[
      if (handoff != null &&
          statePets.every((HomePet pet) => pet.petId != handoff.petId))
        handoff,
      ...statePets,
    ];

    String? selectedId = handoff?.petId ?? profileSelectedId ?? snapshotPetId;
    if (selectedId == null ||
        !pets.any((HomePet pet) => pet.petId == selectedId)) {
      if (snapshotPetId != null &&
          pets.any((HomePet pet) => pet.petId == snapshotPetId)) {
        selectedId = snapshotPetId;
      } else if (pets.isNotEmpty) {
        selectedId = pets.first.petId;
      } else {
        selectedId = null;
      }
    }

    HomePet? selectedPet;
    for (final HomePet pet in pets) {
      if (pet.petId == selectedId) {
        selectedPet = pet;
        break;
      }
    }
    if (selectedPet == null) {
      return SizedBox(height: PetHeaderSwitcher.heightFor(context));
    }

    final HomePet currentPet = selectedPet;
    final String ageLabel = homePetAgeLabel(currentPet, homeMessages);
    return SizedBox(
      height: PetHeaderSwitcher.heightFor(context),
      child: Align(
        alignment: Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool compact =
                constraints.maxWidth <
                PetHeaderIdentityStyle.compactWidthThreshold;
            final double avatarSize = compact
                ? PetHeaderIdentityStyle.compactAvatarSize
                : PetHeaderIdentityStyle.avatarSize;
            final double avatarRadius = compact
                ? PetHeaderIdentityStyle.compactAvatarRadius
                : PetHeaderIdentityStyle.avatarRadius;
            final double avatarInset = compact
                ? PetHeaderIdentityStyle.compactAvatarInset
                : PetHeaderIdentityStyle.avatarInset;
            final double imageRadius = compact
                ? PetHeaderIdentityStyle.compactAvatarImageRadius
                : PetHeaderIdentityStyle.avatarImageRadius;
            final double avatarGap = compact
                ? PetHeaderIdentityStyle.compactAvatarGap
                : PetHeaderIdentityStyle.avatarGap;
            return PetHeaderPressFeedback(
              key: ValueKey<String>('${widget.keyPrefix}-trigger'),
              semanticLabel: commonMessages.switchPetSemantic,
              onTap: () => _openSwitcher(pets, currentPet),
              child: Row(
                children: <Widget>[
                  _PetHeaderAvatar(
                    pet: currentPet,
                    keyPrefix: widget.keyPrefix,
                    size: avatarSize,
                    radius: avatarRadius,
                    inset: avatarInset,
                    imageRadius: imageRadius,
                  ),
                  SizedBox(width: avatarGap),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                currentPet.name,
                                key: ValueKey<String>(
                                  '${widget.keyPrefix}-name-${currentPet.petId}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PetTypography.section,
                              ),
                            ),
                            if (currentPet.sex.isKnown) ...<Widget>[
                              const SizedBox(
                                width: PetHeaderIdentityStyle.nameSexGap,
                              ),
                              PetSexBadge(
                                key: ValueKey<String>(
                                  '${widget.keyPrefix}-sex-${currentPet.petId}',
                                ),
                                sex: currentPet.sex,
                                size: PetHeaderIdentityStyle.sexIconSize,
                                language: homeMessages.language,
                              ),
                            ],
                            const SizedBox(
                              width: PetHeaderIdentityStyle.sexChevronGap,
                            ),
                            const ComicIcon(
                              LucideIcons.chevronDown,
                              size: PetHeaderIdentityStyle.chevronSize,
                              color: PetColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: PetHeaderIdentityStyle.nameAgeGap,
                        ),
                        Text(
                          ageLabel,
                          key: ValueKey<String>(
                            '${widget.keyPrefix}-age-${currentPet.petId}',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PetTypography.label.copyWith(
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PetHeaderAvatar extends StatelessWidget {
  const _PetHeaderAvatar({
    required this.pet,
    required this.keyPrefix,
    required this.size,
    required this.radius,
    required this.inset,
    required this.imageRadius,
  });

  final HomePet pet;
  final String keyPrefix;
  final double size;
  final double radius;
  final double inset;
  final double imageRadius;

  @override
  Widget build(BuildContext context) {
    final bool cat = pet.species == HomePetSpecies.cat;
    return SizedBox.square(
      dimension: size,
      child: PetAvatarFrame(
        style: PetAvatarFrameStyle.whiteRim,
        size: size,
        radius: radius,
        inset: inset,
        imageRadius: imageRadius,
        child: PetAvatarImage(
          asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
          networkUrl: pet.avatarUrl,
          imageKey: ValueKey<String>('$keyPrefix-avatar-${pet.petId}'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          decodeWidth: PetHeaderIdentityStyle.avatarDecodeWidth,
        ),
      ),
    );
  }
}

class _PetSwitchSheet extends StatelessWidget {
  const _PetSwitchSheet({
    required this.pets,
    required this.selectedId,
    required this.messages,
    required this.homeMessages,
  });

  final List<HomePet> pets;
  final String selectedId;
  final CommonMessageCatalog messages;
  final HomeMessageCatalog homeMessages;

  /// 固定高度按 4 条宠物行 + 行间隔 + 底部呼吸位对齐。
  static const double _height = 376;
  static const double _headerHeight = 44;
  static const double _rowHeight = 70;
  static const double _rowAvatarSize = 48;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: const ValueKey<String>('pet-switch'),
      padding: const EdgeInsets.fromLTRB(19, 12, 19, 0),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _height,
          child: Column(
            children: <Widget>[
              SizedBox(
                key: const ValueKey<String>('pet-switch-header'),
                height: _headerHeight,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 44),
                      child: Text(
                        messages.switchPetTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: PrototypeDialogCloseButton(
                        key: const ValueKey<String>('pet-switch-close'),
                        semanticLabel: messages.closeSemantic,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  key: const ValueKey<String>('pet-switch-list'),
                  padding: const EdgeInsets.only(bottom: 18),
                  itemCount: pets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final HomePet pet = pets[index];
                    return _PetSwitchRow(
                      key: ValueKey<String>('pet-switch-option-${pet.petId}'),
                      pet: pet,
                      selected: pet.petId == selectedId,
                      messages: homeMessages,
                      avatarSize: _rowAvatarSize,
                      rowHeight: _rowHeight,
                      onTap: () => Navigator.of(context).pop(pet),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetSwitchRow extends StatelessWidget {
  const _PetSwitchRow({
    required this.pet,
    required this.selected,
    required this.messages,
    required this.avatarSize,
    required this.rowHeight,
    required this.onTap,
    super.key,
  });

  final HomePet pet;
  final bool selected;
  final HomeMessageCatalog messages;
  final double avatarSize;
  final double rowHeight;
  final VoidCallback onTap;

  static const double _checkSize = 22;

  @override
  Widget build(BuildContext context) {
    final bool cat = pet.species == HomePetSpecies.cat;
    return Semantics(
      selected: selected,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.control,
        semanticLabel: pet.name,
        clip: false,
        child: Container(
          height: rowHeight,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected ? PetColors.coralSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
          child: Row(
            children: <Widget>[
              PetRowAvatar(
                size: avatarSize,
                asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
                networkUrl: pet.avatarUrl,
                imageKey: ValueKey<String>('pet-switch-avatar-${pet.petId}'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            pet.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.body,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                        if (pet.sex.isKnown) ...<Widget>[
                          const SizedBox(width: PetSpacing.s1),
                          PetSexBadge(
                            sex: pet.sex,
                            size: 16,
                            language: messages.language,
                          ),
                        ],
                        if (pet.sharedByDisplayName
                            case final owner?) ...<Widget>[
                          const SizedBox(width: PetSpacing.s2),
                          Flexible(
                            child: SharedPetOwnerTag(
                              text: messages.sharedPetTitle(owner),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      homePetMetaLabel(pet, messages),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.regular,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) ...<Widget>[
                const SizedBox(width: PetSpacing.s2),
                Container(
                  width: _checkSize,
                  height: _checkSize,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: PetColors.coral,
                    shape: BoxShape.circle,
                  ),
                  child: const ComicIcon(
                    LucideIcons.check,
                    size: 14,
                    color: PetColors.onCoral,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
