// 底部 tab「选中高亮块」滑动的**共享运动几何**（AGENTS §56 / §58：同构结构只留一份实现）。
//
// 两个使用方：
// - 主 Tab 外壳底栏 `lib/src/widgets/pet_bottom_nav.dart`（`PetBottomNavBar`）；
// - 项圈详情页底部动作菜单 `lib/src/pages/devices_detail_menu.dart`（作为固定 tab 栏）。
//
// 只共享**运动几何**：高亮块的滑动 / 拉伸（液体感）/ 回弹的每一帧位置与尺寸，以及
// 项内容的缩放与透明度节奏。**装饰不共享**——主底栏是玻璃胶囊（圆角 23 + 落影），
// 项圈底栏是浅桃圆角块（圆角 12 + 无阴影），两处颜色 / 圆角 / 阴影与图标绘制各自保留
// （`docs/组件收敛状态.md` 的「确认保留、不合并」是按**装饰与材质**判定的，几何函数
// 逐字重复没有保留理由）。调用方各自持有 `AnimationController`（进度 0→1）并把
// 进度传进来；[TabSelectionGeometry.scaleY] 由调用方自行 `Transform.scale` 应用。
//
// 本文件的数值就是主底栏 2026-10-13 之前**逐帧实测**的档位（见
// `test/widgets/tab_selection_motion_test.dart` 的黄金值表），抽取时逐字搬运，
// 只补了一处越界钳制（见 [_phase]）。

import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// 高亮块在第 [progress] 帧的位置与尺寸（逻辑像素）。
class TabSelectionGeometry {
  const TabSelectionGeometry({
    required this.left,
    required this.width,
    required this.scaleY,
  });

  /// 高亮块左边缘（相对底栏内容区左边界）。
  final double left;

  /// 高亮块宽度。
  final double width;

  /// 纵向缩放：滑动途中轻微鼓起（1 → 1.045 → 1），静止态恒为 1。
  final double scaleY;
}

/// 第 [index] 项内容（图标 + 文字）在第 [progress] 帧的缩放与不透明度。
class TabSelectionItemVisual {
  const TabSelectionItemVisual({required this.scale, required this.opacity});

  final double scale;
  final double opacity;
}

/// 高亮块从 [previousIndex] 滑到 [selectedIndex] 的运动几何。
///
/// 四段式（与主底栏 2026-10-13 之前的口径逐字一致）：
/// 1. `progress ≤ 0.3`：从旧项左边缘向左/右拉长，横跨「旧项 → 新项」整段；
/// 2. `≤ 0.68`：整段长条一边收窄一边越过目标位 4dp（蓄势）；
/// 3. `≤ 0.84`：回落到目标位再收 2dp（回弹）；
/// 4. `> 0.84`：落到目标格，宽度与纵向缩放归位。
///
/// [previousIndex] 与 [selectedIndex] 相同（含初次进入就有选中项、或本次不做动画）
/// 时直接返回目标格的静止几何。
TabSelectionGeometry tabSelectionGeometry({
  required double progress,
  required int previousIndex,
  required int selectedIndex,
  required double itemWidth,
}) {
  final startLeft = previousIndex * itemWidth;
  final targetLeft = selectedIndex * itemWidth;
  if (previousIndex == selectedIndex || progress >= 1) {
    return TabSelectionGeometry(left: targetLeft, width: itemWidth, scaleY: 1);
  }
  final direction = targetLeft >= startLeft ? 1.0 : -1.0;
  final bridgeLeft = math.min(startLeft, targetLeft);
  final bridgeRight = math.max(startLeft + itemWidth, targetLeft + itemWidth);
  final overshootLeft = targetLeft + direction * 4;
  final settleLeft = targetLeft - direction * 2;

  if (progress <= 0.3) {
    final t = const Cubic(
      0.22,
      0.72,
      0.24,
      1,
    ).transform(_phase(progress / 0.3));
    return TabSelectionGeometry(
      left: _lerp(startLeft, bridgeLeft, t),
      width: _lerp(itemWidth, bridgeRight - bridgeLeft, t),
      scaleY: _lerp(0.98, 1.045, t),
    );
  }
  if (progress <= 0.68) {
    final t = const Cubic(
      0.2,
      0.72,
      0.2,
      1,
    ).transform(_phase((progress - 0.3) / 0.38));
    return TabSelectionGeometry(
      left: _lerp(bridgeLeft, overshootLeft, t),
      width: _lerp(bridgeRight - bridgeLeft, itemWidth + 3, t),
      scaleY: _lerp(1.045, 1.015, t),
    );
  }
  if (progress <= 0.84) {
    final t = const Cubic(
      0.18,
      0.82,
      0.24,
      1,
    ).transform(_phase((progress - 0.68) / 0.16));
    return TabSelectionGeometry(
      left: _lerp(overshootLeft, settleLeft, t),
      width: _lerp(itemWidth + 3, itemWidth - 2, t),
      scaleY: _lerp(1.015, 0.985, t),
    );
  }
  final t = Curves.easeOut.transform(_phase((progress - 0.84) / 0.16));
  return TabSelectionGeometry(
    left: _lerp(settleLeft, targetLeft, t),
    width: _lerp(itemWidth - 2, itemWidth, t),
    scaleY: _lerp(0.985, 1, t),
  );
}

