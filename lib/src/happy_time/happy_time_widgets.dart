import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_avatar_image.dart';
import 'happy_time_local_image.dart';
import 'happy_time_models.dart';

/// 快乐时光媒体图：本地文件 / 网络地址 / 包内兜底图按可用顺序取值。
///
/// 本地文件走 [HappyTimeLocalImage]，网络图加载失败回退本地素材；可叠加原有
/// 暗化 / 饱和度滤镜。
class HappyTimeImage extends StatelessWidget {
  const HappyTimeImage({
    required this.asset,
    this.url,
    this.localPath,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.brightness,
    this.saturation,
    this.cacheWidth,
    super.key,
  });

  final String asset;
  final String? url;
  final String? localPath;
  final BoxFit fit;
  final Alignment alignment;

  /// 0~1 亮度。
  final double? brightness;

  /// 0~1 饱和度。
  final double? saturation;

  /// 解码目标宽度（物理像素）；null = 按原图解码（全屏/大图用）。
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    Widget image;
    final fallback = Image.asset(
      asset,
      fit: fit,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      cacheWidth: cacheWidth,
    );
    final localPath = this.localPath;
    if (localPath != null && localPath.isNotEmpty) {
      image = HappyTimeLocalImage(
        path: localPath,
        fit: fit,
        alignment: alignment,
        fallback: fallback,
        cacheWidth: cacheWidth,
      );
      if (brightness == null && saturation == null) return image;
      return _filtered(image);
    }
    final url = this.url;
    if (url == null || url.isEmpty) {
      image = fallback;
    } else {
      image = Image.network(
        url,
        fit: fit,
        alignment: alignment,
        filterQuality: FilterQuality.high,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (brightness == null && saturation == null) return image;
    return _filtered(image);
  }

  Widget _filtered(Widget image) {
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(
        _brightnessSaturationMatrix(brightness ?? 1, saturation ?? 1),
      ),
      child: image,
    );
  }
}

/// 亮度/饱和度 ColorFilter.matrix。
List<double> _brightnessSaturationMatrix(double brightness, double saturation) {
  const lumR = 0.2126;
  const lumG = 0.7152;
  const lumB = 0.0722;
  final invSat = 1 - saturation;
  return <double>[
    (lumR * invSat + saturation) * brightness,
    lumG * invSat * brightness,
    lumB * invSat * brightness,
    0,
    0,
    lumR * invSat * brightness,
    (lumG * invSat + saturation) * brightness,
    lumB * invSat * brightness,
    0,
    0,
    lumR * invSat * brightness,
    lumG * invSat * brightness,
    (lumB * invSat + saturation) * brightness,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

/// 选一只宠物作为这条快乐时光的主角。
class HappyTimePetChoice extends StatelessWidget {
  const HappyTimePetChoice({
    required this.pet,
    required this.selected,
    required this.onTap,
    this.keyPrefix = 'happy-time-pet',
    super.key,
  });

  final HappyTimePetOption pet;
  final bool selected;
  final VoidCallback? onTap;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: pet.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: PetSizes.touchTarget,
            minHeight: PetSizes.touchTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
              decoration: BoxDecoration(
                color: selected
                    ? PetColors.surface
                    : HappyTimeMomentsStyle.mutedSurface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selected
                      ? HappyTimeMomentsStyle.link
                      : Colors.transparent,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox.square(
                      dimension: 28,
                      child: PetAvatarImage(
                        asset: pet.imageAsset,
                        networkUrl: pet.imageUrl,
                        imageKey: ValueKey('$keyPrefix-${pet.id}'),
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        decodeWidth: 84,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: HappyTimeMomentsStyle.ink,
                        fontSize: PetTextSize.label,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
