import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/navigation_providers.dart';
import '../app/providers/profile_providers.dart';
import '../data/pet_demo_data.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import 'pet_avatar_image.dart';
import 'pet_header_press_feedback.dart';
import 'pet_row_avatar.dart';

/// 顶部 Action Bar 的宠物切换条：横向排布当前账号下的全部宠物头像。
///
/// - 选中头像放大并加一圈选中描边，未选中头像缩小居中在旁边；
/// - 多宠物时横向滚动，可滚动方向的两端做渐隐遮罩；
/// - 点击未选中头像会先写入 [petHandoffProvider] / [profileSelectedPetProvider]
///   让两页立即切到目标宠物，再调用首页数据源刷新该宠物的 dashboard；
///   刷新失败或服务端回落到其它宠物时恢复原选中态。
class PetHeaderSwitcher extends ConsumerStatefulWidget {
  const PetHeaderSwitcher({required this.keyPrefix, super.key});

  /// 测试 / 语义键前缀，区分主页与健康页上的两份实例。
  final String keyPrefix;

  /// 顶栏内容行高（不含状态栏）。
  static const double height = 60;

  @override
  ConsumerState<PetHeaderSwitcher> createState() => _PetHeaderSwitcherState();
}

class _PetHeaderSwitcherState extends ConsumerState<PetHeaderSwitcher> {
  static const double _selectedSize = 56;
  static const double _unselectedSlotWidth = 44;
  static const double _itemGap = 2;

  /// 未选中项（44 + 2）的步长；选中项自身宽 56，但前后各项仍按这个步长排。
  static const double _itemStride = _unselectedSlotWidth + _itemGap;
  static const double _fadeExtent = PetSpacing.s5;
  static const double _selectedRingWidth = 2;
  static const double _selectedAvatarSize =
      _selectedSize - _selectedRingWidth * 2;
  static const double _unselectedAvatarSize = 36;
  static const Color _maskOpaque = Color(0xFFFFFFFF);
  static const Color _maskTransparent = Color(0x00FFFFFF);

  final ScrollController _scrollController = ScrollController();

  /// 连续点击时只允许最后一次切换写回失败回滚。
  int _switchAttempt = 0;

  String? _lastSelectedId;
  int _lastPetCount = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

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
    final PetDemoProfile? previousProfile = ref.read(
      profileSelectedPetProvider,
    );
    final HomePet? previousHandoff = ref.read(petHandoffProvider);

    // 立即让顶部切换条、宠物卡、健康页和底部导航切到目标宠物；dashboard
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

