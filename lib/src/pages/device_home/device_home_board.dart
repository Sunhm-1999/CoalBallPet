import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/device_messages.dart';
import '../../device/device_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../../widgets/prototype_pull_to_refresh.dart';
import '../devices_common_types.dart';
import 'device_home_actions.dart';
import 'device_home_metrics.dart';
import 'device_home_pet_binding.dart';
import 'device_home_models.dart';
import 'device_home_rail.dart';
import 'device_home_sections.dart';
import 'device_home_selection_provider.dart';
import 'device_home_stage.dart';

/// 设备 Tab 的 v2「当前设备的产品主页」。
///
/// 一台设备一张主页：缩略图轨切换 → 官方大图舞台 → 今日三条 / 设备状态 →
/// 常用功能盘（设备设置是最后一格）。列表只保留在页头的「管理」面板里。
class DeviceHomeBoard extends ConsumerStatefulWidget {
  const DeviceHomeBoard({
    super.key,
    required this.devices,
    required this.scrollController,
    required this.deviceMessages,
    required this.onOpenDetail,
    required this.onOpenFeature,
    required this.onOpenSettings,
    this.onRefresh,
  });

  final List<DeviceHomeDevice> devices;
  final ScrollController scrollController;
  final DeviceMessageCatalog deviceMessages;
  final void Function(DeviceKind type, DeviceSummary? device) onOpenDetail;
  final void Function(DeviceKind type, String label, DeviceSummary? device)
  onOpenFeature;
  final void Function(DeviceKind type, DeviceSummary? device) onOpenSettings;
  final Future<void> Function()? onRefresh;

  @override
  ConsumerState<DeviceHomeBoard> createState() => _DeviceHomeBoardState();
}

class _DeviceHomeBoardState extends ConsumerState<DeviceHomeBoard> {
  DeviceHomeDevice get _first => widget.devices.first;

  DeviceHomeDevice _resolveSelected() {
    final String? selectedId = ref.watch(deviceHomeSelectionProvider);
    if (selectedId != null) {
      for (final DeviceHomeDevice device in widget.devices) {
        if (device.id == selectedId) return device;
      }
    }
    return _first;
  }

  void _select(DeviceHomeDevice device) {
    if (device.id == _resolveSelected().id) return;
    ref.read(deviceHomeSelectionProvider.notifier).select(device.id);
    final ScrollController controller = widget.scrollController;
    if (!controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpTo(0);
      return;
    }
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final DeviceHomeDevice selected = _resolveSelected();
    final bool showRail = widget.devices.length > 1;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<DeviceHomeAction> actions = buildDeviceHomeActions(
      context: context,
      device: selected,
      messages: widget.deviceMessages,
      onOpenFeature: widget.onOpenFeature,
      onOpenDetail: widget.onOpenDetail,
      onOpenSettings: widget.onOpenSettings,
    );
    final bool hasStatusBand =
        selected.type == DeviceKind.camera ||
        selected.type == DeviceKind.litter;

    final Widget list = PrototypePullToRefresh(
      keyPrefix: 'device-home-pull-refresh',
      copy: PrototypeRefreshCopy(
        refreshing: widget.deviceMessages.devicesRefreshingCopy,
        complete: widget.deviceMessages.devicesRefreshedCopy,
      ),
      onRefresh: widget.onRefresh,
      child: ListView(
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          top: showRail ? 4 : 9,
          bottom:
              MediaQuery.paddingOf(context).bottom +
              PetSizes.bottomNavigationFloatingExtent +
              PetSizes.dockedBottomNavigationClearance,
        ),
        children: <Widget>[
          DeviceHomeStage(
            key: ValueKey<String>('device-home-stage-${selected.id}'),
            device: selected,
          ),
          if (selected.type == DeviceKind.collar && selected.device != null)
            DeviceHomePetBinding(
              key: ValueKey<String>('device-home-pet-${selected.id}'),
              device: selected,
              onOpenSettings: widget.onOpenSettings,
            ),
          DeviceHomeMetrics(
            key: ValueKey<String>('device-home-metrics-${selected.id}'),
            device: selected,
          ),
          if (hasStatusBand)
            DeviceHomeStatusBand(
              key: ValueKey<String>('device-home-status-${selected.id}'),
              device: selected,
            ),
          DeviceHomeSectionLabel(text: l10n.deviceHomeCommon),
          DeviceHomeFunctionGrid(actions: actions),
          const SizedBox(height: 28),
        ],
      ),
    );

    if (!showRail) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DeviceHomeRail(
          devices: widget.devices,
          selectedId: selected.id,
          onSelect: _select,
        ),
        Expanded(child: list),
      ],
    );
  }
}
