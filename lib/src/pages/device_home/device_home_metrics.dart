import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/app_providers.dart';
import '../../device/device_messages.dart';
import '../../device/device_models.dart';
import '../../device/device_temperature_models.dart';
import '../../device/feeding_record_models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../devices_common_types.dart';
import '../devices_collar_temperature_controller_notifier.dart';
import '../devices_feeder_storage_controller_notifier.dart';
import '../devices_feeding_summary_controller_notifier.dart';
import '../devices_water_level_controller_notifier.dart';
import 'device_home_metric_band.dart';
import 'device_home_models.dart';

/// 设备主页「今日三条」：只放今天会看的数，没有就显示「—」。
class DeviceHomeMetrics extends StatelessWidget {
  const DeviceHomeMetrics({super.key, required this.device});

  final DeviceHomeDevice device;

  @override
  Widget build(BuildContext context) {
    return switch (device.type) {
      DeviceKind.collar => _CollarMetrics(device: device),
      DeviceKind.feeder => _FeederMetrics(device: device),
      DeviceKind.water => _WaterMetrics(device: device),
      _ => const SizedBox.shrink(),
    };
  }
}

class _CollarMetrics extends ConsumerStatefulWidget {
  const _CollarMetrics({required this.device});

  final DeviceHomeDevice device;

  @override
  ConsumerState<_CollarMetrics> createState() => _CollarMetricsState();
}

class _CollarMetricsState extends ConsumerState<_CollarMetrics> {
  @override
  void initState() {
    super.initState();
    if (widget.device.license.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(
              collarTemperatureStateProvider(widget.device.license).notifier,
            )
            .load(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final CollarTemperatureState state = ref.watch(
      collarTemperatureStateProvider(widget.device.license),
    );
    final CollarTemperature? reading = state.temperature;
    final double? celsius = reading != null && reading.hasData
        ? reading.celsius
        : null;
    return DeviceHomeMetricBand(
      cells: <DeviceHomeMetricData>[
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricTemperature,
          value: celsius == null ? '—' : celsius.toStringAsFixed(1),
          unit: celsius == null ? null : '℃',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricFirmware,
          value: widget.device.firmwareVersion.isEmpty
              ? '—'
              : 'v${widget.device.firmwareVersion}',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricLastReport,
          value: _reportedAt(messages, widget.device.lastSeenAt),
        ),
      ],
    );
  }
}

class _FeederMetrics extends ConsumerStatefulWidget {
  const _FeederMetrics({required this.device});

  final DeviceHomeDevice device;

  @override
  ConsumerState<_FeederMetrics> createState() => _FeederMetricsState();
}

class _FeederMetricsState extends ConsumerState<_FeederMetrics> {
  String get _license => widget.device.license;

  @override
  void initState() {
    super.initState();
    if (_license.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(feederStorageStateProvider(_license).notifier).load());
      unawaited(
        ref.read(feedingSummaryStateProvider(_license).notifier).load(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FeederStorageState storage = ref.watch(
      feederStorageStateProvider(_license),
    );
    final FeedingSummaryState summary = ref.watch(
      feedingSummaryStateProvider(_license),
    );
    final FeederStorage? feederStorage = storage.storage;
    final int? stock = feederStorage?.remainingPercent;
    final FeedingRecordSummary? feedingSummary = summary.summary;
    final double? grams = feedingSummary?.todayWeightGrams;
    final int? times = feedingSummary?.todayCount;
    return DeviceHomeMetricBand(
      cells: <DeviceHomeMetricData>[
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricFeedStock,
          value: stock?.toString() ?? '—',
          unit: stock == null ? null : '%',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricFedToday,
          value: grams == null ? '—' : grams.round().toString(),
          unit: grams == null ? null : 'g',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricFeedTimes,
          value: times?.toString() ?? '—',
          unit: times == null ? null : l10n.deviceHomeUnitTimes,
        ),
      ],
    );
  }
}

class _WaterMetrics extends ConsumerStatefulWidget {
  const _WaterMetrics({required this.device});

  final DeviceHomeDevice device;

  @override
  ConsumerState<_WaterMetrics> createState() => _WaterMetricsState();
}

class _WaterMetricsState extends ConsumerState<_WaterMetrics> {
  String get _license => widget.device.license;

  @override
  void initState() {
    super.initState();
    if (_license.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(waterLevelStateProvider(_license).notifier).load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WaterLevelState state = ref.watch(waterLevelStateProvider(_license));
    final WaterLevel? level = state.waterLevel;
    final bool hasData = level?.hasData ?? false;
    final int? percent = hasData ? level!.volumePercent : null;
    return DeviceHomeMetricBand(
      cells: <DeviceHomeMetricData>[
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricWater,
          value: percent?.toString() ?? '—',
          unit: percent == null ? null : '%',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricWaterTemp,
          value: hasData && level!.hasWaterTemperature
              ? level.waterTemperatureCelsius.toString()
              : '—',
          unit: hasData && level!.hasWaterTemperature ? '℃' : null,
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricWaterQuality,
          value: hasData && level!.hasQuality
              ? level.qualityPercent.toString()
              : '—',
          unit: hasData && level!.hasQuality ? '%' : null,
        ),
      ],
    );
  }
}

/// 摄像头 / 猫砂盆的紧凑设备状态带：在线、固件、最近上报，缺数据「—」。
class DeviceHomeStatusBand extends ConsumerWidget {
  const DeviceHomeStatusBand({super.key, required this.device});

  final DeviceHomeDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceMessageCatalog messages = ref.watch(deviceMessagesProvider);
    final String firmware = device.firmwareVersion;
    return DeviceHomeMetricBand(
      cells: <DeviceHomeMetricData>[
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricStatus,
          value: messages.onlineStatus(device.onlineStatus),
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricFirmware,
          value: firmware.isEmpty ? '—' : 'v$firmware',
        ),
        DeviceHomeMetricData(
          label: l10n.deviceHomeMetricLastReport,
          value: _reportedAt(messages, device.lastSeenAt),
        ),
      ],
    );
  }
}

String _reportedAt(DeviceMessageCatalog messages, DateTime? seenAt) {
  if (seenAt == null) return '—';
  return messages.relativeReportedAt(DateTime.now(), seenAt);
}
