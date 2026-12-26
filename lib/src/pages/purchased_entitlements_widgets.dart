// 「已购权益」页的视觉组件（2026-11-19 方案 A「暖阳权益卡」）。
//
// 页面只负责数据整形与路由；这里的组件只读展示、不碰 Provider、不记账：
//   * 顶部凭证卡：几项生效 / 已购单件 / 云回看剩余天数 + 三枚状态小胶囊；
//   * 云回看：单台设备时是一条「大倒计时」卡，多台设备时补紧凑行，不丢任何一台；
//   * 小屋 / 设备：并排收纳在一张双行卡里；
//
// 所有色值 / 字号 / 圆角 / 间距 / 落影都来自 [PurchasedEntitlementsStyle]（AGENTS §51）。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../commerce/pet_commerce_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_sticker_icon.dart';

/// 白卡外壳：与「我的」其它卡同一套暖白 + 发丝边 + 两级暖影。
class PurchasedCardSurface extends StatelessWidget {
  const PurchasedCardSurface({
    required this.child,
    this.padding = PurchasedEntitlementsStyle.cardPadding,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: PurchasedEntitlementsStyle.cardFill,
        borderRadius: BorderRadius.circular(
          PurchasedEntitlementsStyle.cardRadius,
        ),
        border: Border.all(
          color: PurchasedEntitlementsStyle.cardBorder,
          width: PurchasedEntitlementsStyle.cardBorderWidth,
        ),
        boxShadow: PurchasedEntitlementsStyle.cardShadow,
      ),
      child: child,
    );
  }
}

/// 顶部「权益凭证」卡：大数字 + 状态胶囊 + 3D 权益徽章。
///
/// [subtitle] 由页面拼好（已购单件 / 云回看剩余天数），这里不复制任何业务口径。
class PurchasedEntitlementsHero extends StatelessWidget {
  const PurchasedEntitlementsHero({
    required this.messages,
    required this.activeCount,
    required this.subtitle,
    required this.chips,
    super.key,
  });

