import 'dart:io';

import 'package:flutter/material.dart';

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
    return Image.file(
      File(path),
      fit: fit,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      cacheWidth: cacheWidth,
      errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
    );
  }
}
