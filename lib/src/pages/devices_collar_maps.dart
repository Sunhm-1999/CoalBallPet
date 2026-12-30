// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:async';
import 'dart:math' as math;
import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_models.dart';
import '../native_amap/native_amap_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:csp_amap_flutter_map/csp_amap_flutter_map.dart';
import '../app/providers/infrastructure_providers.dart';
import '../device/device_map_position.dart';
import '../device/device_messages.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_location_pin.dart';
import 'devices_common.dart';
import 'devices_collar_common.dart';

import '../theme/pet_typography.dart';

class CollarCardMapLoading extends StatelessWidget {
  const CollarCardMapLoading({
    super.key,
    this.messages = const DeviceMessageCatalog.chinese(),
    this.backdrop = false,
  });

  /// 展示文案目录；不传时与改造前逐字一致（中文）。
  final DeviceMessageCatalog messages;

  /// 是否铺全 App 统一的「草坪插画 + 高斯模糊 + 暖白蒙层」页面底
  /// （[PetAppBackground]）。
  ///
  /// 用户口径 2026-10-26：「进入地图页面加载的时候……是个绿色的，应该就是使用当前的
  /// 图片加模糊的页面背景呀」——**整页场景**（地图 / 运动轨迹 / 安全围栏三个 tab，
  /// 以及独立打开的地图页）传 `true`，加载占位不再是一块 `collarCareMapColor` 绿底；
  /// 默认 `false` 保持首页设备卡片里那块小地图占位（贴卡片内、不适合铺整页插画）。
  final bool backdrop;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 2026-10-30 用户口径：「地图加载中上面的图标换为那个毛小球动画」，
          // 同轮追改「地图加载中和毛小球大一些」——原来那枚 26dp 的沙漏漫画图标
          // 换成常驻毛球（`MaoqiuButlerOrb`，4s 一轮眨眼 / 铃铛摆动）。64dp 画布里
          // 的主体约 49dp，文案同步从 11 放大到 14；上下留白由毛球自身的透明边界
          // 承担，所以图标与文案之间只留 4dp。
          const MaoqiuButlerOrb(
            size: 64,
            animationKeyPrefix: 'map-loading-orb',
          ),
          const SizedBox(height: 4),
          Text(
            messages.mapLoadingLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF8B7B72),
              fontSize: PetTextSize.body,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
    if (!backdrop) {
      return ColoredBox(color: collarCareMapColor, child: content);
    }
    return Stack(
      fit: StackFit.expand,
      children: [const PetAppBackground(paintBaseWhileLoading: false), content],
    );
  }
}

class CollarCardPositionMap extends ConsumerStatefulWidget {
  const CollarCardPositionMap({
    required this.position,
    required this.polygons,
    required this.circles,
    required this.petAvatarUrl,
    required this.pinIconBytes,
    required this.onMapTap,
    super.key,
  });

  final DeviceMapPosition? position;
  final Set<NativePolygon> polygons;
  final Set<NativeCircle> circles;
  final String? petAvatarUrl;
  final Uint8List? pinIconBytes;
  final VoidCallback? onMapTap;

  @override
  ConsumerState<CollarCardPositionMap> createState() =>
      _CollarCardPositionMapState();
}

class _CollarCardPositionMapState extends ConsumerState<CollarCardPositionMap> {
  NativeAmapController? _controller;

  /// 平台视图还没创建时收到的镜头目标（位置在创建前就变过）。
  NativeLatLng? _pendingCameraTarget;

