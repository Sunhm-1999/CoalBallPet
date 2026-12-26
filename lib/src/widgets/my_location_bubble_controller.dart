import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../native_amap/native_amap_models.dart';
import 'map_location_bubble.dart';

/// 地图大头针位置气泡控制器：点按标记时切换展示/收起地址气泡（先显示
/// 加载占位，逆地理编码完成后替换为地址文本）。
///
/// 毛球运动健康、运动轨迹、项圈实时定位三个地图页共用同一套交互；
/// 同时管理两类标记气泡：
/// - 「我的」定位气泡（[myLocationBubble]）：**默认收起**（地图上只保留手机位置
///   圆点），只有用户点按该圆点时才展开地址文字，再点一次收起；
/// - 宠物大头针气泡（[petLocationBubble]）：点按宠物大头针切换，地图页
///   拿到 GPS 数据后默认展开，运动轨迹页默认收起。
///
/// 页面只需持有对应气泡字段并把它传入地图组件的 `locationBubbles`，
/// 再把标记点击与气泡收起回调接到 [toggleMyLocationBubble] /
/// [hideMyLocationBubble] / [togglePetLocationBubble] /
/// [hidePetLocationBubble]。
mixin MyLocationBubbleController<T extends StatefulWidget> on State<T> {
  MapLocationBubbleData? myLocationBubble;
  int _myLocationBubbleGeneration = 0;

  /// 宠物大头针上方的位置气泡（默认收起；地图页拿到 GPS 数据后由页面
  /// 主动调用 [showPetLocationBubble] 展开）。
  MapLocationBubbleData? petLocationBubble;
  int _petLocationBubbleGeneration = 0;

  /// 点按「我的」标记：已有气泡则收起，否则解析地址后展示。
  Future<void> toggleMyLocationBubble({
    required String markerId,
    required NativeLatLng? position,
    required WidgetRef ref,
    required Color color,
    bool showNavigate = true,
  }) async {
    if (myLocationBubble != null) {
      hideMyLocationBubble();
      return;
    }
    await showMyLocationBubble(
      markerId: markerId,
      position: position,
      ref: ref,
      color: color,
      showNavigate: showNavigate,
    );
  }

  /// 展示「我的」位置气泡（已展示时不重复弹出）。
  ///
  /// 只在用户点按「我的」圆点后由 [toggleMyLocationBubble] 调用：三个地图页
  /// 都**不再自动展开**「我的」气泡（避免进入页面就被地址文字挡住地图），
  /// 因此这里不需要"自动展示"语义。
  Future<void> showMyLocationBubble({
    required String markerId,
    required NativeLatLng? position,
    required WidgetRef ref,
    required Color color,
    bool showNavigate = true,
  }) async {
    if (position == null) return;
    if (myLocationBubble != null) return;
    _myLocationBubbleGeneration++;
    final generation = _myLocationBubbleGeneration;
    final messages = ref.read(commonMessagesProvider);
    setState(() {
      myLocationBubble = MapLocationBubbleData(
        markerId: markerId,
        position: position,
        text: messages.gettingLocation,
        color: color,
        showNavigate: showNavigate,
      );
    });
    final result = await ref
        .read(activityReverseGeocoderProvider)
        .geocode(latitude: position.latitude, longitude: position.longitude);
    if (!mounted || generation != _myLocationBubbleGeneration) return;
    final text = result.formattedAddress ?? result.city;
    if (text == null || text.trim().isEmpty) {
      setState(() => myLocationBubble = null);
      return;
    }
    setState(() {
      myLocationBubble = myLocationBubble?.copyWith(text: text.trim());
    });
  }

  /// 收起「我的」位置气泡；同时使进行中的地址解析结果失效。
  void hideMyLocationBubble() {
    _myLocationBubbleGeneration++;
    setState(() => myLocationBubble = null);
  }

  /// 点按宠物大头针：已有气泡则收起，否则解析地址后展示。
  ///
  /// [fallbackText] 为空时用通用目录的「毛球当前位置」（中文默认逐字不变）。
  Future<void> togglePetLocationBubble({
    required String markerId,
    required NativeLatLng? position,
    required WidgetRef ref,
    required Color color,
    String? fallbackText,
    double offsetAboveAnchor = 6,
    bool showNavigate = true,
  }) async {
    if (petLocationBubble != null) {
      hidePetLocationBubble();
      return;
    }
    await showPetLocationBubble(
      markerId: markerId,
      position: position,
      ref: ref,
      color: color,
      fallbackText: fallbackText,
      offsetAboveAnchor: offsetAboveAnchor,
      showNavigate: showNavigate,
    );
  }

  /// 展示宠物大头针位置气泡（已展示时不重复弹出）；用于拿到 GPS 数据后
  /// 默认展开地址气泡。与「我的」气泡不同：逆地理编码失败时保留气泡，
  /// 使用 [fallbackText] 兜底，不因地址解析失败而收起。
  ///
  /// [fallbackText] 为空时用通用目录的「毛球当前位置」（中文默认逐字不变）。
  Future<void> showPetLocationBubble({
    required String markerId,
    required NativeLatLng? position,
    required WidgetRef ref,
    required Color color,
    String? fallbackText,
    double offsetAboveAnchor = 6,
    bool showNavigate = true,
  }) async {
    if (position == null) return;
    if (petLocationBubble != null) return;
    _petLocationBubbleGeneration++;
    final generation = _petLocationBubbleGeneration;
    final messages = ref.read(commonMessagesProvider);
    final resolvedFallback = fallbackText ?? messages.petCurrentLocation;
    setState(() {
      petLocationBubble = MapLocationBubbleData(
        markerId: markerId,
        position: position,
        text: messages.gettingLocation,
        color: color,
        offsetAboveAnchor: offsetAboveAnchor,
        showNavigate: showNavigate,
      );
    });
    final result = await ref
        .read(activityReverseGeocoderProvider)
        .geocode(latitude: position.latitude, longitude: position.longitude);
    if (!mounted || generation != _petLocationBubbleGeneration) return;
    final text = result.formattedAddress ?? result.city;
    setState(() {
      petLocationBubble = petLocationBubble?.copyWith(
        text: text == null || text.trim().isEmpty
            ? resolvedFallback
            : text.trim(),
      );
    });
  }

  /// 收起宠物大头针位置气泡；同时使进行中的地址解析结果失效。
  void hidePetLocationBubble() {
    _petLocationBubbleGeneration++;
    setState(() => petLocationBubble = null);
  }
}
