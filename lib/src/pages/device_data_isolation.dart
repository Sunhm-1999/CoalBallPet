// 设备数据缓存隔离：账号切换 / 解绑 / 退出分享时统一失效。
//
// 背景（2026-12-11）：同一台物理设备换绑到另一个账号后，服务端按设备所有者
// 过滤数据；App 侧不能让上一个账号或上一个绑定期间缓存的数据继续留在内存里。
//
// 这里只做“清缓存”，不改任何接口请求，也不做业务判断：
// 1. 失效所有按 license / deviceId 缓存的设备数据 Provider family；
// 2. 清 Flutter 图片缓存（事件抓图、视频封面、设备素材都走 ImageCache）；
// 3. 清设备 access token 缓存与“设备 → 关联宠物”缓存。
//
// 调用点：
// - `app.dart`：进入 `/auth`（退出登录 / 会话失效 / 换账号）与 `_handleSignedOut`；
// - `devices_page.dart`：解绑 / 退出分享成功（以及服务端返回设备已不存在）后；
// - `devices_page.dart`：添加设备成功后（同一 license 可能残留上一次绑定的状态）。
//
// 注意：本文件不写任何 UI，不涉及颜色 / 间距 / 字体 token；不要在这里加业务逻辑。

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../orders/ai_service_controller_notifier.dart';
import '../orders/cloud_service_controller_notifier.dart';
import '../orders/device_service_package_controller_notifier.dart';
import 'camera_motion_detection_controller_notifier.dart';
import 'camera_ai_controller_notifier.dart';
import 'camera_ai_focus_controller_notifier.dart';
import 'camera_ai_search_controller_notifier.dart';
import 'camera_ai_summary_controller_notifier.dart';
import 'camera_playback_controller_notifier.dart';
import 'camera_record_controller_notifier.dart';
import 'devices_camera_events_controller_notifier.dart';
import 'devices_camera_live_provider.dart';
import 'devices_collar_detail_controller_notifier.dart';
import 'devices_collar_fence_controller_notifier.dart';
import 'devices_collar_location_controller_notifier.dart';
import 'devices_collar_route_controller_notifier.dart';
import 'devices_collar_temperature_controller_notifier.dart';
import 'devices_feeder_plan_records_controller_notifier.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_records_controller_notifier.dart';
import 'devices_feeding_stats_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';
import 'devices_schedules_controller_notifier.dart';
import 'devices_smart_feeding_controller_notifier.dart';
import 'devices_smart_feeding_purchase_controller_notifier.dart';
import 'devices_water_level_controller_notifier.dart';

/// 失效所有设备数据缓存。
///
/// 只在“账号边界变化”或“设备绑定关系变化”时调用；正常页面进出依赖 provider
/// 自身的 `autoDispose`，不要在每个页面打开时清空，否则会反复丢缓存。
void invalidateDeviceDataCaches(ProviderContainer container) {
  _invalidateDeviceDataProviders(container);
  _clearImageCache();
  _clearDeviceGatewaySessionCache(container);
  _clearCollarAssociatedPetCache(container);
}

/// 设备数据 Provider family 全量失效。
///
/// Riverpod 3 的 `ProviderContainer.invalidate(Family)` 会一次失效整个 family
/// （见 riverpod 的 `ProviderContainer.invalidate`），所以不需要按 license 逐个找。
void _invalidateDeviceDataProviders(ProviderContainer container) {
  // 摄像头 / 事件 / AI / 回看。
  container.invalidate(cameraEventsStateProvider);
  container.invalidate(cameraAiStateProvider);
  container.invalidate(cameraAiFocusStateProvider);
  container.invalidate(cameraAiSearchStateProvider);
  container.invalidate(cameraAiSummaryStateProvider);
  container.invalidate(cameraRecordStateProvider);
  container.invalidate(cameraPlaybackStateProvider);
  container.invalidate(deviceCameraLiveStateProvider);
  container.invalidate(cameraMotionDetectionStateProvider);

  // 喂食器 / 饮水机 / 项圈数据。
  container.invalidate(feedingRecordsStateProvider);
  container.invalidate(feedingSummaryStateProvider);
  container.invalidate(feedingStatsStateProvider);
  container.invalidate(feederPlanRecordsStateProvider);
  container.invalidate(feederStorageStateProvider);
  container.invalidate(waterLevelStateProvider);
  container.invalidate(deviceSchedulesStateProvider);
  container.invalidate(smartFeedingStateProvider);
  container.invalidate(smartFeedingPurchaseStateProvider);
  container.invalidate(collarTemperatureStateProvider);
  // 项圈详情 / 定位 / 围栏 / 设置。
  container.invalidate(collarDetailTrackStateProvider);
  container.invalidate(collarActivityStatsStateProvider);
  container.invalidate(collarMapPreviewStateProvider);
  container.invalidate(collarFenceStateProvider);
  container.invalidate(collarLocationStateProvider);
  container.invalidate(collarRouteStateProvider);

  // 设备权益 / 套餐（按 license 缓存，换绑后必须重新按当前关系拉取）。
  container.invalidate(deviceServicePackageStateProvider);
  container.invalidate(aiServiceStateProvider);
  container.invalidate(cloudServiceStateProvider);
}

/// 清空 Flutter 图片缓存。
///
/// 设备事件抓图、云回看封面、设备卡素材都走 `NetworkImage` → `ImageCache`；
/// 换绑后旧的签名 URL 不会再次被新账号请求，但已经解码的像素仍可能留在内存里。
/// 这里直接整清（设备素材量不大，代价可接受；比按 URL 逐个 evict 更不容易漏）。
void _clearImageCache() {
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.clear();
  imageCache.clearLiveImages();
}

/// 清设备 gateway 的 access token 内存缓存。
void _clearDeviceGatewaySessionCache(ProviderContainer container) {
  container.read(deviceGatewayRepositoryProvider)?.clearSessionCache();
}

/// 清“设备 → 关联宠物”的内存缓存。
///
/// 该缓存按 deviceId 分键；换绑后 deviceId 会变，理论上不会命中旧值，但账号切换
/// 时主动清一次，避免任何旧账号的宠物对象继续被设备卡引用。
void _clearCollarAssociatedPetCache(ProviderContainer container) {
  container.read(collarAssociatedPetCacheProvider).clear();
}
