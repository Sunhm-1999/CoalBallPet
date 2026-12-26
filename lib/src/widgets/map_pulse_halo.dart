import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_models.dart';
import 'pet_location_pin.dart';

/// 大头针逻辑尺寸（与 [PetLocationPin] 及地图 marker 位图一致）。
const double _pinLogicalSize = 34.0;

/// 针体（圆角方形旋转 -45°）的半对角线；光环扩散半径以它为基准计算，
/// 让不同规格（32/34）大头针的光圈尺寸保持一致。
const double _pinHalfDiagonal = _pinLogicalSize / math.sqrt2;

/// 脉冲光晕几何圆心相对大头针/定位点的取点基准。
enum MapHaloCenter {
  /// 经纬度锚点本身（适用于圆形定位点 marker，圆心即坐标点）。
  coordinate,

  /// 大头针视觉针尖：只有针尖处于光圈几何圆心，光圈从针尖向外扩散，
  /// 针体与头像在圆心上方展开，不整体居中（宠物大头针/报警针脉冲使用）。
  pinTip,

  /// 大头针针体中心：整根大头针处于光圈圆心（旧样式保留）。
  pinBody,
}

/// 定位脉冲光环目标：大头针保持静止，只有光圈按 [cycle] 循环扩散淡出。
///
/// [position] 是大头针/定位点 marker 的经纬度锚点（大头针为位图底边中心，
/// 其上方还有 (60/70 − 1/√2) × logicalSize 的针尖透明余量）。宠物大头针
/// （含报警针）用 [MapHaloCenter.pinTip]：光环圆心取视觉针尖，光圈从针尖
/// 向外呼吸、不环绕整根大头针；圆形定位点类 marker 用 coordinate。
class MapPulseTarget {
  const MapPulseTarget({
    required this.id,
    required this.position,
    required this.color,
    this.cycle = const Duration(milliseconds: 1800),
    this.haloCenter = MapHaloCenter.coordinate,
    this.pinLogicalSize = 34,
    this.maskPinBody = false,
  });

  final String id;
  final NativeLatLng position;
  final Color color;

  /// 一圈扩散+淡出的完整周期；报警等紧急场景可缩短。
  final Duration cycle;

  /// 光圈几何圆心的取点基准，见 [MapHaloCenter]。
  final MapHaloCenter haloCenter;

  /// 对应大头针位图的逻辑尺寸：针体中心与针体外缘半径按该尺寸计算，
  /// 避免不同页面 32/34 大头针的光环漂移。
  final double pinLogicalSize;

  /// 光晕经过宠物大头针针体时是否把针体区域的圆环擦除，让大头针盖住光圈
  /// （原生 marker 位于地图层之下，Flutter 光晕无法直接排到 marker 下层，
  /// 只能通过擦除针体轮廓内的光环实现“针盖光圈”）。
  final bool maskPinBody;

  bool sameAs(MapPulseTarget other) =>
      id == other.id &&
      position.latitude == other.position.latitude &&
      position.longitude == other.position.longitude &&
      color == other.color &&
      cycle == other.cycle &&
      haloCenter == other.haloCenter &&
      pinLogicalSize == other.pinLogicalSize &&
      maskPinBody == other.maskPinBody;
}

/// 声光报警脉冲光环目标：红色 + 1200ms 快速周期（紧急场景）。
MapPulseTarget alarmPinHaloTarget({
  required String id,
  required NativeLatLng position,
  double pinLogicalSize = 34,
}) =>
    // 光圈圆心取大头针视觉针尖：只有针尖处于光圈几何圆心，光圈从针尖
    // 向外扩散，针体/头像在圆心上方展开，不整体居中。
    MapPulseTarget(
      id: id,
      position: position,
      color: petAlarmAccentColor,
      cycle: const Duration(milliseconds: 1200),
      haloCenter: MapHaloCenter.pinTip,
      pinLogicalSize: pinLogicalSize,
      maskPinBody: true,
    );

/// 实时定位脉冲光环目标：蓝色 + 1800ms 常规周期。
MapPulseTarget livePinHaloTarget({
  required String id,
  required NativeLatLng position,
  double pinLogicalSize = 34,
}) =>
    // 光圈圆心取大头针视觉针尖：只有针尖处于光圈几何圆心，光圈从针尖
    // 向外扩散，针体/头像在圆心上方展开，不整体居中。
    MapPulseTarget(
      id: id,
      position: position,
      color: petLiveAccentColor,
      cycle: const Duration(milliseconds: 1800),
      haloCenter: MapHaloCenter.pinTip,
      pinLogicalSize: pinLogicalSize,
      maskPinBody: true,
    );

/// 地图定位脉冲光晕覆盖层。
///
/// 通过 [NativeAmapController.toScreenLocation] 把目标经纬度投影为地图视图
/// 内的屏幕坐标，并在 [NativeAmapController.onCameraMoved] 触发时重新投影，
/// 保证相机拖动/缩放过程中光环始终贴在大头针位置。大头针本身是原生
/// marker（不参与动画），本组件只负责会呼吸的光圈。
class MapPulseHalo extends StatefulWidget {
  const MapPulseHalo({super.key, required this.targets, this.controller});