  void _scheduleReveal(String? petId, List<HomePet> pets) {
    if (petId == null) return;
    final List<HomePet> snapshot = List<HomePet>.of(pets, growable: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastSelectedId != petId) return;
      if (!_scrollController.hasClients) return;
      final int index = snapshot.indexWhere(
        (HomePet pet) => pet.petId == petId,
      );
      if (index < 0) return;

      final ScrollPosition position = _scrollController.position;
      final double left = index * _itemStride;
      final double right = left + _selectedSize;
      final double viewport = position.viewportDimension;
      double target = position.pixels;
      if (left < position.pixels) {
        target = left - _fadeExtent;
      } else if (right > position.pixels + viewport) {
        target = right - viewport + _fadeExtent;
      }
      target = target.clamp(0.0, position.maxScrollExtent);
      if ((target - position.pixels).abs() < 0.5) return;

      if (MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: PetMotion.normal,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Widget _applyFade(
    Widget child,
    double width, {
    required bool fadeLeft,
    required bool fadeRight,
  }) {
    if ((!fadeLeft && !fadeRight) || width <= 0) return child;
    final double fade = (_fadeExtent / width).clamp(0.0, 0.5);
    final List<Color> colors = <Color>[];
    final List<double> stops = <double>[];
    if (fadeLeft) {
      colors
        ..add(_maskTransparent)
        ..add(_maskOpaque);
      stops
        ..add(0)
        ..add(fade);
    } else {
      colors.add(_maskOpaque);
      stops.add(0);
    }
    if (fadeRight) {
      if (stops.last < 1 - fade) {
        colors.add(_maskOpaque);
        stops.add(1 - fade);
      }
      colors.add(_maskTransparent);
      stops.add(1);
    } else if (stops.last < 1) {
      colors.add(_maskOpaque);
      stops.add(1);
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: colors,
        stops: stops,
      ).createShader(bounds),
      child: child,
    );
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

    // 刚创建 / 刚加入的宠物可能还没进列表，先补到最前，避免交接期间切换条
    // 找不到当前选中项。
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

    if (selectedId != _lastSelectedId || pets.length != _lastPetCount) {
      _lastSelectedId = selectedId;
      _lastPetCount = pets.length;
      _scheduleReveal(selectedId, pets);
    }

    return SizedBox(
      height: PetHeaderSwitcher.height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 0;
          final double contentWidth = pets.isEmpty
              ? 0
              : (pets.length - 1) * _itemStride + _selectedSize;
          final bool canScroll = contentWidth > width + 0.5;
          final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

          final Widget list = ListView.builder(
            key: ValueKey<String>('${widget.keyPrefix}-list'),
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: pets.length,
            itemBuilder: (BuildContext context, int index) {
              final HomePet pet = pets[index];
              final bool selected = pet.petId == selectedId;
              final double itemWidth = selected
                  ? _selectedSize
                  : _unselectedSlotWidth;
              return Padding(
                padding: EdgeInsets.only(
                  right: index == pets.length - 1 ? 0 : _itemGap,
                ),
                child: PetHeaderPressFeedback(
                  key: ValueKey<String>('${widget.keyPrefix}-${pet.petId}'),
                  semanticLabel: pet.name,
                  selected: selected,
                  onTap: () => _selectPet(pet),
                  child: SizedBox(
                    width: itemWidth,
                    height: PetHeaderSwitcher.height,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: reduceMotion
                            ? Duration.zero
                            : PetMotion.normal,
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: selected
                            ? _SelectedPetAvatar(
                                key: const ValueKey<String>('selected'),
                                pet: pet,
                                keyPrefix: widget.keyPrefix,
                              )
                            : _UnselectedPetAvatar(
                                key: const ValueKey<String>('unselected'),
                                pet: pet,
                                keyPrefix: widget.keyPrefix,
                              ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
          if (!canScroll) return list;
          return AnimatedBuilder(
            animation: _scrollController,
            builder: (BuildContext context, Widget? child) {
              final ScrollPosition? position = _scrollController.hasClients
                  ? _scrollController.position
                  : null;
              final double pixels = position?.pixels ?? 0;
              final double maxExtent =
                  position?.maxScrollExtent ??
                  math.max(0.0, contentWidth - width);
              return _applyFade(
                child!,
                width,
                fadeLeft: pixels > 0.5,
                fadeRight: pixels < maxExtent - 0.5,
              );
            },
            child: list,
          );
        },
      ),
    );
  }
}

class _SelectedPetAvatar extends StatelessWidget {
  const _SelectedPetAvatar({
    required this.pet,
    required this.keyPrefix,
    super.key,
  });

  final HomePet pet;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final bool cat = pet.species == HomePetSpecies.cat;
    const double radius = PetRadius.cardLarge;
    return Container(
      width: _PetHeaderSwitcherState._selectedSize,
      height: _PetHeaderSwitcherState._selectedSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: PetColors.coral,
          width: _PetHeaderSwitcherState._selectedRingWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          radius - _PetHeaderSwitcherState._selectedRingWidth,
        ),
        child: PetAvatarImage(
          asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
          networkUrl: pet.avatarUrl,
          imageKey: ValueKey<String>('$keyPrefix-avatar-${pet.petId}'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          decodeWidth: (_PetHeaderSwitcherState._selectedAvatarSize * 2)
              .round(),
        ),
      ),
    );
  }
}

class _UnselectedPetAvatar extends StatelessWidget {
  const _UnselectedPetAvatar({
    required this.pet,
    required this.keyPrefix,
    super.key,
  });

  final HomePet pet;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final bool cat = pet.species == HomePetSpecies.cat;
    return PetRowAvatar(
      size: _PetHeaderSwitcherState._unselectedAvatarSize,
      asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
      networkUrl: pet.avatarUrl,
      imageKey: ValueKey<String>('$keyPrefix-avatar-${pet.petId}'),
    );
  }
}
