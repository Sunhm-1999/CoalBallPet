import 'package:flutter/material.dart';

import 'happy_time_local_image.dart';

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
