// 通用「序列帧」播放层：把一串逐帧静态图按播放进度渲染出来。
//
// 使用处共用同一实现，只替换帧资源列表与播放进度来源：
// - 家园摆件：喂食器出粮（历史粮粒序列帧；现网改用 `equip-feeder-feed.webp`）；
// - 宠物卡整卡动作：凑近舔屏等预渲染精灵图（见 `home/pet_action_sprites.dart`）；
//
// 三种驱动方式（三选一）：
// - [progress] 非空：按进度播放序列帧（0..1 → 帧序）；
// - [frameIndex] 非空：直接给帧下标（外部节拍器已按帧推进）；
// - 两个都为 null：固定显示最后一帧（出粮完成后的食盆粮堆等阶段）。

import 'package:flutter/material.dart';

/// 按播放进度渲染的序列帧图层。
class PetSeqFrameLayer extends StatelessWidget {
  const PetSeqFrameLayer({
    required this.frames,
    this.progress,
    this.frameIndex,
    this.cacheWidth = 256,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.keyPrefix = 'seq-fx',
    super.key,
  }) : assert(
         progress == null || frameIndex == null,
         'progress 与 frameIndex 只能给一个：前者按进度算帧序，后者已经是帧序',
       );

  /// 帧资源路径（下标 0..[frames.length)-1，与画布同盒）。
  final List<String> frames;

  /// 播放进度（0..1 → 帧序）；null 时看 [frameIndex]。
  final Animation<double>? progress;

  /// 固定显示第几帧（常驻循环由调用方的节拍器按帧推进时用它）。
  /// 越界下标会被夹到有效范围。
  final int? frameIndex;

  /// 解码宽度（占位帧放大到真机尺寸前的解码上限）。
  final int cacheWidth;

  /// 帧画布在图层盒里的适配方式。
  final BoxFit fit;

  /// 帧画布在图层盒里的对齐方式。
  final Alignment alignment;

  /// 帧 widget 的 key 前缀（同一页有多个序列帧层时便于定位/断言）。
  final String keyPrefix;

  /// 帧图用的是**稳定 key**，不是「每帧一个 key」。
  ///
  /// 换 key 会让 Flutter 把 [Image] 元素整个重建：新元素没有上一帧的图像，
  /// 即使 [Image.gaplessPlayback] 为 true 也无帧可留，于是每一帧都要等自身解码
  /// 完成才显示，解码那段就是空白——12fps 连起来就是反复爆闪。稳定 key +
  /// gaplessPlayback 才能在换帧时留住上一帧，只把「晚到的那一帧」延后显示。
  ///
  /// key 与 [errorBuilder] 都由 [build] 各建一次后传进来：`AnimatedBuilder`
  /// 的 builder 每帧都要新建一个 [Image]（播一次动作 ≈200 帧），在 builder 里
  /// 现算 key 与闭包等于每帧多两次分配。**key 的取值保持不变**（`ValueKey`
  /// 相等按值判定，上面那条防爆闪不变量原样成立），闭包身份不参与任何复用判定。
  Widget _image(String asset, Key frameKey) => Image.asset(
    asset,
    key: frameKey,
    fit: fit,
    alignment: alignment,
    cacheWidth: cacheWidth,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: _emptyOnError,
  );

  static Widget _emptyOnError(
    BuildContext context,
    Object error,
    StackTrace? stack,
  ) => const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    if (frames.isEmpty) return const SizedBox.shrink();
    final frameKey = ValueKey<String>('$keyPrefix-frame');
    final fixed = frameIndex;
    if (fixed != null) {
      return _image(frames[fixed.clamp(0, frames.length - 1)], frameKey);
    }
    final p = progress;
    if (p == null) return _image(frames.last, frameKey);
    return AnimatedBuilder(
      animation: p,
      builder: (context, child) {
        final value = p.value.clamp(0.0, 1.0);
        final index = (value * (frames.length - 1)).floor().clamp(
          0,
          frames.length - 1,
        );
        return _image(frames[index], frameKey);
      },
    );
  }
}
