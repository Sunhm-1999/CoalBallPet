// 项圈设备关联宠物头像：设备页卡片头部与项圈设置「绑定宠物」行共用。
// 统一走「设备 → petId → homePets」链路解析宠物，避免与 App 当前选中宠物混用。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_network_image.dart';
import 'dart:async';

import '../theme/pet_tokens.dart';

class CollarAssociatedPetAvatar extends ConsumerStatefulWidget {
  const CollarAssociatedPetAvatar({
    super.key,
    required this.petId,
    required this.deviceId,
  });

  final String petId;
  final String deviceId;

  @override
  ConsumerState<CollarAssociatedPetAvatar> createState() =>
      CollarAssociatedPetAvatarState();
}

/// 按设备绑定的 petId 从 homePets 取宠物；找不到或 petId 为空返回 null。
@visibleForTesting
HomePet? homePetByPetId({
  required String petId,
  required List<HomePet> homePets,
}) {
  final normalized = petId.trim();
  if (normalized.isEmpty) return null;
  for (final pet in homePets) {
    if (pet.petId == normalized) return pet;
  }
  return null;
}

/// 解析与设备关联的宠物（通过宠物的设备能力列表匹配 deviceId）。
///
/// 结果缓存与在飞合并由 [CollarAssociatedPetCache]（Provider 注入）承担——
/// 原实现是模块级全局可变 Map（AGENTS §7/§50 禁止），且卡片头部与「绑定宠物」
/// 行同时挂载时会对每个宠物各发一次 `getDashboard`（§7.4）。
class CollarAssociatedPetAvatarState
    extends ConsumerState<CollarAssociatedPetAvatar> {
  HomePet? _pet;
  bool _resolved = false;

  List<HomePet> get _homePets => ref.read(homePetsProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(_resolve());
  }

  @override
  void didUpdateWidget(covariant CollarAssociatedPetAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.petId == widget.petId &&
        oldWidget.deviceId == widget.deviceId) {
      return;
    }
    // 设置页绑定 / 换绑宠物后 parent 会传新的 petId：旧解析结果必须作废，
    // 否则头像还会停在换绑前那只宠物。
    _resolved = false;
    _pet = null;
    unawaited(
      _resolve().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  Future<void> _resolve() async {
    if (_resolved) return;
    final petId = widget.petId.trim();
    if (petId.isNotEmpty) {
      // 设备已绑定宠物：直接按 petId 取 homePets，不发起额外请求。
      _resolved = true;
      _pet = homePetByPetId(petId: petId, homePets: _homePets);
      return;
    }
    if (widget.deviceId.isEmpty || _homePets.isEmpty) return;
    _resolved = true;
    final pet = await _resolveAssociatedPet(
      deviceId: widget.deviceId,
      homePets: _homePets,
    );
    if (!mounted) return;
    setState(() => _pet = pet);
  }

  Future<HomePet?> _resolveAssociatedPet({
    required String deviceId,
    required List<HomePet> homePets,
  }) {
    return ref
        .read(collarAssociatedPetCacheProvider)
        .resolve(deviceId, () => _matchAssociatedPet(deviceId, homePets));
  }

  /// 逐个宠物查 dashboard 的设备能力清单，匹配 [deviceId]；
  /// 结果由 [CollarAssociatedPetCache] 缓存（未命中的部分不缓存，允许重试）。
  Future<HomePet?> _matchAssociatedPet(
    String deviceId,
    List<HomePet> homePets,
  ) async {
    final repository = ref.read(homeRepositoryProvider);
    if (repository == null) return null;
    for (final pet in homePets) {
      final result = await repository.getDashboard(
        pet: pet,
        localDate: DateTime.now(),
      );
      if (result is! HomeSucceeded<HomeDashboardSnapshot>) continue;
      final matches = result.value.deviceCapabilities.items.any(
        (item) => item.deviceId == deviceId,
      );
      if (matches) return pet;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final pet = _pet;
    final avatarUrl = pet?.avatarUrl;
    final messages = ref.watch(deviceMessagesProvider);
    return Semantics(
      label: pet == null
          ? messages.collarLinkedPetPlaceholder
          : messages.collarLinkedPetSemantics(pet.name),
      child: Container(
        width: 38,
        height: 38,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: const Color(0xFFE5E7EB)),
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F5B3D32),
              offset: Offset(0, 4),
              blurRadius: 9,
            ),
          ],
        ),
        child: ClipOval(
          child: PetNetworkImage(
            url: avatarUrl ?? '',
            fallback: const ColoredBox(
              color: Color(0xFFF2F8FF),
              child: Center(
                child: ComicIcon(
                  LucideIcons.pawPrint,
                  size: 20,
                  color: Color(0xFFD58868),
                ),
              ),
            ),
            fit: BoxFit.cover,
            decodeWidth: 96,
          ),
        ),
      ),
    );
  }
}
