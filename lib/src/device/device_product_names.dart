import '../config/app_config.dart';
import 'device_models.dart';

/// 官方产品名（唯一来源）。
///
/// 设备不支持用户自定义名称，设备页标题、信息组、设置页、添加流程等所有
/// 展示统一从这里按设备类型取官方产品名。产品名不含品牌前缀与「智能」字样。
String deviceProductName(DeviceType type, AppLanguage language) {
  final ({String zh, String en}) names =
      _deviceProductNames[type] ?? _deviceProductNames[DeviceType.unknown]!;
  return language == AppLanguage.english ? names.en : names.zh;
}

const Map<DeviceType, ({String zh, String en})> _deviceProductNames = {
  DeviceType.feeder: (zh: 'NOVA 喂食器 Pro', en: 'NOVA Feeder Pro'),
  DeviceType.collar: (zh: 'NOVA 定位项圈 Pro', en: 'NOVA Collar Pro'),
  DeviceType.waterFountain: (zh: 'NOVA 饮水机 Pro', en: 'NOVA Fountain Pro'),
  DeviceType.litterBox: (zh: 'NOVA 猫砂盆 Pro', en: 'NOVA Litter Box Pro'),
  DeviceType.camera: (zh: 'NOVA 摄像头 Pro', en: 'NOVA Camera Pro'),
  DeviceType.unknown: (zh: 'NOVA 设备', en: 'NOVA Device'),
};

/// 绑定接口当前 `name` 契约上限 10 个字符；界面不展示后端返回的自定义名称，
/// 这里提交一个对应的紧凑官方名占位（不含「毛球」与「智能」）。
String deviceBindName(DeviceType type) => switch (type) {
  DeviceType.feeder => 'NOVA喂食器Pro',
  DeviceType.collar => 'NOVA项圈Pro',
  DeviceType.waterFountain => 'NOVA饮水机Pro',
  DeviceType.litterBox => 'NOVA猫砂盆Pro',
  DeviceType.camera => 'NOVA摄像头Pro',
  DeviceType.unknown => 'NOVA设备',
};
