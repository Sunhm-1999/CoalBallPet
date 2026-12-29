import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';

/// 一台设备对应的一条耗材 + 一条推荐。
///
/// 字段是已解析好的文案与素材，便于以后直接替换为接口下发数据。
final class DeviceCommerceMock {
  const DeviceCommerceMock({
    required this.consumableName,
    required this.consumableDetail,
    required this.consumableRatio,
    required this.consumableCta,
    required this.consumableIcon,
    required this.promoTitle,
    required this.promoDetail,
    required this.promoAsset,
  });

  final String consumableName;
  final String consumableDetail;

  /// 剩余比例，0–1；同时驱动进度条与低量提示色。
  final double consumableRatio;
  final String consumableCta;
  final IconData consumableIcon;
  final String promoTitle;
  final String promoDetail;
  final String promoAsset;
}

/// 两张商业化卡共用的文字行动：文案 + chevron。
///
/// 命中框由整张卡承担，这里只负责视觉，不单独做点击区。
class DeviceCommerceCta extends StatelessWidget {
  const DeviceCommerceCta({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: PetTextSize.label,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
            color: PetColors.text,
          ),
        ),
        const SizedBox(width: PetSpacing.s1),
        const Icon(
          LucideIcons.chevronRight,
          size: PetIconSize.inline,
          color: PetColors.textTertiary,
        ),
      ],
    );
  }
}

/// 4 高剩余量进度条：不发散、不带指示点，只表达比例。
class DeviceCommerceRemainingBar extends StatelessWidget {
  const DeviceCommerceRemainingBar({
    super.key,
    required this.value,
    required this.color,
  });

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.round),
        child: SizedBox(
          height: PetSpacing.s1,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const ColoredBox(color: PetColors.surfaceBorder),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0).toDouble(),
                  heightFactor: 1,
                  child: ColoredBox(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