  @override
  void didUpdateWidget(covariant CollarCardPositionMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_samePosition(oldWidget.position, widget.position)) return;
    _moveCameraTo(widget.position);
  }

  bool _samePosition(DeviceMapPosition? a, DeviceMapPosition? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.latitude == b.latitude &&
        a.longitude == b.longitude &&
        a.source == b.source;
  }

  /// 卡片位置被后台刷新时（设备第一条上报到达 / 地图页关闭后重读）把镜头跟上。
  ///
  /// Android 平台视图的 `updateMap` 只增删覆盖物、**不动镜头**：镜头不跟的话，
  /// 新位置的大头针会直接跑到画面外，卡片看起来像「没有位置」或者仍停在
  /// 手机定位兜底的城市，和刚看过的地图页再次对不上。
  void _moveCameraTo(DeviceMapPosition? position) {
    final target = position == null
        ? collarAmapFallbackTarget
        : NativeLatLng(position.latitude, position.longitude);
    final controller = _controller;
    if (controller == null) {
      _pendingCameraTarget = target;
      return;
    }
    unawaited(_moveCameraSafely(controller, target));
  }

  Future<void> _moveCameraSafely(
    NativeAmapController controller,
    NativeLatLng target,
  ) async {
    try {
      await controller.moveTo(target, zoom: collarAmapFallbackZoom);
    } on Object {
      // 平台视图刚好被重建 / 销毁：下一次创建会带上最新位置，忽略即可。
    }
  }

  @override
  Widget build(BuildContext context) {
    final position = widget.position;
    // 设备与手机都拿不到定位时，卡片小地图与地图页 / 轨迹页落在同一个
    // 兜底视野（[collarAmapFallbackTarget] / [collarAmapFallbackZoom]）。
    final target = position == null
        ? collarAmapFallbackTarget
        : NativeLatLng(position.latitude, position.longitude);
    // 镜头可以落到手机位置做兜底，但宠物大头针只能画在设备真实上报点上：
    // `source == phone` 表示设备还没有任何定位，把毛球头像钉在用户手机上
    // 会被读成「毛球就在我旁边」。
    final devicePosition =
        position?.source == DeviceMapPositionSource.deviceLastReport
        ? position
        : null;
    final hasPosition = devicePosition != null;
    // 测试环境 / 非移动端 / 地图能力关闭都走静态预览，不创建地图 SDK。
    // 注意顺序：`collarShouldUseAmap` 先短路，预览环境不会去读 ProviderScope。
    if (!collarShouldUseAmap || !ref.watch(amapAvailableProvider)) {
      return ColoredBox(
        color: collarCareMapColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(
              child: CustomPaint(painter: CollarMapPainter()),
            ),
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('devices-live-collar'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onMapTap,
                child: const SizedBox.expand(),
              ),
            ),
            if (hasPosition)
              Center(
                child: PetLocationPin(size: 32, avatarUrl: widget.petAvatarUrl),
              ),
          ],
        ),
      );
    }
    AMapInitializer.init(context, apiKey: collarAmapApiKey);
    AMapInitializer.updatePrivacyAgree(collarAmapPrivacyStatement);
    return Stack(
      fit: StackFit.expand,
      children: [
        NativeAmapWidget(
          initialCameraPosition: NativeCameraPosition(
            target: target,
            zoom: collarAmapFallbackZoom,
          ),
          options: const NativeAmapOptions(
            buildingsEnabled: true,
            compassEnabled: false,
            labelsEnabled: true,
            scaleEnabled: false,
            // 卡片上的地图是**预览**：原生地图层不接收拖动 / 缩放 / 旋转。
            //
            // 原来这里把手势全开着，手指一落在卡片上就被原生地图当成拖动接走，
            // 「点一下卡片 → 进项圈设备页」十次里有几次不响应；用户口径 2026-10-23：
            // 「项圈设备的热区有问题，我点击地图怎么没有进入项圈设备页面」。
            scrollGesturesEnabled: false,
            zoomGesturesEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            touchPoiEnabled: false,
            trafficEnabled: true,
            myLocationEnabled: false,
            // 不交互的预览用 2fps 就够，不跟手也就不需要满帧重绘。
            renderFps: 2,
          ),
          polygons: widget.polygons,
          circles: widget.circles,
          // 点击统一由上面那层透明热区接：原生地图不参与手势，避免两套命中互相抢。
          onMapTap: null,
          onMapCreated: (controller) {
            _controller = controller;
            final pending = _pendingCameraTarget;
            if (pending == null) return;
            _pendingCameraTarget = null;
            unawaited(_moveCameraSafely(controller, pending));
          },
          markers: devicePosition == null
              ? const <NativeMarker>{}
              : <NativeMarker>{
                  NativeMarker(
                    position: NativeLatLng(
                      devicePosition.latitude,
                      devicePosition.longitude,
                    ),
                    zIndex: 5,
                    iconBytes: widget.pinIconBytes,
                    clickable: false,
                  ),
                },
        ),
        // 整张卡片一个热区：点地图任意位置都进项圈设备页（详情的地图 tab）。
        // 与静态图分支同一枚 key，两条分支互斥。
        if (widget.onMapTap != null)
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('devices-live-collar'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onMapTap,
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }
}

class CollarMapPainter extends CustomPainter {
  const CollarMapPainter({this.tall = false, this.detail = false});

  final bool tall;
  final bool detail;

  @override
  void paint(Canvas canvas, Size size) {
    if (detail) {
      _paintDetailMap(canvas, size);
      return;
    }
    final source = tall ? const Size(350, 270) : const Size(350, 154);
    canvas.save();
    canvas.scale(size.width / source.width, size.height / source.height);
    canvas.drawRect(
      Offset.zero & source,
      Paint()..color = tall ? const Color(0xFFE7EEE5) : const Color(0xFFE7ECE6),
    );
    final land = Paint()
      ..color = tall ? const Color(0xFFD4E1D2) : const Color(0xFFD4E0D2);
    final regions = tall
        ? <Path>[
            Path()..addPolygon(const [
              Offset(0, 0),
              Offset(105, 0),
              Offset(127, 66),
              Offset(71, 110),
              Offset(0, 110),
            ], true),
            Path()..addPolygon(const [
              Offset(160, 0),
              Offset(263, 0),
              Offset(247, 76),
              Offset(168, 86),
            ], true),
            Path()..addPolygon(const [
              Offset(292, 0),
              Offset(350, 0),
              Offset(350, 105),
              Offset(284, 88),
            ], true),
            Path()..addPolygon(const [
              Offset(0, 178),
              Offset(72, 143),
              Offset(136, 270),
              Offset(0, 270),
            ], true),
            Path()..addPolygon(const [
              Offset(163, 142),
              Offset(239, 121),
              Offset(281, 270),
              Offset(184, 270),
            ], true),
            Path()..addPolygon(const [
              Offset(290, 148),
              Offset(350, 139),
              Offset(350, 270),
              Offset(262, 270),
            ], true),
          ]
        : <Path>[
            Path()..addPolygon(const [
              Offset(0, 0),
              Offset(88, 0),
              Offset(104, 39),
              Offset(63, 64),
              Offset(0, 64),
            ], true),
            Path()..addPolygon(const [
              Offset(132, 0),
              Offset(230, 0),
              Offset(218, 45),
              Offset(144, 48),
            ], true),
            Path()..addPolygon(const [
              Offset(272, 0),
              Offset(350, 0),
              Offset(350, 65),
              Offset(304, 57),
            ], true),
            Path()..addPolygon(const [
              Offset(0, 103),
              Offset(62, 85),
              Offset(107, 154),
              Offset(0, 154),
            ], true),
            Path()..addPolygon(const [
              Offset(130, 82),
              Offset(208, 72),
              Offset(234, 154),
              Offset(149, 154),
            ], true),
            Path()..addPolygon(const [
              Offset(272, 89),
              Offset(350, 85),
              Offset(350, 154),
              Offset(255, 154),
            ], true),
          ];
    for (final region in regions) {
      canvas.drawPath(region, land);
    }
    final mainRoad = Path();
    final crossRoad = Path();
    if (tall) {
      mainRoad.moveTo(-20, 144);
      mainRoad.cubicTo(54, 123, 105, 52, 184, 79);
      mainRoad.cubicTo(263, 106, 275, 187, 372, 158);
      crossRoad.moveTo(131, -20);
      crossRoad.cubicTo(150, 48, 137, 108, 152, 170);
      crossRoad.cubicTo(167, 232, 217, 253, 230, 288);
    } else {
      mainRoad.moveTo(-12, 87);
      mainRoad.cubicTo(61, 74, 87, 28, 151, 43);
      mainRoad.cubicTo(215, 58, 263, 121, 368, 95);
      crossRoad.moveTo(107, -13);
      crossRoad.cubicTo(99, 49, 137, 94, 152, 167);
    }
    canvas.drawPath(
      mainRoad,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = tall ? 24 : 19
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      crossRoad,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = tall ? 17 : 14
        ..strokeCap = StrokeCap.round,
    );
    if (tall) {
      final fence = Path()
        ..addOval(Rect.fromCircle(center: const Offset(195, 126), radius: 68));
      final fencePaint = Paint()
        ..color = const Color(0xFFB9D6BA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      for (final metric in fence.computeMetrics()) {
        var distance = 0.0;
        while (distance < metric.length) {
          canvas.drawPath(
            metric.extractPath(distance, math.min(distance + 7, metric.length)),
            fencePaint,
          );
          distance += 14;
        }
      }
      final landmarkPaint = Paint()..color = const Color(0xFF9BB99E);
      for (final landmark in const [
        (center: Offset(45, 46), radius: 6.0),
        (center: Offset(82, 210), radius: 7.0),
        (center: Offset(300, 58), radius: 6.0),
        (center: Offset(305, 220), radius: 8.0),
      ]) {
        canvas.drawCircle(landmark.center, landmark.radius, landmarkPaint);
      }
    } else {
      final edgePaint = Paint()
        ..color = const Color(0xFFC9D6CD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(mainRoad, edgePaint);
      canvas.drawPath(crossRoad, edgePaint..strokeWidth = 1.5);
      final route = Path()
        ..moveTo(90, 39)
        ..cubicTo(129, 47, 155, 42, 178, 63)
        ..cubicTo(201, 84, 213, 88, 232, 78);
      canvas.drawPath(
        route,
        Paint()
          ..color = const Color(0xFF4397F7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  void _paintDetailMap(Canvas canvas, Size size) {
    const source = Size(350, 260);
    final scale = math.max(
      size.width / source.width,
      size.height / source.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - source.width * scale) / 2,
      (size.height - source.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.drawRect(
      Offset.zero & source,
      Paint()..color = const Color(0xFFE7ECE6),
    );
    final land = Paint()..color = const Color(0xFFD4E0D2);
    final regions = <Path>[
      Path()
        ..moveTo(0, 0)
        ..lineTo(88, 0)
        ..lineTo(104, 55)
        ..lineTo(63, 90)
        ..lineTo(0, 90)
        ..close(),
      Path()
        ..moveTo(132, 0)
        ..lineTo(230, 0)
        ..lineTo(218, 72)
        ..lineTo(144, 77)
        ..close(),
      Path()
        ..moveTo(272, 0)
        ..lineTo(350, 0)
        ..lineTo(350, 94)
        ..lineTo(304, 83)
        ..close(),
      Path()
        ..moveTo(0, 169)
        ..lineTo(62, 142)
        ..lineTo(107, 260)
        ..lineTo(0, 260)
        ..close(),
      Path()
        ..moveTo(130, 132)
        ..lineTo(208, 115)
        ..lineTo(234, 260)
        ..lineTo(149, 260)
        ..close(),
      Path()
        ..moveTo(272, 145)
        ..lineTo(350, 138)
        ..lineTo(350, 260)
        ..lineTo(255, 260)
        ..close(),
    ];
    for (final region in regions) {
      canvas.drawPath(region, land);
    }

    final mainRoad = Path()
      ..moveTo(-12, 136)
      ..cubicTo(61, 114, 87, 47, 151, 70)
      ..cubicTo(215, 93, 263, 196, 368, 154);
    final leftRoad = Path()
      ..moveTo(107, -13)
      ..cubicTo(99, 90, 137, 165, 152, 273);
    final rightRoad = Path()
      ..moveTo(257, -10)
      ..cubicTo(236, 69, 240, 163, 265, 273);
    final roadPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(mainRoad, roadPaint..strokeWidth = 24);
    canvas.drawPath(leftRoad, roadPaint..strokeWidth = 18);
    canvas.drawPath(rightRoad, roadPaint..strokeWidth = 17);
    final edgePaint = Paint()
      ..color = const Color(0xFFC9D6CD)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(mainRoad, edgePaint..strokeWidth = 2.5);
    canvas.drawPath(leftRoad, edgePaint..strokeWidth = 2);
    canvas.drawPath(rightRoad, edgePaint);

    final route = Path()
      ..moveTo(90, 64)
      ..cubicTo(129, 77, 155, 69, 178, 104)
      ..cubicTo(201, 139, 213, 146, 232, 129);
    final routePaint = Paint()
      ..color = const Color(0xFF4397F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final metric in route.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + 4, metric.length)),
          routePaint,
        );
        distance += 13;
      }
    }
    canvas.drawCircle(
      const Offset(90, 64),
      7,
      Paint()..color = const Color(0xFFF6CF68),
    );
    canvas.drawCircle(
      const Offset(90, 64),
      7,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawCircle(
      const Offset(232, 129),
      8,
      Paint()..color = const Color(0xFF4397F7),
    );
    canvas.drawCircle(
      const Offset(232, 129),
      8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CollarMapPainter oldDelegate) {
    return oldDelegate.tall != tall || oldDelegate.detail != detail;
  }
}
