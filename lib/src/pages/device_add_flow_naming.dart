import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../home/home_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_network_image.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

/// 命名页底部浮动主按钮的高度（与 `device_add_flow_page.dart` 命名步骤的
/// `DeviceAddPrimaryButton` 占位一致）。
const double deviceAddNamingPrimaryButtonHeight = 52;

/// 宠物卡与底部浮动主按钮之间的最小留白。
const double deviceAddNamingFooterGap = 12;

/// 命名页底部为浮动「完成」按钮预留的高度：按钮 + 留白。
///
/// 宠物卡按这段高度上收（卡片底边始终高于按钮顶边）；宠物多到放不下时，
/// 卡片内部滚动，最后一只宠物不会再被按钮压住。
const double deviceAddNamingFooterReserve =
    deviceAddNamingPrimaryButtonHeight + deviceAddNamingFooterGap;

class DeviceAddDeviceNamePanel extends StatelessWidget {
  const DeviceAddDeviceNamePanel({
    required this.controller,
    required this.binding,
    required this.deviceType,
    required this.pets,
    required this.petsLoading,
    required this.petsLoaded,
    required this.selectedPetId,
    required this.onSelectPet,
    required this.onRetryPets,
    required this.messages,
    super.key,
  });

  final TextEditingController controller;
  final bool binding;
  final DeviceType deviceType;
  final List<HomePet> pets;
  final bool petsLoading;

  /// 宠物列表是否成功加载过：空列表 + 已加载 = 友好空态；未加载 = 失败态（带重试）。
  final bool petsLoaded;
  final String? selectedPetId;

  /// 选中 / 取消选中绑定宠物：传 `null` 表示这次不绑定宠物。
  final ValueChanged<String?> onSelectPet;
  final VoidCallback onRetryPets;

