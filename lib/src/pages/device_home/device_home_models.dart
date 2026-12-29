import '../../device/device_models.dart';
import '../../theme/pet_tokens.dart';
import '../devices_common_types.dart';

/// 设备主页（v2「当前设备的产品主页」）消费的一台设备。
///
/// 真实列表里来自 [DeviceSummary]；预览态没有 device，但仍用类型、名称、在
/// 线状态组成同一套骨架，因此产品主页在两条路径下都能渲染。
final class DeviceHomeDevice {
  const DeviceHomeDevice({
    required this.id,
    required this.type,
    required this.onlineStatus,
    this.device,
  });

  /// 稳定 id（真实设备 = deviceId；预览态 = 设备类型 id）。
  final String id;
  final DeviceKind type;
  final DeviceOnlineStatus onlineStatus;
  final DeviceSummary? device;

  String get license {
    final String value = device?.license?.trim() ?? '';
    return value.isEmpty ? '' : value;
  }

  String get firmwareVersion => device?.firmwareVersion.trim() ?? '';

  /// 产品型号：沿用设备信息气泡的取值口径（`productId` 优先，其次 `modelCode`）。
  String get productModel => device?.productModelOr('') ?? '';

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

  /// 产品舞台大图：五款设备统一使用 [PetAssets] 里的透明底产品图。
  String get heroAsset => switch (type) {
    DeviceKind.collar => PetAssets.deviceCollar,
    DeviceKind.feeder => PetAssets.deviceFeeder,
    DeviceKind.litter => PetAssets.deviceLitter,
    DeviceKind.water => PetAssets.deviceWater,
    DeviceKind.camera => PetAssets.deviceCamera,
  };
}
