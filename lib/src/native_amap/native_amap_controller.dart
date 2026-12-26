import 'dart:async';

import 'package:flutter/services.dart';

import 'native_amap_models.dart';

/// 原生高德地图控制器：镜头控制 + 坐标投影。
///
/// [onCameraMoved] 在相机移动（含手势拖动与程序化 moveCamera）期间持续
/// 触发，用于把地图上的脉冲光晕同步到屏幕坐标；[toScreenLocation] 把
/// 经纬度换算为相对地图视图左上角的逻辑像素坐标（与 Flutter 覆盖层同坐标
/// 系），Android/iOS 返回单位保持一致。
abstract class NativeAmapController {
  Future<void> moveTo(
    NativeLatLng target, {
    double? zoom,
    bool animated = true,
    int duration = 250,
  });

  Future<void> moveToBounds(
    NativeLatLng southwest,
    NativeLatLng northeast, {
    double padding = 72,
    bool animated = true,
    int duration = 250,
  });

  /// 相机移动/变化事件流（事件本身不带数据，收到后需重新投影）。
  Stream<void> get onCameraMoved;

  /// 截取当前地图画面（PNG 字节）。
  ///
  /// 仅 Android 平台视图支持；不支持时返回 null，调用方按“不冻结”处理。
  Future<Uint8List?> captureScreenShot();

  /// 读取当前相机位置（中心点 + zoom/bearing/tilt）。
  ///
  /// 仅 Android 平台视图支持；不支持时返回 null。
  Future<NativeCameraPosition?> currentCameraPosition();

  /// 把 [point] 投影为地图视图内的逻辑像素坐标。
  Future<Offset> toScreenLocation(NativeLatLng point);

  Future<void> dispose();
}

class NativeAmapMethodChannelController extends NativeAmapController {
  NativeAmapMethodChannelController({required this.mapId});

  final int mapId;
  final StreamController<void> _cameraMovedController =
      StreamController<void>.broadcast();

  MethodChannel get _channel => MethodChannel('native_amap_$mapId');

  @override
  Stream<void> get onCameraMoved => _cameraMovedController.stream;

  /// 原生侧相机变化事件到达时由平台视图调用。
  void notifyCameraMoved() {
    if (!_cameraMovedController.isClosed) {
      _cameraMovedController.add(null);
    }
  }

  @override
  Future<Uint8List?> captureScreenShot() async {
    try {
      return await _channel.invokeMethod<Uint8List>('screenShot');
    } on Object {
      return null;
    }
  }

  @override
  Future<NativeCameraPosition?> currentCameraPosition() async {
    try {
      final raw = await _channel.invokeListMethod<num>('getCameraPosition');
      if (raw == null || raw.length < 5) return null;
      return NativeCameraPosition(
        target: NativeLatLng(raw[0].toDouble(), raw[1].toDouble()),
        zoom: raw[2].toDouble(),
        bearing: raw[3].toDouble(),
        tilt: raw[4].toDouble(),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<Offset> toScreenLocation(NativeLatLng point) async {
    final raw = await _channel.invokeListMethod<num>(
      'toScreenLocation',
      point.toJson(),
    );
    if (raw == null || raw.length < 2) return Offset.zero;
    return Offset(raw[0].toDouble(), raw[1].toDouble());
  }

  @override
  Future<void> moveTo(
    NativeLatLng target, {
    double? zoom,
    bool animated = true,
    int duration = 250,
  }) {
    return _channel.invokeMethod<void>('moveTo', <String, dynamic>{
      'target': target.toJson(),
      'zoom': ?zoom,
      'animated': animated,
      'duration': duration,
    });
  }

  @override
  Future<void> moveToBounds(
    NativeLatLng southwest,
    NativeLatLng northeast, {
    double padding = 72,
    bool animated = true,
    int duration = 250,
  }) {
    return _channel.invokeMethod<void>('moveToBounds', <String, dynamic>{
      'southwest': southwest.toJson(),
      'northeast': northeast.toJson(),
      'padding': padding,
      'animated': animated,
      'duration': duration,
    });
  }

  @override
  Future<void> dispose() async {
    try {
      await _channel.invokeMethod<void>('dispose');
    } on Object {
      // 视图已销毁时忽略，仅清理本侧资源。
    } finally {
      await _cameraMovedController.close();
    }
  }
}
