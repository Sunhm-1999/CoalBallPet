// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import '../activity/activity_map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../device/geofence_overlay_builder.dart';
import '../device/device_messages.dart';
import '../home/home_models.dart';
import '../widgets/pet_location_pin.dart';
import 'devices_common.dart';
import 'devices_collar_common.dart';
import 'devices_collar_detail_controller_notifier.dart';
import 'devices_collar_maps.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

/// ---- 项圈详情页组件（从共享层拆出，保持项圈代码独立成文件） ----
class CollarDetailMapCard extends ConsumerStatefulWidget {
  const CollarDetailMapCard({
    super.key,
    required this.petId,
    required this.license,
    required this.onTap,
    this.deviceId = '',
  });

  final String petId;
  final String license;
  final VoidCallback onTap;
  final String deviceId;

  @override
  ConsumerState<CollarDetailMapCard> createState() =>
      CollarDetailMapCardState();
}

class CollarDetailMapCardState extends ConsumerState<CollarDetailMapCard> {
  late final Object _scopeKey;
  bool _listening = false;

  List<HomePet> get _homePets => ref.read(homePetsProvider);

  CollarDetailTrackArgs get _args =>
      (petId: widget.petId, license: widget.license);

  (Object, CollarDetailTrackArgs) get _providerKey => (_scopeKey, _args);

  String? get _petAvatarUrl {
    final petId = widget.petId;
    if (petId.isEmpty) return null;
    for (final pet in _homePets) {
      if (pet.petId == petId) return pet.avatarUrl;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref
        .read(collarDetailTrackStateProvider(_providerKey).notifier)
        .initialize();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarDetailTrackStateProvider(_providerKey));
    final messages = ref.watch(deviceMessagesProvider);
    return Semantics(
      button: true,
      label: messages.collarMapDetailSemantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            key: const ValueKey('devices-collar-detail-map'),
            height: 500,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFE7ECE6),
              border: Border.all(color: const Color(0xFFE7DDD6)),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A4F4038),
                  offset: Offset(0, 12),
                  blurRadius: 28,
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                GeofenceOverlayBuilder(
                  deviceId: widget.deviceId,
                  builder: (context, polygons, circles, markers) {
                    return ActivityMapView(
                      loading: state.loading && state.track == null,
                      track: state.track,
                      failure: state.failure,
                      onRetry: () => ref
                          .read(
                            collarDetailTrackStateProvider(
                              _providerKey,
                            ).notifier,
                          )
                          .loadTrack(),
                      interactive: false,
                      // 与运动轨迹页一致：不展示手机定位点；无轨迹数据时
                      // 默认视野使用手机当前位置（zoom 17），手机定位不可用时
                      // 退到 [collarAmapFallbackCamera] 的城市级视野，不出现世界地图。
                      requestPhoneLocation: true,
                      showPhoneLocation: false,
                      emptyPhoneZoom: 17,
                      emptyFallbackCamera: collarAmapFallbackCamera,
                      onMapTap: (_) => widget.onTap(),
                      polygons: polygons,
                      circles: circles,
                    );
                  },
                ),
                Align(
                  alignment: const Alignment(0.36, -0.1),
                  child: PetLocationPin(size: 32, avatarUrl: _petAvatarUrl),
                ),
                Align(
                  alignment: const Alignment(0, 0.04),
                  child: _CollarMapEnterLabel(messages: messages),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CollarMapEnterLabel extends StatelessWidget {
  const _CollarMapEnterLabel({
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xB8FFFCF9),
        border: Border.all(color: const Color(0xADFFFFFF)),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x143E312B),
            offset: Offset(0, 3),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            messages.collarMapEnterLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xD15B4D46),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(width: 5),
          const SizedBox.square(
            dimension: 6,
            child: CustomPaint(painter: DeviceTinyChevronPainter()),
          ),
        ],
      ),
    );
  }
}

class CollarActivityCard extends ConsumerStatefulWidget {
  const CollarActivityCard({
    super.key,
    required this.petId,
    required this.license,
  });

  final String petId;
  final String license;

  @override
  ConsumerState<CollarActivityCard> createState() => CollarActivityCardState();
}

class CollarActivityCardState extends ConsumerState<CollarActivityCard> {
  late final Object _scopeKey;
  bool _listening = false;

  CollarActivityStatsArgs get _args =>
      (petId: widget.petId, license: widget.license);

