import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_add_flow_controller_notifier.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_accent_capsule.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/prototype_dialog_close_button.dart';
import '../widgets/radar_scan_indicator.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddWifiConfigPanel extends ConsumerWidget {
  const DeviceAddWifiConfigPanel({
    required this.wifiName,
    required this.wifiPassword,
    required this.onOpenWifiPicker,
    super.key,
  });

  final TextEditingController wifiName;
  final TextEditingController wifiPassword;
  final VoidCallback onOpenWifiPicker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Stack(
      key: const ValueKey('device-add-wifi-panel'),
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 42,
          height: 118,
          child: Center(child: MaoqiuButlerOrb(size: 96)),
        ),
        Positioned(
          left: 18,
          right: 18,
          top: 176,
          child: Text(
            messages.addFlowWifiNetworkHint,
            maxLines: 2,
            textAlign: TextAlign.center,
            textScaler: deviceAddTextScaler,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 236.375,
          child: DeviceAddWifiField(
            key: const ValueKey('device-add-wifi-name-field'),
            label: messages.wifiNameLabel,
            hint: messages.wifiNameHint,
            controller: wifiName,
            trailingLabel: messages.wifiSwitchNetworkLabel,
            onTrailing: onOpenWifiPicker,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 337.875,
          child: DeviceAddWifiField(
            key: const ValueKey('device-add-wifi-password-field'),
            label: messages.wifiPasswordLabel,
            hint: messages.wifiPasswordHint,
            controller: wifiPassword,
            obscureText: true,
          ),
        ),
      ],
    );
  }
}

class DeviceAddWifiField extends StatefulWidget {
  const DeviceAddWifiField({
    required this.label,
    this.hint = '',
    required this.controller,
    this.obscureText = false,
    this.trailingLabel,
    this.onTrailing,
    super.key,
  });

  final String label;

  /// 框内提示（用户口径 2026-10-10：名称 / 密码两个框里都要有提示文案）。
  /// 可选：留空即不显示提示（调用方在本文件内都已传值）。
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final String? trailingLabel;
  final VoidCallback? onTrailing;

  @override
  State<DeviceAddWifiField> createState() => _DeviceAddWifiFieldState();
}