  final PetCommerceMessageCatalog messages;
  final int activeCount;
  final String subtitle;
  final List<PurchasedHeroChipData> chips;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          PurchasedEntitlementsStyle.heroRadius,
        ),
        boxShadow: PurchasedEntitlementsStyle.heroShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          PurchasedEntitlementsStyle.heroRadius,
        ),
        child: Stack(
          children: <Widget>[
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: PurchasedEntitlementsStyle.heroGradient,
                ),
              ),
            ),
            const Positioned(
              right: PurchasedEntitlementsStyle.heroGlowRight,
              top: PurchasedEntitlementsStyle.heroGlowTop,
              width: PurchasedEntitlementsStyle.heroGlowSize,
              height: PurchasedEntitlementsStyle.heroGlowSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: PurchasedEntitlementsStyle.heroGlowGradient,
                ),
              ),
            ),
            Positioned(
              left: PurchasedEntitlementsStyle.heroRingLeft,
              bottom: PurchasedEntitlementsStyle.heroRingBottom,
              width: PurchasedEntitlementsStyle.heroRingSize,
              height: PurchasedEntitlementsStyle.heroRingSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PurchasedEntitlementsStyle.heroRingInk,
                    width: PurchasedEntitlementsStyle.heroRingWidth,
                  ),
                ),
              ),
            ),
            Padding(
              padding: PurchasedEntitlementsStyle.heroPadding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: PurchasedEntitlementsStyle.heroLogoSize,
                              height: PurchasedEntitlementsStyle.heroLogoSize,
                              padding: const EdgeInsets.all(
                                PurchasedEntitlementsStyle.heroLogoPadding,
                              ),
                              decoration: BoxDecoration(
                                color: PetColors.surface,
                                borderRadius: BorderRadius.circular(
                                  PurchasedEntitlementsStyle
                                      .heroLogoOuterRadius,
                                ),
                                border: Border.all(
                                  color:
                                      PurchasedEntitlementsStyle.heroLogoBorder,
                                ),
                                boxShadow:
                                    PurchasedEntitlementsStyle.heroLogoShadow,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  PurchasedEntitlementsStyle
                                      .heroLogoInnerRadius,
                                ),
                                child: const PetStickerIcon(
                                  PetAssets.appIcon,
                                  size: PurchasedEntitlementsStyle
                                      .heroLogoInnerSize,
                                ),
                              ),
                            ),
                            const SizedBox(width: PetSpacing.s1),
                            Flexible(
                              child: Text(
                                messages.purchasedHeroEyebrow,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: PetType.fixedTextScaler,
                                style:
                                    PurchasedEntitlementsStyle.heroEyebrowStyle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: PurchasedEntitlementsStyle.heroEyebrowToCount,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              '$activeCount',
                              textScaler: PetType.fixedTextScaler,
                              style: PurchasedEntitlementsStyle.heroCountStyle,
                            ),
                            const SizedBox(
                              width:
                                  PurchasedEntitlementsStyle.heroNumberToUnit,
                            ),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  bottom: PurchasedEntitlementsStyle
                                      .heroUnitBottomInset,
                                ),
                                child: Text(
                                  messages.purchasedActiveEntitlementsUnit(
                                    activeCount,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: PetType.fixedTextScaler,
                                  style:
                                      PurchasedEntitlementsStyle.heroUnitStyle,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(
                          height: PurchasedEntitlementsStyle.heroCountToSub,
                        ),
                        Text(
                          subtitle,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: PurchasedEntitlementsStyle.heroSubStyle,
                        ),
                        if (chips.isNotEmpty) ...<Widget>[
                          const SizedBox(
                            height: PurchasedEntitlementsStyle.heroSubToChips,
                          ),
                          Wrap(
                            spacing: PurchasedEntitlementsStyle.heroChipGap,
                            runSpacing:
                                PurchasedEntitlementsStyle.heroChipRunGap,
                            children: <Widget>[
                              for (final chip in chips)
                                _HeroChip(
                                  label: chip.label,
                                  active: chip.active,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s1),
                  const _HeroArt(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部凭证卡的一枚小胶囊。
@immutable
final class PurchasedHeroChipData {
  const PurchasedHeroChipData({required this.label, required this.active});

  final String label;
  final bool active;
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final style = PurchasedEntitlementsStyle.heroChipStyle.copyWith(
      color: active
          ? PurchasedEntitlementsStyle.heroChipActiveInk
          : PurchasedEntitlementsStyle.heroChipInk,
    );
    return Container(
      height: PurchasedEntitlementsStyle.heroChipHeight,
      padding: PurchasedEntitlementsStyle.heroChipPadding,
      decoration: BoxDecoration(
        color: active
            ? PurchasedEntitlementsStyle.heroChipActiveFill
            : PurchasedEntitlementsStyle.heroChipFill,
        borderRadius: BorderRadius.circular(
          PurchasedEntitlementsStyle.heroChipRadius,
        ),
        border: Border.all(
          color: active
              ? PurchasedEntitlementsStyle.heroChipActiveFill
              : PurchasedEntitlementsStyle.heroChipBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: PurchasedEntitlementsStyle.heroChipDotSize,
            height: PurchasedEntitlementsStyle.heroChipDotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? PetColors.coral
                  : PurchasedEntitlementsStyle.heroChipInk,
            ),
          ),
          const SizedBox(width: PurchasedEntitlementsStyle.heroChipDotGap),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroArt extends StatelessWidget {
  const _HeroArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PurchasedEntitlementsStyle.heroArtWidth,
      height: PurchasedEntitlementsStyle.heroArtHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          const Positioned(
            top: PurchasedEntitlementsStyle.heroSparkOneTop,
            left: PurchasedEntitlementsStyle.heroSparkOneLeft,
            child: Icon(
              LucideIcons.sparkles,
              size: PurchasedEntitlementsStyle.heroSparkOneSize,
              color: PurchasedEntitlementsStyle.heroSpark,
            ),
          ),
          const Positioned(
            top: PurchasedEntitlementsStyle.heroSparkTwoTop,
            right: PurchasedEntitlementsStyle.heroSparkTwoRight,
            child: Icon(
              LucideIcons.sparkles,
              size: PurchasedEntitlementsStyle.heroSparkTwoSize,
              color: PurchasedEntitlementsStyle.heroSpark,
            ),
          ),
          const Positioned(
            left: PurchasedEntitlementsStyle.heroSparkThreeLeft,
            bottom: PurchasedEntitlementsStyle.heroSparkThreeBottom,
            child: Icon(
              LucideIcons.sparkles,
              size: PurchasedEntitlementsStyle.heroSparkThreeSize,
              color: PurchasedEntitlementsStyle.heroSpark,
            ),
          ),
          const Positioned(
            top: 0,
            right: 0,
            child: PetStickerIcon(
              PetAssets.profileMenuPurchases,
              size: PurchasedEntitlementsStyle.heroBadgeSize,
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              width: PurchasedEntitlementsStyle.heroCloudTileSize,
              height: PurchasedEntitlementsStyle.heroCloudTileSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: PurchasedEntitlementsStyle.heroCloudTileGradient,
                borderRadius: BorderRadius.circular(
                  PurchasedEntitlementsStyle.heroCloudTileRadius,
                ),
                border: Border.all(
                  color: PurchasedEntitlementsStyle.heroCloudTileBorder,
                ),
                boxShadow: PurchasedEntitlementsStyle.heroCloudTileShadow,
              ),
              child: const PetStickerIcon(
                PetAssets.membershipBenefitCloudIcon,
                size: PurchasedEntitlementsStyle.heroCloudIconSize,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 分区标题行：只保留「我的权益」。
///
/// 2026-11-19 用户口径：段头右侧的「以服务端台账为准」整行撤掉，不再重复解释数据来源。
class PurchasedSectionHeader extends StatelessWidget {
  const PurchasedSectionHeader({required this.messages, super.key});

  final PetCommerceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Text(
      messages.purchasedSectionTitle,
      textScaler: PetType.fixedTextScaler,
      style: PurchasedEntitlementsStyle.sectionTitleStyle,
    );
  }
}

/// 云回看的一台设备（页面把服务端毫秒 / 日期格式化成展示值后传进来）。
@immutable
final class PurchasedCloudEntry {
  const PurchasedCloudEntry({
    required this.deviceName,
    required this.playbackDays,
    this.expiresLabel,
    this.remainingDays,
  });

  final String deviceName;
  final int playbackDays;
  final String? expiresLabel;
  final int? remainingDays;
}

/// 云回看卡：单台设备是「图标 + 大倒计时」，多台设备补紧凑行。
///
class PurchasedCloudCard extends StatelessWidget {
  const PurchasedCloudCard({
    required this.entries,
    required this.messages,
    super.key,
  });

  final List<PurchasedCloudEntry> entries;
  final PetCommerceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final display = <_ExpiryEntry>[
      for (final entry in entries)
        _ExpiryEntry(
          name: messages.purchasedCloudDeviceSummary(
            entry.deviceName,
            entry.playbackDays,
          ),
          subtitle: messages.purchasedCloudDeviceSummary(
            entry.deviceName,
            entry.playbackDays,
          ),
          expiresLabel: entry.expiresLabel,
          remainingDays: entry.remainingDays,
        ),
    ];
    return _ExpiryEntitlementCard(
      messages: messages,
      asset: PetAssets.registrationGiftCloudPlaybackIcon,
      title: messages.purchasedCloudSection,
      activeLabel: messages.purchasedCloudActive,
      lockedLabel: messages.purchasedCloudLocked,
      gradient: PurchasedEntitlementsStyle.cloudTileGradient,
      border: PurchasedEntitlementsStyle.cloudTileBorder,
      entries: display,
    );
  }
}

@immutable
final class _ExpiryEntry {
  const _ExpiryEntry({
    required this.name,
    required this.subtitle,
    this.expiresLabel,
    this.remainingDays,
  });

  /// 多设备时紧凑行使用的名字（云端已把设备名 + 套餐天数拼好）。
  final String name;

  /// 主行副标题（云端是设备名 + 套餐天数）。
  final String subtitle;
  final String? expiresLabel;
  final int? remainingDays;
}

/// 一张「按条目到期」的权益卡：主行 + 可选的紧凑行，空集合时是未开通态。
class _ExpiryEntitlementCard extends StatelessWidget {
  const _ExpiryEntitlementCard({
    required this.messages,
    required this.asset,
    required this.title,
    required this.activeLabel,
    required this.lockedLabel,
    required this.gradient,
    required this.border,
    required this.entries,
  });

  final PetCommerceMessageCatalog messages;
  final String asset;
  final String title;
  final String activeLabel;
  final String lockedLabel;
  final Gradient gradient;
  final Color border;
  final List<_ExpiryEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return PurchasedCardSurface(
        child: _LockedEntitlementRow(
          asset: asset,
          title: title,
          lockedLabel: lockedLabel,
          gradient: gradient,
          border: border,
        ),
      );
    }
    return PurchasedCardSurface(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          Padding(
            padding: PurchasedEntitlementsStyle.cardPadding,
            child: _ExpiryPrimaryRow(
              entry: entries.first,
              messages: messages,
              asset: asset,
              title: title,
              activeLabel: activeLabel,
              gradient: gradient,
              border: border,
            ),
          ),
          for (final entry in entries.skip(1)) ...<Widget>[
            const Divider(
              height: PurchasedEntitlementsStyle.dividerThickness,
              thickness: PurchasedEntitlementsStyle.dividerThickness,
              color: PurchasedEntitlementsStyle.divider,
              indent: PetSpacing.s4,
            ),
            _ExpirySecondaryRow(entry: entry, messages: messages),
          ],
        ],
      ),
    );
  }
}

class _LockedEntitlementRow extends StatelessWidget {
  const _LockedEntitlementRow({
    required this.asset,
    required this.title,
    required this.lockedLabel,
    required this.gradient,
    required this.border,
  });

  final String asset;
  final String title;
  final String lockedLabel;
  final Gradient gradient;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _StickerTile(
          asset: asset,
          size: PurchasedEntitlementsStyle.cloudIconTileSize,
          iconSize: PurchasedEntitlementsStyle.cloudIconSize,
          radius: PurchasedEntitlementsStyle.cloudIconTileRadius,
          gradient: gradient,
          border: border,
        ),
        const SizedBox(width: PurchasedEntitlementsStyle.iconToInfoGap),
        Expanded(
          child: Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: PurchasedEntitlementsStyle.cardTitleStyle,
                ),
              ),
              const SizedBox(width: PetSpacing.s1),
              _StatusChip(label: lockedLabel, tone: _StatusTone.off),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExpiryPrimaryRow extends StatelessWidget {
  const _ExpiryPrimaryRow({
    required this.entry,
    required this.messages,
    required this.asset,
    required this.title,
    required this.activeLabel,
    required this.gradient,
    required this.border,
  });

  final _ExpiryEntry entry;
  final PetCommerceMessageCatalog messages;
  final String asset;
  final String title;
  final String activeLabel;
  final Gradient gradient;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final expiry = entry.expiresLabel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _StickerTile(
          asset: asset,
          size: PurchasedEntitlementsStyle.cloudIconTileSize,
          iconSize: PurchasedEntitlementsStyle.cloudIconSize,
          radius: PurchasedEntitlementsStyle.cloudIconTileRadius,
          gradient: gradient,
          border: border,
        ),
        const SizedBox(width: PurchasedEntitlementsStyle.iconToInfoGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: PurchasedEntitlementsStyle.cardTitleStyle,
                    ),
                  ),
                  const SizedBox(width: PetSpacing.s1),
                  _StatusChip(label: activeLabel, tone: _StatusTone.on),
                ],
              ),
              const SizedBox(height: PurchasedEntitlementsStyle.titleToSubGap),
              Text(
                entry.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: PurchasedEntitlementsStyle.cardSubStyle,
              ),
            ],
          ),
        ),
        if (entry.remainingDays != null || expiry != null) ...<Widget>[
          const SizedBox(width: PurchasedEntitlementsStyle.cloudRightGap),
          Container(
            width: PurchasedEntitlementsStyle.dividerThickness,
            height: PurchasedEntitlementsStyle.cloudDividerHeight,
            color: PurchasedEntitlementsStyle.divider,
          ),
          const SizedBox(width: PurchasedEntitlementsStyle.cloudRightPadding),
          _ExpiryCountdown(
            remainingDays: entry.remainingDays,
            expiresLabel: expiry,
            messages: messages,
          ),
        ],
      ],
    );
  }
}

