import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers/app_providers.dart';
import '../../device/device_messages.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_header_identity_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/comic_icon.dart';
import '../../widgets/pet_avatar_frame.dart';
import '../../widgets/pet_bottom_sheet_surface.dart';
import '../../widgets/pet_header_press_feedback.dart';
import '../../widgets/pet_pressable.dart';
import '../../widgets/prototype_dialog_close_button.dart';
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_home_selection_provider.dart';
import 'device_status_dot.dart';

/// 设备页顶部 Action Bar 的当前设备入口。
///
/// 视觉与交互对齐今日 / 健康页的 `PetHeaderSwitcher`：左侧设备头像、右侧设备名
/// 与下三角，整块可点，点击打开设备切换底部弹层；选择后原地切换当前设备主页。
class DeviceHomeHeaderSwitcher extends ConsumerStatefulWidget {
  const DeviceHomeHeaderSwitcher({
    super.key,
    required this.devices,
    required this.onSelect,
    this.keyPrefix = 'devices-header-device',
  });

  final List<DeviceHomeDevice> devices;
  final ValueChanged<DeviceHomeDevice> onSelect;

  /// 语义 / 测试键前缀，区分不同页面对同一组件的实例。
  final String keyPrefix;

  static const double height = PetHeaderIdentityStyle.height;

  @override
  ConsumerState<DeviceHomeHeaderSwitcher> createState() =>
      _DeviceHomeHeaderSwitcherState();
}