  /// 文案目录：只用于空输入时的占位提示。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final showPetBinding = deviceType == DeviceType.collar;
    return Stack(
      key: const ValueKey('device-add-name-panel'),
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 42,
          height: 118,
          child: Center(
            child: MaoqiuButlerOrb(
              size: 118,
              animationKeyPrefix: 'device-add-naming-orb',
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 176,
          height: 30,
          child: Center(
            child: Text(
              '设备已添加',
              textAlign: TextAlign.center,
              textScaler: deviceAddTextScaler,
              style: TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.pageTitle,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 213,
          height: 18,
          child: Center(
            child: Text(
              '为设备设置一个好记的名称',
              textAlign: TextAlign.center,
              textScaler: deviceAddTextScaler,
              style: TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 259,
          height: 18.85,
          child: Text(
            '设备名称',
            textScaler: deviceAddTextScaler,
            style: TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 294.5,
          height: 53,
          child: DecoratedBox(
            key: const ValueKey('device-add-name-frame'),
            decoration: BoxDecoration(
              color: PetColors.surface,
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => Stack(
                children: [
                  Positioned.fill(
                    left: 15,
                    right: 15,
                    top: 1,
                    bottom: 1,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: deviceAddTextScaler),
                      child: TextField(
                        key: const ValueKey('device-add-name-field'),
                        controller: controller,
                        enabled: !binding,
                        maxLength: 10,
                        maxLines: 1,
                        // 不要设置 autocorrect/enableSuggestions=false，否则 Android 会把
                        // 输入类型映射成密码变体，小米会强制弹出无法输入中文拼音的安全键盘。
                        keyboardType: TextInputType.text,
                        textInputAction: TextInputAction.done,
                        textAlignVertical: TextAlignVertical.center,
                        cursorColor: const Color(0xFF111827),
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.bodyLarge,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.regular,
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          // 删空后显示提示（用户口径 2026-10-23：「是我删完后，你应该
                          // 显示请输入设备名称的提示」）。
                          hintText: messages.deviceNameRequiredNotice,
                          hintStyle: const TextStyle(
                            color: Color(0xFF4B5563),
                            fontSize: PetTextSize.bodyLarge,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.regular,
                          ),
                          contentPadding: const EdgeInsets.fromLTRB(
                            0,
                            13.5,
                            78,
                            13.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: value.text.isEmpty ? 15 : 47,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Text(
                        '${value.text.characters.length}/10',
                        key: const ValueKey('device-add-name-count'),
                        textScaler: deviceAddTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.fixed,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (value.text.isNotEmpty)
                    Positioned(
                      right: 3,
                      top: 4.5,
                      child: GestureDetector(
                        key: const ValueKey('device-add-name-clear'),
                        behavior: HitTestBehavior.opaque,
                        onTap: controller.clear,
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: ComicIcon(
                              LucideIcons.x,
                              color: Color(0xFF4B5563),
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (showPetBinding)
          Positioned(
            left: 0,
            right: 0,
            top: 372,
            // 底部预留给浮动的「完成」按钮：卡片在这段空间内收口，放不下的宠物
            // 在卡片内部滚动，不会再被按钮遮住（见 `deviceAddNamingFooterReserve`）。
            bottom: deviceAddNamingFooterReserve,
            child: Align(
              alignment: Alignment.topCenter,
              child: DeviceAddCollarPetBindingCard(
                pets: pets,
                loading: petsLoading,
                selectedPetId: selectedPetId,
                petsLoaded: petsLoaded,
                onSelectPet: onSelectPet,
                onRetry: onRetryPets,
                messages: messages,
              ),
            ),
          ),
      ],
    );
  }
}

class DeviceAddCollarPetBindingCard extends StatelessWidget {
  const DeviceAddCollarPetBindingCard({
    required this.pets,
    required this.loading,
    required this.petsLoaded,
    required this.selectedPetId,
    required this.onSelectPet,
    required this.onRetry,
    required this.messages,
    super.key,
  });

  final List<HomePet> pets;
  final bool loading;

  /// 宠物列表是否成功加载过：决定空列表渲染「友好空态」还是「加载失败 + 重试」。
  final bool petsLoaded;
  final String? selectedPetId;

  /// 选中 / 取消选中绑定宠物：传 `null` 表示这次不绑定宠物。
  final ValueChanged<String?> onSelectPet;
  final VoidCallback onRetry;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('device-add-collar-pet-binding'),
      // 卡片按内容高度收口（外层 Align 已放开高度约束）；宠物多到超出可用高度时，
      // 由下面的 Flexible 把剩余高度交给列表，在卡片内部滚动而不是溢出被裁掉。
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '选择绑定宠物',
          textScaler: deviceAddTextScaler,
          style: TextStyle(
            color: PetColors.textWarmMuted,
            fontSize: PetTextSize.label,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: 9),
        Flexible(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: PetColors.surface,
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: _petBindingContent(),
          ),
        ),
      ],
    );
  }

  /// 账号还没有宠物：告诉用户「先绑定设备也没关系」，不催、不报错。
  Widget _buildFriendlyEmpty() {
    return Padding(
      key: const ValueKey('device-add-collar-pet-empty'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFF2F8FF),
              shape: BoxShape.circle,
            ),
            child: const ComicIcon(
              LucideIcons.pawPrint,
              color: Color(0xFFD58868),
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  messages.linkedPetAddFlowEmptyTitle,
                  textScaler: deviceAddTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  messages.linkedPetAddFlowEmptyHint,
                  textScaler: deviceAddTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 宠物列表加载失败（不是「没有宠物」）：保留重试。
  Widget _buildLoadFailed() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              messages.linkedPetAddFlowLoadFailedHint,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
          GestureDetector(
            key: const ValueKey('device-add-collar-pet-retry'),
            behavior: HitTestBehavior.opaque,
            onTap: onRetry,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                '重试',
                textScaler: deviceAddTextScaler,
                style: TextStyle(
                  color: PetColors.coralDeep,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _petBindingContent() {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: PetColors.coralDeep,
            ),
          ),
        ),
      );
    }
    if (pets.isEmpty) {
      // 真的没有宠物：友好空态，不出现「重试」（用户口径 2026-12-02：
      // 重试按钮看起来像报错）。只有列表加载失败才保留重试。
      return petsLoaded ? _buildFriendlyEmpty() : _buildLoadFailed();
    }
    return ListView.separated(
      key: const ValueKey('device-add-collar-pet-list'),
      padding: EdgeInsets.zero,
      // 高度已由外层 Flexible 限死：内容少时按内容收口，内容多时在卡片内滚动。
      shrinkWrap: true,
      primary: false,
      physics: const ClampingScrollPhysics(),
      itemCount: pets.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final pet = pets[index];
        final selected = pet.petId == selectedPetId;
        return DeviceAddPetChoiceRow(
          pet: pet,
          selected: selected,
          // 再次点击已选中的宠物会取消选中，再点一次继续选中
          // （用户口径 2026-12-03）。
          onTap: () => onSelectPet(selected ? null : pet.petId),
        );
      },
    );
  }
}

class DeviceAddPetChoiceRow extends StatelessWidget {
  const DeviceAddPetChoiceRow({
    required this.pet,
    required this.selected,
    required this.onTap,
    this.margin = const EdgeInsets.symmetric(horizontal: 9),
    super.key,
  });

  final HomePet pet;
  final bool selected;
  final VoidCallback onTap;

  /// 行外边距：命名页卡片内沿用 9dp 内缩；放进底部弹层等已自带内边距的容器时传
  /// `EdgeInsets.zero`，让行与标题左对齐。
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: ValueKey('device-add-collar-pet-${pet.petId}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 42,
          margin: margin,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
            // 行尾勾号保留，文字不变。
            color: selected ? PetListSelectStyle.face : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? PetListSelectStyle.border
                : Border.all(color: Colors.transparent),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: PetNetworkImage(
                    url: pet.avatarUrl ?? '',
                    fallback: const DeviceAddPetAvatarFallback(),
                    fit: BoxFit.cover,
                    // 28×28 头像按「尺寸×2」约定解码降采样。
                    decodeWidth: 56,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  pet.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceAddTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              // 只有选中项显示勾选标记；未选中项不再显示「›」箭头（用户口径
              // 2026-10-14：绑定宠物行最右边的右箭头要去掉）。
              if (selected)
                const Text(
                  '✓',
                  textScaler: deviceAddTextScaler,
                  style: TextStyle(
                    color: PetColors.coralDeep,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeviceAddPetAvatarFallback extends StatelessWidget {
  const DeviceAddPetAvatarFallback({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFEEF0F4),
      child: ComicIcon(
        LucideIcons.pawPrint,
        color: Color(0xFFD5A281),
        size: 16,
      ),
    );
  }
}