class _ExpirySecondaryRow extends StatelessWidget {
  const _ExpirySecondaryRow({required this.entry, required this.messages});

  final _ExpiryEntry entry;
  final PetCommerceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final expiry = entry.expiresLabel;
    return Padding(
      padding: PurchasedEntitlementsStyle.secondaryCloudPadding,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: PurchasedEntitlementsStyle.smallTitleStyle,
                ),
                if (expiry != null) ...<Widget>[
                  const SizedBox(
                    height: PurchasedEntitlementsStyle.titleToSubGap,
                  ),
                  Text(
                    expiry,
                    textScaler: PetType.fixedTextScaler,
                    style: PurchasedEntitlementsStyle.expiryStyle,
                  ),
                ],
              ],
            ),
          ),
          if (entry.remainingDays != null) ...<Widget>[
            const SizedBox(width: PurchasedEntitlementsStyle.secondaryCloudGap),
            Text(
              messages.purchasedDaysLeft(entry.remainingDays!),
              textScaler: PetType.fixedTextScaler,
              style: PurchasedEntitlementsStyle.compactDaysStyle,
            ),
          ],
        ],
      ),
    );
  }
}

class _ExpiryCountdown extends StatelessWidget {
  const _ExpiryCountdown({
    required this.remainingDays,
    required this.expiresLabel,
    required this.messages,
  });