  final List<MapPulseTarget> targets;

  /// 地图创建后由地图组件注入；为空时（测试环境或地图尚未就绪）不投影。
  final NativeAmapController? controller;

  @override
  State<MapPulseHalo> createState() => _MapPulseHaloState();
}

class _MapPulseHaloState extends State<MapPulseHalo>
    with TickerProviderStateMixin {
  final Map<String, AnimationController> _animations = {};
  final Map<String, Offset> _positions = {};
  StreamSubscription<void>? _cameraSubscription;
  bool _projectionScheduled = false;
  bool _dirty = false;
  int _epoch = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTargets();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant MapPulseHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTargets();
    if (oldWidget.controller != widget.controller) {
      _syncController();
    } else if (!_sameTargets(oldWidget.targets, widget.targets)) {
      _markDirty();
    }
  }

  void _syncTargets() {
    final ids = <String>{for (final target in widget.targets) target.id};
    for (final entry in _animations.entries.toList()) {
      if (!ids.contains(entry.key)) {
        entry.value.dispose();
        _animations.remove(entry.key);
      }
    }
    // 控制器为空（地图未就绪/测试环境）时不跑动画，避免无限 ticker；
    // 地图创建后由 didUpdateWidget 重新进入本方法并启动。
    final shouldAnimate = widget.controller != null;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    for (final target in widget.targets) {
      final existing = _animations[target.id];
      if (existing != null) {
        if (existing.duration != target.cycle) {
          existing.duration = target.cycle;
        }
        if (reducedMotion || !shouldAnimate) {
          if (existing.isAnimating) existing.stop();
          existing.value = 0.5;
        } else if (!existing.isAnimating) {
          unawaited(existing.repeat());
        }
        continue;
      }
      final animation = AnimationController(
        vsync: this,
        duration: target.cycle,
      );
      if (reducedMotion || !shouldAnimate) {
        animation.value = 0.5;
      } else {
        unawaited(animation.repeat());
      }
      _animations[target.id] = animation;
    }
  }

  void _syncController() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    _positions.clear();
    final controller = widget.controller;
    if (controller == null) return;
    _cameraSubscription = controller.onCameraMoved.listen((_) => _markDirty());
    _markDirty();
  }

  bool _sameTargets(List<MapPulseTarget> a, List<MapPulseTarget> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!a[index].sameAs(b[index])) return false;
    }
    return true;
  }

  /// 相机移动或目标变化后按帧合并重投影，避免高频相机事件反复触发异步调用。
  void _markDirty() {
    _dirty = true;
    if (_projectionScheduled) return;
    _projectionScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _projectionScheduled = false;
      if (!mounted || !_dirty) return;
      _dirty = false;
      unawaited(_project());
    });
  }

  Future<void> _project() async {
    final controller = widget.controller;
    if (controller == null) return;
    final epoch = ++_epoch;
    final next = <String, Offset>{};
    for (final target in widget.targets) {
      final offset = await controller.toScreenLocation(target.position);
      if (!mounted || epoch != _epoch) {
        // 投影期间相机又动了：丢弃本次结果，等新的一轮投影。
        if (_dirty) _markDirty();
        return;
      }
      next[target.id] = offset;
    }
    if (!mounted || epoch != _epoch) return;
    _positions
      ..clear()
      ..addAll(next);
    setState(() {});
  }

  @override
  void dispose() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    for (final animation in _animations.values) {
      animation.dispose();
    }
    _animations.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.targets.isEmpty) return const SizedBox.expand();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge(_animations.values),
          builder: (context, child) {
            return CustomPaint(
              size: Size.infinite,
              painter: _MapPulseHaloPainter(
                targets: widget.targets,
                positions: Map<String, Offset>.unmodifiable(_positions),
                progressById: <String, double>{
                  for (final entry in _animations.entries)
                    entry.key: entry.value.value,
                },
                reducedMotion: reducedMotion,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MapPulseHaloPainter extends CustomPainter {
  _MapPulseHaloPainter({
    required this.targets,
    required this.positions,
    required this.progressById,
    required this.reducedMotion,
  });

  final List<MapPulseTarget> targets;
  final Map<String, Offset> positions;
  final Map<String, double> progressById;
  final bool reducedMotion;

  static const double _minRadius = _pinHalfDiagonal + 2;
  static const double _maxRadius = _pinHalfDiagonal + 22;

  /// 从针尖生起的初始光圈半径：约比针尖底部的小圆角（≈尺寸×8/70）
  /// 大一圈，避免第一圈就是包住针体的大圆。
  static double _tipRingStartRadius(double pinLogicalSize) =>
      math.max(3.0, pinLogicalSize * 0.18);

  /// 离屏层边界的额外余量：覆盖描边宽度（≤3.2，即半宽 1.6）与抗锯齿。
  static const double _layerBoundsPadding = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (targets.isEmpty) return;
    final pinBodies = <(double, Offset)>[];
    // 两遍式：先算几何并累计离屏层边界，再绘制。
    //
    // `saveLayer` 是必需的（针体用 `BlendMode.clear` 擦出「针盖住光晕」的层级，
    // 必须落在独立图层里，否则会把地图一起清掉）。但边界此前传
    // `Offset.zero & size`——本组件用 `CustomPaint(size: Size.infinite)` 铺满地图，
    // 等于**每帧分配一张整幅地图大小的离屏层**（1080×2000 物理像素 ≈ 8MB RGBA，
    // 60fps 持续整个脉冲动画）。改为按「本帧实际要画的环 + 要擦的针体」求并集，
    // 离屏层只在若干针脚周围几十像素；层外本来全透明，合成结果逐像素不变。
    final draws =
        <
          ({
            String id,
            Offset center,
            double minRadius,
            double maxRadius,
            Color color,
          })
        >[];
    var layerBounds = Rect.zero;
    for (final target in targets) {
      final position = positions[target.id];
      if (position == null) continue;
      final logicalSize = target.pinLogicalSize;
      final halfDiagonal = logicalSize / math.sqrt2;
      final centerOffset = logicalSize * petPinCanvasHeightRatio / 2;
      final bodyCenter = position + Offset(0, -centerOffset);
      final center = switch (target.haloCenter) {
        MapHaloCenter.coordinate => position,
        MapHaloCenter.pinTip =>
          position + Offset(0, -petPinTipAboveAnchor(logicalSize: logicalSize)),
        MapHaloCenter.pinBody => bodyCenter,
      };
      final minRadius = target.haloCenter == MapHaloCenter.pinBody
          ? halfDiagonal + 2
          : _tipRingStartRadius(logicalSize);
      final maxRadius = halfDiagonal + 22;
      layerBounds = layerBounds.expandToInclude(
        Rect.fromCircle(
          center: center,
          radius: maxRadius + _layerBoundsPadding,
        ),
      );
      if (target.maskPinBody) {
        pinBodies.add((logicalSize, bodyCenter));
        // 针体是边长 logicalSize 的圆角方形（`petPinBodyRRect`），外接圆半径
        // 取 logicalSize 足以覆盖其旋转后的轮廓。
        layerBounds = layerBounds.expandToInclude(
          Rect.fromCircle(
            center: bodyCenter,
            radius: logicalSize + _layerBoundsPadding,
          ),
        );
      }
      draws.add((
        id: target.id,
        center: center,
        minRadius: minRadius,
        maxRadius: maxRadius,
        color: target.color,
      ));
    }
    // 所有目标都还没拿到坐标：没有内容要画，连图层都不必开。
    if (draws.isEmpty) return;

    canvas.saveLayer(layerBounds, Paint());
    for (final draw in draws) {
      if (reducedMotion) {
        _drawRing(
          canvas,
          draw.center,
          0.5,
          draw.color,
          alpha: 0.35,
          width: 3,
          minRadius: draw.minRadius,
          maxRadius: draw.maxRadius,
        );
        continue;
      }
      final progress = progressById[draw.id] ?? 0;
      _drawRing(
        canvas,
        draw.center,
        progress,
        draw.color,
        minRadius: draw.minRadius,
        maxRadius: draw.maxRadius,
      );
      _drawRing(
        canvas,
        draw.center,
        (progress + 0.5) % 1.0,
        draw.color,
        minRadius: draw.minRadius,
        maxRadius: draw.maxRadius,
      );
    }
    // 原生 marker 在地图层之下、Flutter 光晕在其上：把针体轮廓内的光环
    // 擦除，实现「宠物大头针盖住光晕」的层级效果。
    for (final (logicalSize, bodyCenter) in pinBodies) {
      _erasePinBody(canvas, logicalSize: logicalSize, bodyCenter: bodyCenter);
    }
    canvas.restore();
  }

  /// 擦除大头针白色针体（圆角方形旋转 -45°，与
  /// [renderPetLocationPinIcon] 同一几何）区域内的光环像素。
  void _erasePinBody(
    Canvas canvas, {
    required double logicalSize,
    required Offset bodyCenter,
  }) {
    final pinRect = petPinBodyRRect(size: logicalSize);
    canvas.save();
    canvas.translate(bodyCenter.dx, bodyCenter.dy);
    canvas.rotate(-math.pi / 4);
    canvas.drawRRect(pinRect, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
  }

  /// 单圈光环：easeOut 从最小半径扩散到最大半径，同时透明度衰减到 0。
  void _drawRing(
    Canvas canvas,
    Offset center,
    double progress,
    Color color, {
    double? alpha,
    double? width,
    double? minRadius,
    double? maxRadius,
  }) {
    final eased = Curves.easeOut.transform(progress.clamp(0.0, 1.0));
    final radiusMin = minRadius ?? _minRadius;
    final radiusMax = maxRadius ?? _maxRadius;
    final radius = radiusMin + (radiusMax - radiusMin) * eased;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width ?? (3.2 - 1.2 * eased)
        ..color = color.withValues(alpha: alpha ?? (0.55 * (1 - eased))),
    );
  }

  @override
  bool shouldRepaint(covariant _MapPulseHaloPainter oldDelegate) =>
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.targets != targets ||
      oldDelegate.positions != positions ||
      oldDelegate.progressById != progressById;
}
