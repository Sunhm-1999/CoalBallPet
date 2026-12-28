import '../../device/device_messages.dart';
import '../devices_common_types.dart';

/// 官方产品名：按设备类型从唯一字典取，不再使用用户自定义设备名。
String deviceProductName(DeviceMessageCatalog messages, DeviceKind type) =>
    messages.productNameFor(type.domainType);