  final int? remainingDays;
  final String? expiresLabel;
  final PetCommerceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final days = remainingDays;
    final expiry = expiresLabel;
    if (days != null && days > 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '$days',
                textScaler: PetType.fixedTextScaler,
                style: PurchasedEntitlementsStyle.daysNumberStyle,
              ),
              const SizedBox(
                width: PurchasedEntitlementsStyle.daysNumberToUnitGap,
              ),
              Text(
                messages.purchasedDaysLeftUnit,
                textScaler: PetType.fixedTextScaler,
                style: PurchasedEntitlementsStyle.daysUnitStyle,
              ),
            ],
          ),
          if (expiry != null) ...<Widget>[
            const SizedBox(height: PurchasedEntitlementsStyle.daysToExpiryGap),
            Semantics(
              label: messages.purchasedExpiresOn(expiry),
              child: ExcludeSemantics(
                child: Text(
                  expiry,
                  maxLines: 1,
                  textScaler: PetType.fixedTextScaler,
                  style: PurchasedEntitlementsStyle.expiryStyle,
                ),
              ),
            ),
          ],
        ],
      );
    }

    if (days != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            messages.purchasedDaysLeft(days),
            textScaler: PetType.fixedTextScaler,
            style: PurchasedEntitlementsStyle.compactDaysStyle,
          ),
          if (expiry != null) ...<Widget>[
            const SizedBox(height: PurchasedEntitlementsStyle.daysToExpiryGap),
            Semantics(
              label: messages.purchasedExpiresOn(expiry),
              child: ExcludeSemantics(
                child: Text(
                  expiry,
                  maxLines: 1,
                  textScaler: PetType.fixedTextScaler,
                  style: PurchasedEntitlementsStyle.expiryStyle,
                ),
              ),
            ),
          ],
        ],
      );
    }

    if (expiry != null) {
      return Semantics(
        label: messages.purchasedExpiresOn(expiry),
        child: ExcludeSemantics(
          child: Text(
            expiry,
            textScaler: PetType.fixedTextScaler,
            style: PurchasedEntitlementsStyle.expiryStyle,
          ),
        ),
      );
    }
    return Text(
      messages.purchasedCloudActive,
      textScaler: PetType.fixedTextScaler,
      style: PurchasedEntitlementsStyle.compactDaysStyle,
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.asset,
    required this.size,
    required this.iconSize,
    required this.radius,
    required this.gradient,
    required this.border,
  });

  final String asset;
  final double size;
  final double iconSize;
  final double radius;
  final Gradient gradient;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      child: PetStickerIcon(asset, size: iconSize),
    );
  }
}

enum _StatusTone { on, partial, off }

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.tone});

  final String label;
  final _StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final face = switch (tone) {
      _StatusTone.on => PurchasedEntitlementsStyle.statusOnFace,
      _StatusTone.partial => PurchasedEntitlementsStyle.statusPartFace,
      _StatusTone.off => PurchasedEntitlementsStyle.statusOffFace,
    };
    final border = switch (tone) {
      _StatusTone.on => PurchasedEntitlementsStyle.statusOnBorder,
      _StatusTone.partial => PurchasedEntitlementsStyle.statusPartBorder,
      _StatusTone.off => PurchasedEntitlementsStyle.statusOffBorder,
    };
    final ink = switch (tone) {
      _StatusTone.on => PurchasedEntitlementsStyle.statusOnInk,
      _StatusTone.partial => PurchasedEntitlementsStyle.statusPartInk,
      _StatusTone.off => PurchasedEntitlementsStyle.statusOffInk,
    };
    return Container(
      padding: PurchasedEntitlementsStyle.statusChipPadding,
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(
          PurchasedEntitlementsStyle.statusChipRadius,
        ),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: PurchasedEntitlementsStyle.statusChipStyle.copyWith(
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}
