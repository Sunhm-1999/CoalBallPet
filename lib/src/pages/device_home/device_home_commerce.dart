import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../device/device_messages.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../devices_common_types.dart';
import 'device_home_commerce_cards.dart';
import 'device_home_commerce_shared.dart';
import 'device_home_copy.dart';
import 'device_home_models.dart';
import 'device_home_sections.dart';

/// MOCK：设备主页的耗材位 / 推荐位。
///
/// 只用于评估商业化模块的视觉重量，数据全部写死；关闭方式：
/// `--dart-define=DEVICE_HOME_COMMERCE=false`。
/// 接真实接口时替换 [deviceCommerceMockFor] 与两张卡的数据源。
const bool kDeviceHomeCommerceMock = bool.fromEnvironment(
  'DEVICE_HOME_COMMERCE',
  defaultValue: true,
);

/// 设备主页底部的「耗材与服务」：一条耗材 + 一条推荐。
///
/// 位置在功能盘之后（设备设置是功能盘最后一格）：商业化内容不抢舞台，
/// 也不改变设置方块的位置。
class DeviceHomeCommerce extends StatelessWidget {
  const DeviceHomeCommerce({
    super.key,
    required this.device,
    required this.messages,
    required this.onTap,
  });

  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!kDeviceHomeCommerceMock) return const SizedBox.shrink();
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DeviceCommerceMock mock = deviceCommerceMockFor(
      l10n,
      device,
      messages,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DeviceHomeSectionLabel(text: l10n.deviceHomeCommerceTitle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
          child: Column(
            children: <Widget>[
              DeviceCommerceConsumableCard(mock: mock, onTap: onTap),
              const SizedBox(height: PetSpacing.s3),
              DeviceCommercePromoCard(mock: mock, onTap: onTap),
            ],
          ),
        ),
      ],
    );
  }
}

/// 端上的 mock 配置：五类设备各一条耗材 + 一条推荐。
///
/// 暂无接口、暂无商品库，数值与文案都是演示值；不要当真实库存使用。
DeviceCommerceMock deviceCommerceMockFor(
  AppLocalizations l10n,
  DeviceHomeDevice device,
  DeviceMessageCatalog messages,
) {
  final String productName = deviceProductName(messages, device.type);
  return switch (device.type) {
    DeviceKind.collar => DeviceCommerceMock(
      consumableName: l10n.deviceHomeCommerceConsumableCollar,
      consumableDetail: l10n.deviceHomeCommerceRemaining(40, 90),
      consumableRatio: 0.4,
      consumableCta: l10n.deviceHomeCommerceBuy,
      consumableIcon: LucideIcons.shield,
      promoTitle: l10n.deviceHomeCommerceNextGen(productName),
      promoDetail: l10n.deviceHomeCommerceCollarPromoDetail,
      promoAsset: device.heroAsset,
    ),
    DeviceKind.feeder => DeviceCommerceMock(
      consumableName: l10n.deviceHomeCommerceConsumableFeeder,
      consumableDetail: l10n.deviceHomeCommerceRemaining(18, 6),
      consumableRatio: 0.18,
      consumableCta: l10n.deviceHomeCommerceBuy,
      consumableIcon: LucideIcons.droplet,
      promoTitle: l10n.deviceHomeCommerceNextGen(productName),
      promoDetail: l10n.deviceHomeCommerceFeederPromoDetail,
      promoAsset: device.heroAsset,
    ),
    DeviceKind.water => DeviceCommerceMock(
      consumableName: l10n.deviceHomeCommerceConsumableWater,
      consumableDetail: l10n.deviceHomeCommerceRemaining(32, 14),
      consumableRatio: 0.32,
      consumableCta: l10n.deviceHomeCommerceBuy,
      consumableIcon: LucideIcons.funnel,
      promoTitle: l10n.deviceHomeCommerceWaterPromo,
      promoDetail: l10n.deviceHomeCommerceWaterPromoDetail,
      promoAsset: device.heroAsset,
    ),
    DeviceKind.litter => DeviceCommerceMock(
      consumableName: l10n.deviceHomeCommerceConsumableLitter,
      consumableDetail: l10n.deviceHomeCommerceRemaining(8, 3),
      consumableRatio: 0.08,
      consumableCta: l10n.deviceHomeCommerceBuy,
      consumableIcon: LucideIcons.wind,
      promoTitle: l10n.deviceHomeCommerceNextGen(productName),
      promoDetail: l10n.deviceHomeCommerceLitterPromoDetail,
      promoAsset: device.heroAsset,
    ),
    DeviceKind.camera => DeviceCommerceMock(
      consumableName: l10n.deviceHomeCommerceConsumableCamera,
      consumableDetail: l10n.deviceHomeCommerceRemainingDays(21),
      consumableRatio: 0.62,
      consumableCta: l10n.deviceHomeCommerceRenew,
      consumableIcon: LucideIcons.cloud,
      promoTitle: l10n.deviceHomeCommerceCameraPromo,
      promoDetail: l10n.deviceHomeCommerceCameraPromoDetail,
      promoAsset: device.heroAsset,
    ),
  };
}
