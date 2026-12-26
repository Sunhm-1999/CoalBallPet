import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../native_amap/native_amap_models.dart';
import '../network/pet_avatar_bytes_cache.dart';
import '../network/pet_avatar_thumb_repository.dart';
import 'pet_location_pin.dart';

/// 轨迹起点/终点原生 marker 的统一加载与构建。
///
/// 地图页统一使用，避免各页维护
/// 一套独立的「起点圆点 + 结束标签 + 宠物大头针」位图加载与 marker 构建
/// 逻辑；位图统一来自 [renderRouteStartDotIcon] / [renderRouteEndpointBadgeIcon]
/// / [renderPetLocationPinIcon]。
final class RouteEndpointMarkers {
  const RouteEndpointMarkers._({
    required this.showLabels,
    this.startIcon,
    this.endIcon,
  });

  /// 关闭路线终点标签时使用默认高德圆点（起点/终点语义色）。
  static const RouteEndpointMarkers plain = RouteEndpointMarkers._(
    showLabels: false,
  );

  final bool showLabels;

  final Uint8List? startIcon;

  final Uint8List? endIcon;

  /// 位图就绪（或无需位图）时方可构建 marker。
  bool get ready => !showLabels || (startIcon != null && endIcon != null);

  /// 取终点大头针的头像字节。
  ///
  /// 真实数据一律传 [endPetId]（走 `petAvatarThumbRepository`：只凭 petId 拿
  /// 192 档缩略图，与宠物列表 / 签名地址轮换解耦）；只有没有 petId 的**演示页**
  /// 才回退到 [endAvatarUrl] + [avatarCache]。
  static Future<Uint8List?> _avatarBytes({
    required PetAvatarThumbRepository? avatarThumbs,
    required String? endPetId,
    required PetAvatarBytesCache? avatarCache,
    required String? endAvatarUrl,
  }) async {
    final petId = endPetId?.trim() ?? '';
    if (petId.isNotEmpty && avatarThumbs != null) {
      return avatarThumbs.bytesFor(petId);
    }
    final url = endAvatarUrl?.trim() ?? '';
    if (url.isEmpty || avatarCache == null) return null;
    return avatarCache.load(url);
  }

  static Future<RouteEndpointMarkers> load({
    required double pixelRatio,
    required bool showLabels,
    PetAvatarThumbRepository? avatarThumbs,
    String? endPetId,
    PetAvatarBytesCache? avatarCache,
    String? endAvatarUrl,
    String endBadgeLabel = '结束',
  }) async {
    if (!showLabels) return plain;
    final startIcon = await renderRouteStartDotIcon(pixelRatio: pixelRatio);
    final avatarBytes = await _avatarBytes(
      avatarThumbs: avatarThumbs,
      endPetId: endPetId,
      avatarCache: avatarCache,
      endAvatarUrl: endAvatarUrl,
    );
    // 终点统一使用宠物大头针（无头像时渲染默认宠物大头针），保证「轨迹最后
    // 一次位置出现宠物大头针」与空轨迹设备定位大头针共用同一视觉；大头针
    // 渲染失败时兜底为「结束」标签。
    final endIcon =
        await renderPetLocationPinIcon(
          pixelRatio: pixelRatio,
          avatarBytes: avatarBytes,
        ) ??
        await renderRouteEndpointBadgeIcon(
          label: endBadgeLabel,
          pixelRatio: pixelRatio,
        );
    return RouteEndpointMarkers._(
      showLabels: true,
      startIcon: startIcon,
      endIcon: endIcon,
    );
  }

  /// 构建起点/终点 marker。
  ///
  /// [allPoints] 为完整轨迹（起点取首点），[visiblePoints] 为当前可见轨迹；
  /// 播放/拖动时终点大头针跟随已绘制的线路移动，前两个点尚未成线时隐藏
  /// 终点大头针，避免与起点标签重叠。
  ///
  /// [startTitle] / [endTitle] 是原生 marker 标题（用户可见，调用方按语言目录
  /// 传入；默认中文与既有输出逐字一致）。
  Set<NativeMarker> build({
    required List<NativeLatLng> allPoints,
    required List<NativeLatLng> visiblePoints,
    double? visibleCount,
    bool routeEndClickable = false,
    String startTitle = '起点',
    String endTitle = '终点',
  }) {
    if (!showLabels) {
      if (visiblePoints.isEmpty) return const <NativeMarker>{};
      return <NativeMarker>{
        NativeMarker(
          position: visiblePoints.first,
          hue: 120,
          title: startTitle,
          zIndex: 2,
        ),
        NativeMarker(
          position: visiblePoints.last,
          hue: 0,
          title: endTitle,
          zIndex: 2,
        ),
      };
    }
    final startIcon = this.startIcon;
    final endIcon = this.endIcon;
    // 位图尚未渲染完成时先不画标记，避免闪现默认圆点。
    if (startIcon == null || endIcon == null) return const <NativeMarker>{};
    final result = <NativeMarker>{
      NativeMarker(
        id: 'route-start',
        position: allPoints.first,
        iconBytes: startIcon,
        anchor: const Offset(0.5, 0.5),
        zIndex: 6,
        clickable: false,
      ),
    };
    final pinVisible = visibleCount == null || visibleCount >= 2;
    if (pinVisible) {
      result.add(
        NativeMarker(
          id: 'route-end',
          position: visiblePoints.last,
          iconBytes: endIcon,
          anchor: const Offset(0.5, 1.0),
          zIndex: 6,
          clickable: routeEndClickable,
        ),
      );
    }
    return result;
  }
}
