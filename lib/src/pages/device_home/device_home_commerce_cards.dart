import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import 'device_home_commerce_shared.dart';

/// 耗材行：图标 + 名称 + 剩余量 + 进度条 + 行动文案，整卡可点。
class DeviceCommerceConsumableCard extends StatelessWidget {
  const DeviceCommerceConsumableCard({
    super.key,
    required this.mock,
    required this.onTap,
  });

  final DeviceCommerceMock mock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color ink = _remainingInk(mock.consumableRatio);
    final Color bar = _remainingBar(mock.consumableRatio);
    return Semantics(
      button: true,
      label:
          '${mock.consumableName}，${mock.consumableDetail}，${mock.consumableCta}',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: PetCardDecoration.surface(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(PetSpacing.s3),
              child: Row(
                children: <Widget>[
                  _ConsumableIcon(icon: mock.consumableIcon),
                  const SizedBox(width: PetSpacing.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          mock.consumableName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                            color: PetColors.text,
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s1),
                        Text(
                          mock.consumableDetail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.medium,
                            color: ink,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: PetSpacing.s2),
                        DeviceCommerceRemainingBar(
                          value: mock.consumableRatio,
                          color: bar,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  DeviceCommerceCta(label: mock.consumableCta),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 推荐卡：产品图 + 标题 + 一句说明 + 「推荐」标签 + 行动文案，整卡可点。
class DeviceCommercePromoCard extends StatelessWidget {
  const DeviceCommercePromoCard({
    super.key,
    required this.mock,
    required this.onTap,
  });

  final DeviceCommerceMock mock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label:
          '${l10n.deviceHomeCommerceRecommend}，${mock.promoTitle}，'
          '${mock.promoDetail}，${l10n.deviceHomeCommerceView}',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: PetCardDecoration.surface(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(PetSpacing.s3),
              child: Row(
                children: <Widget>[
                  _PromoImage(asset: mock.promoAsset),
                  const SizedBox(width: PetSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                mock.promoTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: PetTextSize.label,
                                  height: PetTextHeight.single,
                                  fontWeight: PetTextWeight.heavy,
                                  color: PetColors.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: PetSpacing.s1),
                            _RecommendTag(
                              text: l10n.deviceHomeCommerceRecommend,
                            ),
                          ],
                        ),
                        const SizedBox(height: PetSpacing.s1),
                        Text(
                          mock.promoDetail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: PetTextSize.micro,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.medium,
                            color: PetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s2),
                  DeviceCommerceCta(label: l10n.deviceHomeCommerceView),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConsumableIcon extends StatelessWidget {
  const _ConsumableIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetSizes.controlSmall,
      height: PetSizes.controlSmall,
      decoration: BoxDecoration(
        color: PetColors.coralSoft,
        borderRadius: BorderRadius.circular(PetRadius.sm),
      ),
      child: Icon(icon, size: PetIconSize.small, color: PetColors.text),
    );
  }
}

class _PromoImage extends StatelessWidget {
  const _PromoImage({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetImageSize.avatarLarge,
      height: PetImageSize.avatarLarge,
      padding: const EdgeInsets.all(PetSpacing.s1),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: ExcludeSemantics(
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          errorBuilder:
              (BuildContext context, Object error, StackTrace? stackTrace) {
                return const Icon(
                  LucideIcons.package,
                  size: PetIconSize.small,
                  color: PetColors.textTertiary,
                );
              },
        ),
      ),
    );
  }
}

class _RecommendTag extends StatelessWidget {
  const _RecommendTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: PetColors.coralSoft,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
          color: PetColors.textSecondary,
        ),
      ),
    );
  }
}

Color _remainingInk(double ratio) {
  if (ratio <= 0.1) return PetColors.danger;
  if (ratio <= 0.2) return PetColors.warning;
  return PetColors.textSecondary;
}

Color _remainingBar(double ratio) {
  if (ratio <= 0.1) return PetColors.danger;
  if (ratio <= 0.2) return PetColors.warning;
  return PetColors.textTertiary;
}
