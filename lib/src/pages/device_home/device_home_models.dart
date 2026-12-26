import '../../device/device_models.dart';
import '../devices_common_types.dart';

/// 设备主页（v2「当前设备的产品主页」）消费的一台设备。
///
/// 真实列表里来自 [DeviceSummary]；预览态没有 device，但仍用类型、名称、在
/// 线状态组成同一套骨架，因此产品主页在两条路径下都能渲染。
final class DeviceHomeDevice {
  const DeviceHomeDevice({
    required this.id,
    required this.type,
    required this.displayName,
    required this.onlineStatus,
    this.device,
  });

  /// 稳定 id（真实设备 = deviceId；预览态 = 设备类型 id）。
  final String id;
  final DeviceKind type;
  final String displayName;
  final DeviceOnlineStatus onlineStatus;
  final DeviceSummary? device;

  String get license {
    final String value = device?.license?.trim() ?? '';
    return value.isEmpty ? '' : value;
  }

  String get firmwareVersion => device?.firmwareVersion.trim() ?? '';
  DateTime? get lastSeenAt => device?.lastSeenAt;
  int? get batteryPercent => device?.batteryPercent;
  String? get petId {
    final String value = device?.petId?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  bool get isOnline => onlineStatus == DeviceOnlineStatus.online;
  bool get isOwner => device?.isOwner ?? true;

  /// 是否具备摄像头：喂食器带摄像头也能看实时画面。
  bool get hasCamera => device?.cameraAbility ?? type == DeviceKind.camera;

  /// 产品舞台大图。第二代上市只改这里（v2 用 DeviceProduct 目录承载的同一个点）。
  String get heroAsset => switch (type) {
    DeviceKind.collar => 'assets/pet_app/device-hero-collar.png',
    DeviceKind.feeder => 'assets/pet_app/device-hero-feeder.jpg',
    DeviceKind.litter => 'assets/pet_app/device-hero-litter.jpg',
    DeviceKind.water => 'assets/pet_app/device-hero-water.jpg',
    DeviceKind.camera => 'assets/pet_app/device-hero-camera.jpg',
  };
}
