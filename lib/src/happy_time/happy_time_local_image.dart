import 'package:flutter/material.dart';

import 'happy_time_local_image_io.dart'
    if (dart.library.html) 'happy_time_local_image_web.dart'
    as implementation;

/// 跨平台本地图片：移动端使用 [Image.file]，Web 回退到占位图。
class HappyTimeLocalImage extends StatelessWidget {
  const HappyTimeLocalImage({
    required this.path,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallback,
    this.cacheWidth,
    super.key,
  });

  final String path;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;

  /// 解码目标宽度（物理像素）；null = 按原图解码。
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return implementation.HappyTimeLocalImage(
      path: path,
      fit: fit,
      alignment: alignment,
      fallback: fallback,
      cacheWidth: cacheWidth,
    );
  }
}
