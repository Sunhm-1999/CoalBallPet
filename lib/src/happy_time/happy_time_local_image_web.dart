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

  /// Web 端无本地文件访问；仅保持与 io 实现一致的接口。
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return fallback ?? const SizedBox.shrink();
  }
}
