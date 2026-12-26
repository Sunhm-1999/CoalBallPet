import '../../l10n/generated/app_localizations.dart';
import '../devices_common_types.dart';

/// 产品线名称（品牌叙事用）：设备名由用户起，产品线由品牌定义。
String deviceProductName(AppLocalizations l10n, DeviceKind type) =>
    switch (type) {
      DeviceKind.collar => l10n.deviceProductCollar,
      DeviceKind.feeder => l10n.deviceProductFeeder,
      DeviceKind.water => l10n.deviceProductFountain,
      DeviceKind.litter => l10n.deviceProductLitter,
      DeviceKind.camera => l10n.deviceProductCamera,
    };

/// 设备名是否只是默认产品名的「智能 / 设备」变体（用于隐藏重复副标题）。
bool deviceIsDefaultProductName(String displayName, String productName) {
  String normalize(String value) =>
      value.replaceAll('智能', '').replaceAll('设备', '').trim();
  return normalize(displayName) == normalize(productName);
}
