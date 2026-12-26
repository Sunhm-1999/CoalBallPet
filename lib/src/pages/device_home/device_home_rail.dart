import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_status_dot.dart';

/// 设备主页顶部的缩略图轨：点谁原地换谁，不离开当前页。
class DeviceHomeRail extends StatefulWidget {
  const DeviceHomeRail({
    super.key,
    required this.devices,
    required this.selectedId,
    required this.onSelect,
  });

  final List<DeviceHomeDevice> devices;
  final String selectedId;
  final ValueChanged<DeviceHomeDevice> onSelect;

  @override
  State<DeviceHomeRail> createState() => _DeviceHomeRailState();
}

class _DeviceHomeRailState extends State<DeviceHomeRail> {
  /// 单项宽度 72 + 间距 8。
  static const double _itemStride = 80;

  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _scheduleScrollToSelected(animate: false);
  }

  @override
  void didUpdateWidget(covariant DeviceHomeRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      _scheduleScrollToSelected();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scheduleScrollToSelected({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final int index = widget.devices.indexWhere(
        (DeviceHomeDevice device) => device.id == widget.selectedId,
      );
      if (index < 0) return;
      final double target = (index * _itemStride).clamp(
        0.0,
        _controller.position.maxScrollExtent,
      );
      if (!animate || MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpTo(target);
        return;
      }
      _controller.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 76,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (
              int index = 0;
              index < widget.devices.length;
              index++
            ) ...<Widget>[
              if (index > 0) const SizedBox(width: 8),
              _RailItem(
                device: widget.devices[index],
                label: _labelFor(l10n, widget.devices[index]),
                selected: widget.devices[index].id == widget.selectedId,
                onTap: () => widget.onSelect(widget.devices[index]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _labelFor(AppLocalizations l10n, DeviceHomeDevice device) {
    final String name = device.displayName.trim();
    return name.isEmpty ? deviceProductName(l10n, device.type) : name;
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.device,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final DeviceHomeDevice device;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 50,
                height: 50,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: PetColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? PetColors.text
                                : PetColors.surfaceBorder,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.asset(
                            device.heroAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              LucideIcons.monitorSmartphone,
                              size: 26,
                              color: PetColors.textTertiary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: PetColors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: DeviceStatusDot(
                          status: device.onlineStatus,
                          size: 7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? PetColors.text : PetColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