  (Object, CollarActivityStatsArgs) get _providerKey => (_scopeKey, _args);

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref
        .read(collarActivityStatsStateProvider(_providerKey).notifier)
        .initialize();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarActivityStatsStateProvider(_providerKey));
    final messages = ref.watch(deviceMessagesProvider);
    final stats = state.stats;
    final loading = state.loading && stats == null;
    final duration = stats?.durationMin;
    final distance = stats?.distanceKm;
    final subtitle = loading
        ? messages.collarActivitySyncing
        : stats == null
        ? messages.collarActivityUnavailable
        : messages.collarActivitySyncedAt(_clockTime(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        key: const ValueKey('devices-collar-activity-card'),
        height: 134.5,
        padding: const EdgeInsets.all(16),
        decoration: collarCardDecoration,
        child: Column(
          children: [
            SizedBox(
              height: 27,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    messages.collarTodayActivityTitle,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.body,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 63.5,
              child: Row(
                children: [
                  Expanded(
                    child: _CollarSecondaryMetric(
                      label: messages.collarDurationLabel,
                      value: duration == null
                          ? messages.collarDurationMinutes(0)
                          : _durationText(duration, messages),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CollarSecondaryMetric(
                      label: messages.collarDistanceLabel,
                      value: distance == null
                          ? '0.0 km'
                          : '${distance.toStringAsFixed(1)} km',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _durationChangeText(int change, DeviceMessageCatalog messages) {
    if (change > 0) return messages.collarDurationMoreThanYesterday(change);
    if (change < 0) {
      return messages.collarDurationLessThanYesterday(change.abs());
    }
    return messages.collarDurationSameAsYesterday;
  }

  String _durationText(int minutes, DeviceMessageCatalog messages) {
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    if (hours == 0) return messages.collarDurationMinutes(remainingMinutes);
    if (remainingMinutes == 0) return messages.collarDurationHours(hours);
    return messages.collarDurationHoursMinutes(hours, remainingMinutes);
  }

  String _clockTime(DateTime value) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }
}

class _CollarSecondaryMetric extends StatelessWidget {
  const _CollarSecondaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFEEE4DE)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 3.5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class CollarMapPreview extends ConsumerStatefulWidget {
  const CollarMapPreview({
    super.key,
    required this.deviceId,
    required this.license,
    required this.petId,
    required this.onOpenDetail,
  });

  final String deviceId;
  final String license;
  final String petId;
  final VoidCallback onOpenDetail;

  @override
  ConsumerState<CollarMapPreview> createState() => CollarMapPreviewState();
}

class CollarMapPreviewState extends ConsumerState<CollarMapPreview> {
  late final Object _scopeKey;

  List<HomePet> get _homePets => ref.read(homePetsProvider);

  CollarMapPreviewArgs get _args =>
      (deviceId: widget.deviceId, license: widget.license, petId: widget.petId);

  (Object, CollarMapPreviewArgs) get _providerKey => (_scopeKey, _args);

  String? get _petAvatarUrl {
    final petId = widget.petId;
    if (petId.isEmpty) return null;
    for (final pet in _homePets) {
      if (pet.petId == petId) return pet.avatarUrl;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _scopeKey = Object();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collarMapPreviewStateProvider(_providerKey));
    // 按当前 provider 实例幂等启动加载：family key 变化会让 Riverpod 换用新的
    // notifier 实例，若只在 didChangeDependencies 里启动一次，新实例就再也拿不到
    // 初始化，卡片会永久停在「地图加载中…」。
    ref
        .read(collarMapPreviewStateProvider(_providerKey).notifier)
        .initialize(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    if (state.loading ||
        state.fenceLoading ||
        (ref.watch(mapEnabledProvider) &&
            collarShouldUseAmap &&
            !state.pinIconResolved)) {
      // 加载占位同样可点：地图还在拉数据时点卡片也能进项圈设备页，不白等。
      return GestureDetector(
        key: const ValueKey('devices-live-collar'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onOpenDetail,
        child: CollarCardMapLoading(
          messages: ref.watch(deviceMessagesProvider),
        ),
      );
    }
    return CollarCardPositionMap(
      key: const ValueKey('collar-card-position-map'),
      position: state.position,
      polygons: state.polygons,
      circles: state.circles,
      petAvatarUrl: _petAvatarUrl,
      pinIconBytes: state.pinIconBytes,
      onMapTap: widget.onOpenDetail,
    );
  }
}