/// 第 [index] 项内容在 [progress] 帧的缩放与不透明度。
///
/// 只有新选中项（放大到 1.055 再回落）与刚取消选中项（缩到 0.96、淡到 0.68 再回来）
/// 参与动画；其余项与动画结束后都是 `scale 1 / opacity 1`（终态与静态渲染逐像素一致）。
TabSelectionItemVisual tabSelectionItemVisual({
  required double progress,
  required int index,
  required int previousIndex,
  required int selectedIndex,
}) {
  if (previousIndex == selectedIndex || progress >= 1) {
    return const TabSelectionItemVisual(scale: 1, opacity: 1);
  }
  if (index == selectedIndex) {
    final t = const Cubic(0.22, 0.82, 0.24, 1.08).transform(progress);
    if (t <= 0.58) {
      return TabSelectionItemVisual(
        scale: _lerp(0.96, 1.055, t / 0.58),
        opacity: 1,
      );
    }
    if (t <= 0.82) {
      return TabSelectionItemVisual(
        scale: _lerp(1.055, 0.99, (t - 0.58) / 0.24),
        opacity: 1,
      );
    }
    return TabSelectionItemVisual(
      scale: _lerp(0.99, 1, (t - 0.82) / 0.18),
      opacity: 1,
    );
  }
  if (index == previousIndex) {
    final t = Curves.easeOut.transform(math.min(1.0, progress / 0.55));
    if (t <= 0.52) {
      return TabSelectionItemVisual(
        scale: _lerp(1, 0.96, t / 0.52),
        opacity: _lerp(1, 0.68, t / 0.52),
      );
    }
    return TabSelectionItemVisual(
      scale: _lerp(0.96, 1, (t - 0.52) / 0.48),
      opacity: _lerp(0.68, 1, (t - 0.52) / 0.48),
    );
  }
  return const TabSelectionItemVisual(scale: 1, opacity: 1);
}

/// 底部导航「点按即选中」时，新选中项的弹入视觉。
///
/// 与 [tabSelectionItemVisual] 的高亮块滑动版不同，这里只让**新选中项**参与：
/// 旧项立刻回到未选中态，新项从 0.74 倍开始快速弹到约 1.08 倍，再轻微回落到
/// 0.985 倍后归位，同时由半透明淡入。取值对齐参考视频里 3~4 帧的短促弹入；
/// 其余项与动画结束后都保持 `scale 1 / opacity 1`。
TabSelectionItemVisual tabSwitchItemVisual({
  required double progress,
  required int index,
  required int previousIndex,
  required int selectedIndex,
}) {
  if (previousIndex == selectedIndex ||
      index != selectedIndex ||
      progress >= 1) {
    return const TabSelectionItemVisual(scale: 1, opacity: 1);
  }
  final t = _phase(progress);
  const riseEnd = 0.36;
  if (t <= riseEnd) {
    final k = const Cubic(0.16, 0.82, 0.24, 1).transform(t / riseEnd);
    return TabSelectionItemVisual(
      scale: _lerp(0.74, 1.075, k),
      opacity: _lerp(0.42, 1, k),
    );
  }
  const settleEnd = 0.72;
  if (t <= settleEnd) {
    final k = Curves.easeOut.transform((t - riseEnd) / (settleEnd - riseEnd));
    return TabSelectionItemVisual(scale: _lerp(1.075, 0.985, k), opacity: 1);
  }
  final k = Curves.easeOut.transform((t - settleEnd) / (1 - settleEnd));
  return TabSelectionItemVisual(scale: _lerp(0.985, 1, k), opacity: 1);
}

/// 底部 tab「跟随头像」滑动到第 [progress] 帧时的**左边缘**（相对底栏内容区左边界）。
///
/// 与高亮块同一族、同一档缓动（`Cubic(0.22, 0.82, 0.24, 1.08)`），只是头像不做液体
/// 拉长、也不越位：两格都按 [avatarSize] 在各自格子里居中，左边缘从旧格线性滑到新格。
/// 两个使用方（主 Tab 外壳底栏、设备详情底栏）共用这一份（AGENTS §56/§58）。
double tabAvatarLeft({
  required double progress,
  required int previousIndex,
  required int selectedIndex,
  required double itemWidth,
  double avatarSize = 36,
}) {
  final startLeft = previousIndex * itemWidth + (itemWidth - avatarSize) / 2;
  final targetLeft = selectedIndex * itemWidth + (itemWidth - avatarSize) / 2;
  final t = const Cubic(0.22, 0.82, 0.24, 1.08).transform(_phase(progress));
  return _lerp(startLeft, targetLeft, t);
}

/// 底部 tab「跟随头像」在第 [progress] 帧的缩放：0.98 → 1.05 → 0.99 → 1 的回弹。
double tabAvatarScale(double progress) {
  final t = const Cubic(0.22, 0.82, 0.24, 1.08).transform(_phase(progress));
  if (t <= 0.55) return _lerp(0.98, 1.05, t / 0.55);
  if (t <= 0.82) return _lerp(1.05, 0.99, (t - 0.55) / 0.27);
  return _lerp(0.99, 1, (t - 0.82) / 0.18);
}

/// 把分段边界换算出的曲线入参钳进 `[0, 1]`。
///
/// 边界档（`progress == 0.68`）在浮点下会算出 `1.0000000000000002`，
/// 而 `Cubic.transform` / `Curves.easeOut` 都带 `assert(t >= 0 && t <= 1)`——
/// 真机上进度由 400ms 控制器逐帧驱动、几乎不可能正好落在边界上，但**测试里按时间
/// 推进可以精确命中**，命中即 debug 断言崩溃。钳制只影响这一档越界的 1ulp，
/// 其余帧的数值与抽取前逐位一致（黄金值表覆盖）。
double _phase(double value) => value.clamp(0.0, 1.0).toDouble();

double _lerp(double start, double end, double progress) {
  final t = progress.clamp(0.0, 1.0).toDouble();
  return start + (end - start) * t;
}
