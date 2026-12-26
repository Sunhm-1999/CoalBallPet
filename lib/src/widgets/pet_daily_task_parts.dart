import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 「每日必做」任务卡与任务详情页**共用**的视觉零件。
///
/// 2026-10-27 用户口径：每个每日必做任务要有自己的详情页，列表卡点内容进详情、
/// 点「记录」仍直接记。详情页是同一张卡「长大」的样子——配图与进度行跟列表卡同一套
/// 材质 / 完成态处理 / 动画曲线，所以这两块只写一次（AGENTS §56/§58）：
/// 列表卡用默认尺寸，详情页只放大配图与进度条。

/// 行首配图：圆角方图 + 完成态降饱和 / 降透明度。
///
/// 原型 `.task.done .task-art img{filter:saturate(.8);opacity:.9}`（透明度 .3s）。
class PetDailyTaskArt extends StatelessWidget {
  const PetDailyTaskArt({
    required this.asset,
    required this.done,
    this.size = 64,
    this.radius = 14,
    super.key,
  });

  final String asset;
  final bool done;

  /// 边长（dp）。列表卡 64，详情页 84。
  final double size;

  /// 圆角。列表卡 14，详情页 18。
  final double radius;

  @override
  Widget build(BuildContext context) {
    final image = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: done ? PetColors.dailyArtDoneFace : PetColors.dailyArtFace,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: PetColors.dailyArtBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        cacheWidth: (size * 2).round(),
        filterQuality: FilterQuality.medium,
      ),
    );
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      opacity: done ? 0.9 : 1,
      child: done
          ? ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.843, 0.143, 0.014, 0, 0, //
                0.043, 0.943, 0.014, 0, 0, //
                0.043, 0.143, 0.814, 0, 0, //
                0, 0, 0, 1, 0,
              ]),
              child: image,
            )
          : image,
    );
  }
}

/// 进度行（HTML `.progress-row`）：条 + 右侧百分比。
///
/// 列表卡用 6dp 条 / 27dp 百分比列；详情页把条抬到 8dp、百分比列放宽到 34dp、
/// 字号抬一档 [PetType.caption]（几何由调用方给，颜色 / 动画曲线同源）。
class PetDailyProgressRow extends StatelessWidget {
  const PetDailyProgressRow({
    required this.progress,
    required this.target,
    required this.done,
    this.barHeight = 6,
    this.percentWidth = 27,
    this.percentFontSize = FlowType.tinyHalf,
    super.key,
  });

  final int progress;
  final int target;
  final bool done;

  /// 进度条高度（dp）。
  final double barHeight;

  /// 右侧百分比列的宽度（dp）。
  final double percentWidth;

  final double percentFontSize;

  @override
  Widget build(BuildContext context) {
    final percent = target <= 0 ? 0.0 : (progress / target).clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PetRadius.round),
            child: SizedBox(
              height: barHeight,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: ColoredBox(
                      color: done
                          ? PetColors.dailyProgressTrackDone
                          : PetColors.dailyProgressTrack,
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: percent),
                    duration: const Duration(milliseconds: 550),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => FractionallySizedBox(
                      widthFactor: value,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: done
                              ? PetColors.dailyProgressFillDone
                              : PetColors.dailyCardBarFill,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 7),
        SizedBox(
          width: percentWidth,
          child: Text(
            '${(percent * 100).round()}%',
            textAlign: TextAlign.right,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: done ? PetColors.success : PetColors.dailyProgressPctInk,
              fontSize: percentFontSize,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}
