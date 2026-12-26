import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../data/content_safety.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_app_background.dart';
import 'devices_common.dart';
import 'devices_firmware_page.dart';
import 'devices_settings_widgets.dart';
import 'devices_water_level_controller_notifier.dart';

import '../theme/pet_typography.dart';

/// 饮水机设备专属页面组件：详情概览、出水量、饮水记录、滤芯状态。
/// 饮水机相关的 UI 统一放在本文件。
///
/// 水箱余量（ml）/ 水温（℃）/ 水质（%）来自真实上报接口
/// `GET /furball_home/devices/items/{license}/water_level`，
/// 状态由 [waterLevelStateProvider] 统一持有；接口不返回水箱总容量，
/// 卡片按产品口径以 [WaterLevel.nominalCapacityMilliliters]（1500 ml）为满箱基准
/// 折算百分比展示，同时保留真实毫升数，（不折算「剩余天数」）。

/// 水箱余量 / 水温 / 水质在各展示位共用的一套文案与数值口径。
typedef WaterLevelView = ({
  /// 水箱剩余水量：真实毫升数；加载中/无数据/失败时为占位符。
  String volume,

  /// 卡片水位环的百分比取值（按标称容量折算）；无数据等状态为占位符。
  String percent,

  /// 卡片水位环的进度弧（0–1）；无可用水量时不画弧（传 null）。
  double? progress,

  /// 卡片「剩余水量 / 折算基准容量」取值（例：`800 / 1500 ml`）。
  String capacity,

  /// 水量下方的一行状态：数据新鲜度 / 状态名 / 重试引导。
  String status,

  /// 水温取值；设备未上报该可选字段时为「暂不支持」。
  String temperature,

  /// 水温的紧凑取值（卡片指标行用，未上报时为占位符）。
  String temperatureShort,

  /// 水质取值；设备未上报该可选字段时为「暂不支持」。
  String quality,

  /// 水质的紧凑取值（卡片指标行用，未上报时为占位符）。
  String qualityShort,

  /// 读屏文案。
  String semantics,

  /// 失败态：水位区域可点击重试（不清空已有值）。
  bool retryable,
});

/// 由控制器状态推导展示内容。
///
/// 四种状态：加载中（无历史值）/ 有数据 / 无数据（hasData=false）/
/// 加载失败（有历史值时继续展示历史值，仅状态行提示失败）。
/// 2026-11-19 用户口径：「默认空值全部改成默认值 0 + 单位」——四个数值
/// （水量 / 百分比 / 水温 / 水质）在无数据时展示 `0 ml` / `0%` / `0 ℃`，
/// 只有新鲜度这类时间占位保留 `—`。`hasData=true` 但 `waterTemp`/`quality`
/// 为 0 时仍按「暂不支持」展示，不把协议缺省字段误报成真实读数。
WaterLevelView waterLevelView(
  WaterLevelState state,
  DeviceMessageCatalog messages, {
  DateTime? now,
}) {
  final moment = now ?? DateTime.now();
  final level = state.waterLevel;
  final placeholder = messages.waterLevelPlaceholder;
  // 数值类空值统一走「0 + 单位」，不再复用时间占位符。
  final zeroVolume = messages.waterLevelVolume(0);
  final zeroPercent = messages.waterLevelVolumePercent(0);
  final zeroCapacity = messages.waterLevelCapacity(
    0,
    WaterLevel.nominalCapacityMilliliters,
  );
  final zeroTemperature = messages.waterLevelTemperature(0);
  final zeroQuality = messages.waterLevelQuality(0);
  if (level != null && level.hasData) {
    final reportedAt = level.reportedAt;
    final freshness = reportedAt == null
        ? placeholder
        : messages.waterLevelReportedAt(moment, reportedAt);
    final statusLabel = state.failure != null
        ? messages.waterLevelFailed
        : (level.isStaleAt(moment)
              ? messages.waterLevelStaleLabel
              : messages.waterLevelReportedLabel);
    final temperature = level.hasWaterTemperature
        ? messages.waterLevelTemperature(level.waterTemperatureCelsius)
        : messages.waterLevelUnsupported;
    final quality = level.hasQuality
        ? messages.waterLevelQuality(level.qualityPercent)
        : messages.waterLevelUnsupported;
    final percent = level.volumePercent;
    return (
      volume: messages.waterLevelVolume(level.volumeMilliliters),
      percent: percent == null
          ? zeroPercent
          : messages.waterLevelVolumePercent(percent),
      progress: level.volumeProgress,
      capacity: messages.waterLevelCapacity(
        level.volumeMilliliters,
        WaterLevel.nominalCapacityMilliliters,
      ),
      status: '$statusLabel · $freshness',
      temperature: temperature,
      temperatureShort: level.hasWaterTemperature
          ? temperature
          : messages.waterLevelUnsupported,
      quality: quality,
      qualityShort: level.hasQuality ? quality : messages.waterLevelUnsupported,
      semantics: messages.waterLevelSemantics(
        messages.waterLevelDataSemantics(
          volumeMilliliters: level.volumeMilliliters,
          volumePercent: percent,
          temperature: level.hasWaterTemperature ? temperature : null,
          quality: level.hasQuality ? quality : null,
          freshness: freshness,
        ),
      ),
      retryable: state.failure != null,
    );
  }
  if (state.failure != null) {
    return (
      volume: zeroVolume,
      percent: zeroPercent,
      progress: null,
      capacity: zeroCapacity,
      status: '${messages.waterLevelFailed} · ${messages.waterLevelRetry}',
      temperature: zeroTemperature,
      temperatureShort: zeroTemperature,
      quality: zeroQuality,
      qualityShort: zeroQuality,
      semantics: messages.waterLevelSemantics(
        messages.waterLevelFailureSemantics,
      ),
      retryable: true,
    );
  }
  if (state.loading || !state.hasLoaded) {
    return (
      volume: zeroVolume,
      percent: zeroPercent,
      progress: null,
      capacity: zeroCapacity,
      status: messages.waterLevelLoading,
      temperature: zeroTemperature,
      temperatureShort: zeroTemperature,
      quality: zeroQuality,
      qualityShort: zeroQuality,
      semantics: messages.waterLevelSemantics(messages.waterLevelLoading),
      retryable: false,
    );
  }
  // hasData=false：设备从未上报过水位，数值按 0 + 单位展示，状态行报「暂无数据」。
  return (
    volume: zeroVolume,
    percent: zeroPercent,
    progress: null,
    capacity: zeroCapacity,
    status: messages.waterLevelEmpty,
    temperature: zeroTemperature,
    temperatureShort: zeroTemperature,
    quality: zeroQuality,
    qualityShort: zeroQuality,
    semantics: messages.waterLevelSemantics(messages.waterLevelEmpty),
    retryable: false,
  );
}