class _DeviceHomeHeaderSwitcherState
    extends ConsumerState<DeviceHomeHeaderSwitcher> {
  DeviceHomeDevice? _resolveSelected(String? selectedId) {
    if (selectedId != null) {
      for (final DeviceHomeDevice device in widget.devices) {
        if (device.id == selectedId) return device;
      }
    }
    return widget.devices.isEmpty ? null : widget.devices.first;
  }

  Future<void> _openSwitcher(
    BuildContext context,
    DeviceHomeDevice selected,
  ) async {
    final DeviceMessageCatalog messages = ref.read(deviceMessagesProvider);
    final DeviceHomeDevice? picked =
        await showModalBottomSheet<DeviceHomeDevice>(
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
          builder: (BuildContext sheetContext) => _DeviceSwitchSheet(
            devices: widget.devices,
            selectedId: selected.id,
            messages: messages,
          ),
        );
    if (!mounted || picked == null || picked.id == selected.id) return;
    widget.onSelect(picked);
  }

  @override
  Widget build(BuildContext context) {
    final String? selectedId = ref.watch(deviceHomeSelectionProvider);
    final DeviceHomeDevice? selected = _resolveSelected(selectedId);
    if (selected == null) return const SizedBox.shrink();

    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final String productName = deviceProductName(l10n, selected.type);
    final String rawName = selected.displayName.trim();
    final String title = rawName.isEmpty ? productName : rawName;

    return SizedBox(
      height: DeviceHomeHeaderSwitcher.height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool compact =
                constraints.maxWidth <
                PetHeaderIdentityStyle.deviceCompactWidthThreshold;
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
              semanticLabel: messages.switchDeviceTitle,
              onTap: () => _openSwitcher(context, selected),
              child: Row(
                children: <Widget>[
                  _DeviceHeaderAvatar(
                    device: selected,
                    size: avatarSize,
                    radius: avatarRadius,
                    inset: avatarInset,
                    imageRadius: imageRadius,
                  ),
                  SizedBox(width: avatarGap),
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            title,
                            key: ValueKey<String>(
                              '${widget.keyPrefix}-name-${selected.id}',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PetTypography.section,
                          ),
                        ),
                        const SizedBox(
                          width: PetHeaderIdentityStyle.nameSexGap,
                        ),
                        const ComicIcon(
                          LucideIcons.chevronDown,
                          size: PetHeaderIdentityStyle.chevronSize,
                          color: PetColors.textSecondary,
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

class _DeviceHeaderAvatar extends StatelessWidget {
  const _DeviceHeaderAvatar({
    required this.device,
    required this.size,
    required this.radius,
    required this.inset,
    required this.imageRadius,
  });

  final DeviceHomeDevice device;
  final double size;
  final double radius;
  final double inset;
  final double imageRadius;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: PetAvatarFrame(
        style: PetAvatarFrameStyle.whiteRim,
        size: size,
        radius: radius,
        inset: inset,
        imageRadius: imageRadius,
        child: ColoredBox(
          color: PetColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(PetSpacing.s1),
            child: Image.asset(
              device.heroAsset,
              fit: BoxFit.contain,
              cacheWidth: PetHeaderIdentityStyle.avatarDecodeWidth,
              errorBuilder: (_, _, _) => const Center(
                child: Icon(
                  LucideIcons.monitorSmartphone,
                  size: 28,
                  color: PetColors.textTertiary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceSwitchSheet extends StatelessWidget {
  const _DeviceSwitchSheet({
    required this.devices,
    required this.selectedId,
    required this.messages,
  });

  final List<DeviceHomeDevice> devices;
  final String selectedId;
  final DeviceMessageCatalog messages;

  /// 与「切换宠物」弹层同一套几何：标题行 44 + 10 + 设备行 70 + 行距 8 + 底部 18。
  static const double _maxHeight = 376;
  static const double _headerHeight = 44;
  static const double _rowHeight = 70;
  static const double _rowGap = 8;
  static const double _rowAvatarSize = 48;
  static const double _rowBottomBreathing = 18;
  static const double _headerGap = 10;

  double _sheetHeight() {
    final int count = devices.length;
    final double content =
        _headerHeight +
        _headerGap +
        count * _rowHeight +
        math.max(0, count - 1) * _rowGap +
        _rowBottomBreathing;
    return math.min(_maxHeight, content);
  }

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: const ValueKey<String>('device-switch'),
      padding: const EdgeInsets.fromLTRB(19, 12, 19, 0),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _sheetHeight(),
          child: Column(
            children: <Widget>[
              SizedBox(
                key: const ValueKey<String>('device-switch-header'),
                height: _headerHeight,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 44),
                      child: Text(
                        messages.switchDeviceTitle,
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
                        key: const ValueKey<String>('device-switch-close'),
                        semanticLabel: messages.closeSwitchDeviceSemantics,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: _headerGap),
              Expanded(
                child: ListView.separated(
                  key: const ValueKey<String>('device-switch-list'),
                  padding: const EdgeInsets.only(bottom: _rowBottomBreathing),
                  itemCount: devices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: _rowGap),
                  itemBuilder: (BuildContext context, int index) {
                    final DeviceHomeDevice device = devices[index];
                    return _DeviceSwitchRow(
                      key: ValueKey<String>(
                        'device-switch-option-${device.id}',
                      ),
                      device: device,
                      messages: messages,
                      selected: device.id == selectedId,
                      avatarSize: _rowAvatarSize,
                      rowHeight: _rowHeight,
                      onTap: () => Navigator.of(context).pop(device),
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

class _DeviceSwitchRow extends StatelessWidget {
  const _DeviceSwitchRow({
    required this.device,
    required this.messages,
    required this.selected,
    required this.avatarSize,
    required this.rowHeight,
    required this.onTap,
    super.key,
  });

  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;
  final bool selected;
  final double avatarSize;
  final double rowHeight;
  final VoidCallback onTap;

  static const double _checkSize = 22;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String productName = deviceProductName(l10n, device.type);
    final String rawName = device.displayName.trim();
    final String title = rawName.isEmpty ? productName : rawName;
    final bool showProduct = !deviceIsDefaultProductName(title, productName);
    return Semantics(
      selected: selected,
      child: PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.control,
        semanticLabel: title,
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
              _DeviceRowAvatar(device: device, size: avatarSize),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      title,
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
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        if (showProduct) ...<Widget>[
                          Flexible(
                            child: Text(
                              productName,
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
                          ),
                          const SizedBox(width: PetSpacing.s1),
                        ],
                        DeviceStatusDot(status: device.onlineStatus, size: 6),
                        const SizedBox(width: PetSpacing.s1),
                        Expanded(
                          child: Text(
                            messages.onlineStatus(device.onlineStatus),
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
                        ),
                      ],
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

class _DeviceRowAvatar extends StatelessWidget {
  const _DeviceRowAvatar({required this.device, required this.size});

  final DeviceHomeDevice device;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(PetSpacing.s1),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.surfaceBorder),
        borderRadius: BorderRadius.circular(PetRadius.control),
        boxShadow: PetShadows.xs,
      ),
      child: Image.asset(
        device.heroAsset,
        fit: BoxFit.contain,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => const Icon(
          LucideIcons.monitorSmartphone,
          size: PetIconSize.small,
          color: PetColors.textTertiary,
        ),
      ),
    );
  }
}