class _DeviceAddWifiFieldState extends State<DeviceAddWifiField> {
  late bool _obscured = widget.obscureText;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  @override
  Widget build(BuildContext context) {
    final trailingLabel = widget.trailingLabel;
    return SizedBox(
      height: 85.5,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 19,
            child: Text(
              widget.label,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 27.5,
            height: 58,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: deviceAddTextScaler),
              child: TextField(
                key: ValueKey(
                  widget.obscureText
                      ? 'device-add-wifi-password'
                      : 'device-add-wifi-name',
                ),
                controller: widget.controller,
                obscureText: widget.obscureText && _obscured,
                maxLines: 1,
                textAlignVertical: TextAlignVertical.center,
                cursorColor: const Color(0xFF111827),
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.regular,
                ),
                decoration: InputDecoration(
                  isDense: false,
                  constraints: const BoxConstraints.tightFor(height: 58),
                  filled: true,
                  fillColor: Colors.white,
                  // 用户口径 2026-10-10 晚：「切换网络」不再用覆盖层定位。
                  // 覆盖层是按这个 58dp 盒子摆的，而 Android 上填充框实际只有
                  // ~46dp（真机实测 45.7dp），按钮于是从框里冒出来、下沿外露
                  // 约 4.7dp。改回框内 `suffixIcon`：位置由 `InputDecorator`
                  // 自己算，框实际多高都垂直居中；`suffixIconConstraints`
                  // 必须给（默认 minHeight 48 会把框撑高，那正是 2026-10-10
                  // 上午「名称和密码框不一样大」的原因）。
                  contentPadding: const EdgeInsets.fromLTRB(16, 17, 4, 17),
                  hintText: widget.hint,
                  hintStyle: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.regular,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  suffixIcon: trailingLabel != null
                      ? _switchNetworkSuffix(trailingLabel)
                      : _passwordSuffix(),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 0,
                    minHeight: 0,
                    maxHeight: 44,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 名称框右侧「切换网络」：框内后缀位（92 × 42 胶囊），右侧留 8dp。
  ///
  /// 材质换成全 App 唯一的**珊瑚玻璃胶囊**（`PetAccentCapsuleFace`，用户口径
  /// 2026-10-15 的全量收口口径；用户 2026-10-13 复查这颗：「这个切换网络的按钮
  /// 没质感，按着最新的按钮规范统一」）——原来的浅珊瑚平底（`#FFF0ED` +
  /// `coralDeep` 字、圆角 12）在输入框里读起来是一块贴纸。
  ///
  /// 几何沿用原值（92 × 42、右侧 8dp、字号 12 / w800 / `deviceAddTextScaler`、
  /// key 与回调），唯二变化是圆角由 12 统一到 `PetRadius.control`(16)、
  /// 字色取珊瑚面上的 [PetColors.onCoral]（白）。
  ///
  /// 落影取**贴身那一档**（[PetShadows.taskTabCoralThumb]）：主按钮的
  /// [PetShadows.actionPill] 头一层是 blur 18 / spread 1 的暖白光晕，42dp 的小片子
  /// 套上去会糊出胶囊外，而这里胶囊四边只有 8dp 余量、再外面就是输入框描边
  /// （`PetAccentCapsuleFace` 注释里写明的「尺寸明显更小的复用方覆盖」口径）。
  ///
  /// 原来这颗裸 `GestureDetector` 不带按压缩放，故不另包一层按压组件——与全量收口
  /// 时「无缩放反馈的站点保持原手感」（AGENTS §60）一致。
  Widget _switchNetworkSuffix(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        key: const ValueKey('device-add-wifi-switch'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTrailing,
        // 外框宽高仍由这里钉死 92 × 42：面片内是 `Center`，松约束下会被内容撑，
        // 用 `SizedBox` 给死约束才能保住改前的胶囊尺寸（§22 几何不跳）。
        child: SizedBox(
          width: 92,
          height: 42,
          child: PetAccentCapsuleFace(
            height: 42,
            depth: 4,
            radius: PetRadius.control,
            shadow: PetShadows.taskTabCoralThumb,
            child: Text(
              label,
              textAlign: TextAlign.center,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: PetColors.onCoral,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 密码框右侧的清除 + 明暗切换：同为框内后缀位，各 44dp 触控区。
  Widget _passwordSuffix() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.controller.text.isNotEmpty)
          GestureDetector(
            key: const ValueKey('device-add-wifi-password-clear'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.controller.clear,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CustomPaint(painter: DeviceAddClearPainter()),
                ),
              ),
            ),
          ),
        GestureDetector(
          key: const ValueKey('device-add-wifi-password-toggle'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _obscured = !_obscured),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(
                  painter: DeviceAddEyePainter(obscured: _obscured),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DeviceAddWifiNetworkPickerOverlay extends ConsumerWidget {
  const DeviceAddWifiNetworkPickerOverlay({
    required this.safeBottom,
    required this.selected,
    required this.data,
    required this.onClose,
    required this.onSelect,
    super.key,
  });

  final double safeBottom;
  final String selected;
  final DeviceWifiPickerData data;
  final VoidCallback onClose;
  final ValueChanged<String> onSelect;

  String _message(DeviceMessageCatalog messages) => switch (data.status) {
    DeviceWifiPickerStatus.loading => messages.wifiScanningLabel,
    DeviceWifiPickerStatus.empty => messages.wifiEmptyLabel,
    DeviceWifiPickerStatus.wifiDisabled => messages.wifiDisabledLabel,
    DeviceWifiPickerStatus.locationDisabled =>
      messages.wifiLocationDisabledLabel,
    DeviceWifiPickerStatus.permissionDenied => messages.wifiPermissionLabel,
    DeviceWifiPickerStatus.unavailable => messages.wifiUnsupportedLabel,
    DeviceWifiPickerStatus.error => messages.wifiListFailedLabel,
    DeviceWifiPickerStatus.success => '',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: const ColoredBox(color: Color(0x61111827)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PetBottomSheetSurface(
              key: const ValueKey('device-add-wifi-picker'),
              constraints: const BoxConstraints(maxHeight: 520),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 22 + safeBottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          messages.wifiPickerTitle,
                          textScaler: deviceAddTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          child: PrototypeDialogCloseButton(onPressed: onClose),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(child: _buildContent(messages)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(DeviceMessageCatalog messages) {
    if (data.status == DeviceWifiPickerStatus.success) {
      return ListView.separated(
        key: const ValueKey('device-add-wifi-list'),
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        itemCount: data.networks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final network = data.networks[index];
          return DeviceAddWifiNetworkTile(
            network: network,
            active: network.ssid == selected,
            onSelect: onSelect,
          );
        },
      );
    }
    return SizedBox(
      key: const ValueKey('device-add-wifi-message'),
      height: 160,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 用户口径 2026-10-13：扫描中要有一枚转圈的 loading，光有文案没有反馈。
            // 同日改口径：这个页面要的是**扫描**的动效，不是 loading 的读感 ⇒
            // 转圈环换成雷达扫描盘（静盘刻度 + 顺时针扫过的扇区波束）。
            // 其余提示态（空 / Wi-Fi 关闭 / 定位关闭 / 无权限 / 失败）保持纯文案不动。
            if (data.status == DeviceWifiPickerStatus.loading) ...[
              const RadarScanIndicator(
                key: ValueKey('device-add-wifi-scanning-radar'),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              _message(messages),
              textAlign: TextAlign.center,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceAddWifiNetworkTile extends StatelessWidget {
  const DeviceAddWifiNetworkTile({
    required this.network,
    required this.active,
    required this.onSelect,
    super.key,
  });

  final DeviceWifiNetwork network;
  final bool active;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    // 2026-11-11 用户口径：「选择 wifi 时 5G 的 wifi 被禁止了不能选择，把这个限制放开」
    // —— 2.4G / 5G 一律可选，频段只作为信号描述里的中性提示，不再影响可点选性。
    return GestureDetector(
      key: ValueKey('device-add-wifi-network-${network.ssid}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelect(network.ssid),
      child: Container(
        height: 58,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
          // 行尾原有勾选指示器保留，SSID / 信号文案不变。
          color: active ? PetListSelectStyle.face : Colors.white,
          border: active
              ? PetListSelectStyle.border
              : Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F8FF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const SizedBox(
                width: 23,
                height: 23,
                child: CustomPaint(painter: DeviceAddWifiIconPainter()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    network.ssid,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    network.displaySignalLabel,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.micro,
                    ),
                  ),
                ],
              ),
            ),
            if (active)
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFF4397F7),
                  shape: BoxShape.circle,
                ),
                child: const Text(
                  '✓',
                  textScaler: deviceAddTextScaler,
                  style: TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