class WaterDetailSummary extends ConsumerWidget {
  const WaterDetailSummary({super.key, this.license = ''});

  /// 设备物理标识（不是 deviceId）；为空时保持占位，不请求接口。
  final String license;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final view = waterLevelView(
      ref.watch(waterLevelStateProvider(license)),
      messages,
    );
    return SizedBox(
      key: const ValueKey('devices-detail-summary-water'),
      height: 118,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Align(
                alignment: Alignment.centerLeft,
                child: CircularDeviceGauge(
                  size: 92,
                  inset: 8,
                  // 接口不返回总容量，无法计算占比：只画轨道，不画进度弧。
                  progress: null,
                  progressColor: const Color(0xFF58A9BD),
                  trackColor: const Color(0xFFDEEAEc),
                  value: view.volume,
                  label: messages.waterLevelLabel,
                  valueColor: const Color(0xFF356B78),
                  valueSize: 20,
                  labelColor: const Color(0xFF7A9197),
                  labelSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _WaterQualityMetric(
                quality: view.quality,
                label: messages.waterLevelQualityLabel,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: DeviceDetailCardMetric(
                value: view.temperature,
                label: messages.waterLevelTemperatureLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterQualityMetric extends StatelessWidget {
  const _WaterQualityMetric({required this.quality, required this.label});

  /// 水质取值：真实百分比，未上报/未出结果时为占位符。
  final String quality;

  /// 指标名（水质）。
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('devices-detail-water-quality'),
      height: 76,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFEEF0F4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 27,
            height: 32,
            child: CustomPaint(painter: DeviceFilledWaterDropPainter()),
          ),
          const SizedBox(height: 3),
          Text(
            quality,
            maxLines: 1,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 饮水机设备设置二级页：设备名称、设备信息与解绑。
///
/// 与摄像机设置页相互独立，后续各设备的设置项可以各自扩展。
class WaterSettingsPage extends ConsumerStatefulWidget {
  const WaterSettingsPage({
    super.key,
    required this.device,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
    required this.onUnbindDevice,
  });

  final DeviceSummary? device;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;
  final Future<bool> Function(DeviceKind type) onUnbindDevice;

  @override
  ConsumerState<WaterSettingsPage> createState() => WaterSettingsPageState();
}

class WaterSettingsPageState extends ConsumerState<WaterSettingsPage> {
  bool _unbindVisible = false;
  bool _firmwareVisible = false;
  String? _firmwareVersionOverride;
  bool _nameEditorVisible = false;
  String? _nameError;
  late final TextEditingController _deviceNameController;
  late String _committedDeviceName;

  @override
  void initState() {
    super.initState();
    _committedDeviceName = widget.device?.name ?? DeviceKind.water.name;
    _deviceNameController = TextEditingController(text: _committedDeviceName);
  }

  @override
  void dispose() {
    _deviceNameController.dispose();
    super.dispose();
  }

  String get _deviceName => _committedDeviceName;

  void _openNameEditor() {
    _deviceNameController.text = _deviceName;
    setState(() {
      _nameEditorVisible = true;
      _nameError = null;
    });
  }

  void _saveName() {
    final messages = ref.read(deviceMessagesProvider);
    final next = _deviceNameController.text.trim();
    if (next.isEmpty) {
      setState(() => _nameError = messages.deviceNameRequiredNotice);
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库就地提示并留在编辑态。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 也会用同一套词表独立判定。
    if (shortNameContainsSensitive(next)) {
      setState(() => _nameError = messages.deviceNameSensitive);
      return;
    }
    final clipped = next.characters.take(10).toString();
    final changed = clipped != _committedDeviceName;
    _committedDeviceName = clipped;
    _deviceNameController.text = clipped;
    setState(() {
      _nameEditorVisible = false;
      _nameError = null;
    });
    widget.onNotice(
      changed
          ? messages.deviceNameUpdatedNotice
          : messages.deviceNameUnchangedNotice,
    );
  }

  Future<void> _copyInfo(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      widget.onNotice(ref.read(deviceMessagesProvider).infoCopiedNotice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    if (_firmwareVisible) {
      return _buildFirmwarePage();
    }
    final device = widget.device;
    return Stack(
      key: const ValueKey('water-settings-page'),
      children: [
        const Positioned.fill(child: PetAppBackground()),
        // 顶部统一使用标准 AppBar 作为标题栏：由 AppBar 自动预留状态栏安全区，
        // 内容滚动区位于标题栏之下，内容不穿过标题。
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeviceSettingsAppBar(
                key: const ValueKey('water-settings-header'),
                title: messages.settingsTitle,
                onBack: widget.onClose,
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('water-settings-scroll'),
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    8,
                    18,
                    36 + widget.safeBottom,
                  ),
                  children: [
                    DeviceSettingsOverviewCard(
                      imageAsset: PetAssets.deviceWater,
                      deviceName: _deviceName,
                      onlineStatus:
                          device?.onlineStatus ?? DeviceOnlineStatus.unknown,
                      onEditName: _openNameEditor,
                      onCopy: _copyInfo,
                      keyPrefix: 'water',
                      messages: messages,
                      infoRows: [
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceIdLabel,
                          value: _waterLicense(device),
                        ),
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceModelLabel,
                          value: _waterModel(device),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DeviceSettingsInfoRow(
                            label: messages.firmwareVersionLabel,
                            value: _waterFirmware(device),
                            messages: messages,
                            onTap: () =>
                                setState(() => _firmwareVisible = true),
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DeviceSettingsBottomActions(
                      messages: messages,
                      onUnbind: () => setState(() => _unbindVisible = true),
                      leave: device?.isOwner == false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_nameEditorVisible)
          Positioned.fill(
            child: DeviceNameEditor(
              keyPrefix: 'water',
              controller: _deviceNameController,
              error: _nameError,
              saving: false,
              messages: messages,
              onCancel: () => setState(() => _nameEditorVisible = false),
              onSave: _saveName,
            ),
          ),
        if (_unbindVisible)
          Positioned.fill(
            child: DeviceUnbindDialog(
              keyPrefix: 'water',
              deviceName: _deviceName,
              safeBottom: widget.safeBottom,
              leave: device?.isOwner == false,
              messages: messages,
              onCancel: () => setState(() => _unbindVisible = false),
              onConfirm: () async {
                final ok = await widget.onUnbindDevice(DeviceKind.water);
                if (!mounted) return false;
                if (ok) {
                  // 解绑 / 退出共享成功直接回设备层：设备从列表消失即确认，
                  // 不再把成功 toast 留到设备页（2026-12-03 用户口径）。
                  widget.onClose();
                }
                return ok;
              },
            ),
          ),
      ],
    );
  }

  Widget _buildFirmwarePage() {
    final device = widget.device;
    final firmwareVersion = device?.firmwareVersion;
    return FirmwareUpgradePage(
      currentVersion: (firmwareVersion == null || firmwareVersion.isEmpty)
          ? 'v2.4.1'
          : firmwareVersion,
      license: device?.license ?? '',
      onUpgradeSucceeded: _onFirmwareUpgraded,
      onBack: () => setState(() => _firmwareVisible = false),
    );
  }

  String _waterModel(DeviceSummary? device) =>
      device?.productModelOr('MQ-Water W1') ?? 'MQ-Water W1';

  String _waterFirmware(DeviceSummary? device) {
    final firmwareVersion = _firmwareVersionOverride ?? device?.firmwareVersion;
    return (firmwareVersion == null || firmwareVersion.isEmpty)
        ? ref.read(deviceMessagesProvider).firmwareFallbackVersion
        : firmwareVersion;
  }

  void _onFirmwareUpgraded(String version) {
    setState(() => _firmwareVersionOverride = version);
    ref
        .read(deviceListStateProvider.notifier)
        .updateFirmwareVersion(widget.device?.deviceId ?? '', version);
  }

  String _waterLicense(DeviceSummary? device) {
    final license = device?.license;
    return (license == null || license.isEmpty) ? 'MQ-2026-0718' : license;
  }
}

/// ---- 饮水机卡片组件（从设备列表页拆出） ----
///
/// 版式：背景照片里猫与饮水机在左侧约 1/3 处，其余是空白墙面，
/// 因此数据整体靠右排布（水位环 + 水质/水温/剩余水量 + 数据新鲜度），
/// 不压住画面主体；原写死的「今日饮水 320 ml」已移除。
class WaterDeviceOverview extends ConsumerWidget {
  const WaterDeviceOverview({
    super.key,
    required this.license,
    required this.onTap,
  });

  /// 设备物理标识（不是 deviceId）；为空时保持占位，不请求接口。
  final String license;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final view = waterLevelView(
      ref.watch(waterLevelStateProvider(license)),
      messages,
    );
    final content = Container(
      key: const ValueKey('devices-water-overview'),
      height: 150.59375,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(color: Color(0xFFFFFFFF)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 暖色居家场景背景（与摄像头卡片同一视觉语言）。
          // 数据面板整体落在照片右侧的空白墙面上，不再叠白色蒙版：
          // 直接展示原始照片（veil: 0），画面更通透，文字对比度仍足够。
          const DeviceOverviewBackdrop(
            asset: deviceWaterCardBackdrop,
            tintColors: [
              Color(0xFFEAF7F7),
              Color(0xFFFFFFFF),
              Color(0xFFE9F3EC),
            ],
            tintStops: [0, 0.55, 1],
            veil: 0,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DeviceOverviewDataPanel(
              gaugeBuilder: (ringSize) => CircularDeviceGauge(
                size: ringSize,
                inset: 8,
                // 按 1500 ml 标称容量折算的占比；无可用水量时只画轨道不画弧。
                progress: view.progress,
                progressColor: const Color(0xFF58A9BD),
                trackColor: const Color(0xFFDEEAEC),
                value: view.percent,
                label: messages.waterLevelLabel,
                valueColor: const Color(0xFF356B78),
                valueSize: 22,
                labelColor: const Color(0xFF7A9197),
                labelSize: 10,
              ),
              metrics: _WaterOverviewMetrics(view: view, messages: messages),
              // 数据新鲜度 / 加载中 / 无数据 / 失败重试引导：窄屏按需等比缩小，
              // 不改变原有字号取值，也不裁切文字。
              footnote: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  view.status,
                  maxLines: 1,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF8A7D76),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: view.semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // 失败态点击水位区域重试（不清空已有值）；其余状态点击进入设备详情。
        onTap: view.retryable
            ? () =>
                  ref.read(waterLevelStateProvider(license).notifier).refresh()
            : onTap,
        child: content,
      ),
    );
  }
}

/// 饮水机卡片右侧文字列：水质 / 水温 / 剩余水量折算基准。
class _WaterOverviewMetrics extends StatelessWidget {
  const _WaterOverviewMetrics({required this.view, required this.messages});

  final WaterLevelView view;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WaterMetricLine(
          icon: LucideIcons.droplet,
          label: messages.waterLevelQualityLabel,
          value: view.qualityShort,
          valueColor: const Color(0xFF5CA27F),
        ),
        const SizedBox(height: 5),
        _WaterMetricLine(
          icon: LucideIcons.thermometer,
          label: messages.waterLevelTemperatureLabel,
          value: view.temperatureShort,
          valueColor: const Color(0xFF356B78),
        ),
        const SizedBox(height: 6),
        // 「剩余水量 / 折算基准」：让百分比有据可查（同屏保留真实 ml）。
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            view.capacity,
            maxLines: 1,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF8A7D76),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// 水位面板里的一行指标：`<图标> 指标名 取值`（宽度不足时整行等比缩小）。
class _WaterMetricLine extends StatelessWidget {
  const _WaterMetricLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ComicIcon(icon, size: 13, color: valueColor),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF7C716B),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            maxLines: 1,
            textScaler: deviceTextScaler,
            style: TextStyle(
              color: valueColor,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}
