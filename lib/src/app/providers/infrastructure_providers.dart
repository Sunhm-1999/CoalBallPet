import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../in_flight_task.dart';
import 'package:http/http.dart' as http;

import '../../activity/activity_api.dart';
import '../../activity/activity_amap_config.dart';
import '../../activity/activity_location_service.dart';
import '../../activity/activity_repository.dart';
import '../../activity/activity_reverse_geocoder.dart';
import '../../config/app_log.dart';
import '../../config/remote_feature_flags.dart';
import '../../auth/auth_account_api.dart';
import '../../auth/auth_api.dart';
import '../../auth/auth_repository.dart';
import '../app_link_source.dart';
import '../../auth/authenticated_api_client.dart';
import '../../auth/session_restorer.dart';
import '../../auth/session_store.dart';
import '../../network/network_reachability_controller_notifier.dart';
import '../../network/pet_avatar_thumb_repository.dart';
import '../../network/startup_network_warmup.dart';
import '../../device/ble_device_scanner.dart';
import '../../device/camera_ai_api.dart';
import '../../device/camera_ai_repository.dart';
import '../../device/camera_event_api.dart';
import '../../device/camera_event_repository.dart';
import '../../device/camera_record_api.dart';
import '../../device/camera_record_repository.dart';
import '../../device/device_api.dart';
import '../../device/device_control_api.dart';
import '../../device/device_control_repository.dart';
import '../../device/device_gateway_api.dart';
import '../../device/device_gateway_repository.dart';
import '../../device/device_provision_region.dart';
import '../../device/device_repository.dart';
import '../../device/device_temperature_api.dart';
import '../../device/device_temperature_repository.dart';
import '../../device/feeding_record_api.dart';
import '../../device/feeding_record_repository.dart';
import '../../device/feeding_stats_api.dart';
import '../../device/feeding_stats_repository.dart';
import '../../device/feed_voice_api.dart';
import '../../device/feed_voice_repository.dart';
import '../../device/smart_feeding_api.dart';
import '../../device/smart_feeding_repository.dart';
import '../../device/camera_ptz_api.dart';
import '../../device/camera_ptz_repository.dart';
import '../../first_use/first_use_api.dart';
import '../../first_use/first_use_repository.dart';
import '../../home/home_api.dart';
import '../../home/home_pet_like_api.dart';
import '../../home/home_pet_like_repository.dart';
import '../../home/home_repository.dart';
import '../../happy_time/happy_time_api.dart';
import '../../happy_time/happy_time_repository.dart';
import '../../media/system_gallery_saver.dart';
import '../../native_amap/native_amap_config.dart';
import '../../network/api_client.dart';
import '../../network/api_transport.dart';
import '../../network/api_transport_types.dart';
import '../../orders/ai_service_api.dart';
import '../../orders/ai_service_repository.dart';
import '../../orders/device_service_package_api.dart';
import '../../orders/device_service_package_repository.dart';
import '../../orders/orders_api.dart';
import '../../orders/orders_repository.dart';
import '../../payments/payment_gateway.dart';
import '../../payments/iap_gateway.dart';
import '../../pet_share/pet_share_api.dart';
import '../../pet_share/pet_share_mobile_scanner.dart';
import '../../pet_share/pet_share_repository.dart';
import '../../pet_share/pet_share_scanner.dart';
import '../../privacy_consent_store.dart';
import '../../realtime/pet_motion_mqtt_session.dart';
import '../../realtime/pet_motion_realtime_api.dart';
import '../../store_task/amap_place_api.dart';
import '../../store_task/nearby_store_search_notifier.dart';
import '../../store_task/store_task_repository.dart';
import '../../store_task/store_task_api.dart';
import 'app_foreground_provider.dart';
import 'app_info_providers.dart';
import 'app_providers.dart';
import 'pet_age_stage_providers.dart';

final appClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 添加设备链路的 BLE 扫描器工厂（「添加设备」页与新人绑定向导两条入口共用）。
///
/// 生产装配给的是真扫广播的 [FlutterBluePlusBleDeviceScanner]；页面测试用
/// `overrideWithValue` 注入替身。放在基础设施集合而不是某一条入口的控制器里：
/// 两条入口都要起真扫描，只有候选怎么用不同。
final deviceAddBleDeviceScannerFactoryProvider =
    Provider<BleDeviceScanner Function()>(
      (ref) => FlutterBluePlusBleDeviceScanner.new,
    );

/// 手机侧安装地区解析器（设备配网二维码 `c` / `z` 的来源）。
///
/// 生产装配读系统时区与区域设置；预览 / 页面测试可 `overrideWithValue` 注入
/// 固定地区，避免触碰 `flutter_timezone` 的平台通道。
final deviceProvisionRegionResolverProvider =
    Provider<DeviceProvisionRegionResolver>(
      (ref) => const SystemDeviceProvisionRegionResolver(),
    );

final activityLocationServiceProvider = Provider<ActivityLocationService>(
  (ref) => const ActivityLocationService(),
);

/// 高德逆地理编码（坐标 → 中文地址描述）。
///
/// §7.4：注入**共享** `http.Client`——此前 provider 返回 `client == null` 的
/// const 实例，每次 `geocode()` 都新建并关闭 client（零连接复用、每次新 TLS）；
/// client 随 Provider 释放。超时由 [AppConfig.reverseGeocodeTimeout] 提供
/// （默认 6s，与分层前一致）。
final activityReverseGeocoderProvider = Provider<ActivityReverseGeocoder>((
  ref,
) {
  // 地图能力开关关闭时返回不联网的禁用实例：所有调用点照常拿结果（空结果），
  // 但绝不发请求，页面不需要各自判断开关（唯一闸门）。
  if (!ref.watch(mapEnabledProvider)) {
    return const ActivityReverseGeocoder(enabled: false);
  }
  final client = http.Client();
  ref.onDispose(client.close);
  return ActivityReverseGeocoder(
    client: client,
    timeout: ref.watch(appConfigProvider).reverseGeocodeTimeout,
  );
});

/// 高德周边检索（`restapi.amap.com/v3/place/around`）：护理页「附近门店」的真实商家。
///
/// 与逆地理同一套装配：注入**共享** `http.Client`，client 随 Provider 释放；
/// 文案与业务组装在 `nearby_store_search_notifier.dart`，页面不直接触网（AGENTS §36）。
/// 后端若改为经网关代理高德，只需在这里换装配。
final amapPlaceApiProvider = Provider<AmapPlaceApi>((ref) {
  // 同上：地图开关关闭时给一个不联网的实例，检索统一返回空列表。
  if (!ref.watch(mapEnabledProvider)) {
    return const AmapPlaceApi(enabled: false);
  }
  final client = http.Client();
  ref.onDispose(client.close);
  return AmapPlaceApi(client: client);
});

/// 高德周边检索控制器：关键词即 family 参数（护理项关键词见 `amapNearbyKeywordsFor`，
/// 宠物学校关键词见 `petSchoolNearbyKeywords`）。
///
/// 检索由页面在取得手机定位后触发；**同一关键词的服务共享结果**（如「梳毛」与
/// 「剪指甲」都用宠物美容），翻页回来不重复请求。动作学习页「周边宠物学校」与
/// 护理页「附近门店」共用这一份实现（AGENTS §56）。
final nearbyStoreSearchProvider =
    NotifierProvider.family<
      NearbyStoreSearchNotifier,
      NearbyStoreSearchState,
      String
    >(NearbyStoreSearchNotifier.new);

/// 跨页面共享的手机定位（AsyncValue 版）：护理页「附近门店」与动作学习页
/// 「周边宠物学校」都先取一次定位，再按坐标检索附近商家。
///
/// 与 [myLocationProvider] 的分工：地图类页面只要一个坐标快照（无定位即静默跳过），
/// 这两处「附近商家」列表还要把**正在定位 / 未取得定位**渲染给用户，因此这里用
/// `AsyncValue` 表达，并带一条兜底时限（权限弹窗无人应答、插件回调丢失时同样收口
/// 成「未取得定位」，不会无限停在「正在获取位置」）。
final phoneLocationProvider =
    NotifierProvider<PhoneLocationNotifier, AsyncValue<PhoneLocationSnapshot?>>(
      PhoneLocationNotifier.new,
    );

final class PhoneLocationNotifier
    extends Notifier<AsyncValue<PhoneLocationSnapshot?>> {
  PhoneLocationNotifier([this.deadline = const Duration(seconds: 15)]);

  /// 定位链路的兜底时限：系统权限弹窗无人应答、插件回调丢失等情况下也要在该
  /// 时限内收口成「未取得定位」，不能让「附近门店 / 周边宠物学校」永远停在
  /// 「正在获取位置」（2026-09-21 用户口径）。测试注入更短的值。
  final Duration deadline;

  bool _disposed = false;
  int _generation = 0;

  @override
  AsyncValue<PhoneLocationSnapshot?> build() {
    ref.onDispose(() {
      _disposed = true;
      _generation++;
    });
    return const AsyncData(null);
  }

  /// 取一次手机定位。
  ///
  /// [requestPermission] 默认 false：**只静默检查权限，不弹系统权限框**。
  /// vivo 审核（场景 7）口径见 [ActivityLocationService.ensureLocationAccess]；
  /// 只有用户点的「定位门店 / 重试」等主动动作才传 true。
  Future<void> refresh({bool requestPermission = false}) async {
    if (_disposed || state.isLoading) return;
    final generation = ++_generation;
    state = const AsyncLoading();
    try {
      final location = await ref
          .read(activityLocationServiceProvider)
          .getCurrentPhoneLocation(requestPermission: requestPermission)
          .timeout(deadline, onTimeout: () => null);
      if (_disposed || generation != _generation) return;
      state = AsyncData(location);
    } on Object catch (error, stack) {
      if (_disposed || generation != _generation) return;
      state = AsyncError(error, stack);
    }
  }
}

/// 跨地图页面共享的手机定位快照（我的定位）。
///
/// [MyLocationNotifier.refresh] 显式触发定位获取；测试环境与 Web 平台
/// 通过 [ActivityLocationService.shouldAttemptPhoneLocation] 自动跳过。
final myLocationProvider =
    NotifierProvider<MyLocationNotifier, PhoneLocationSnapshot?>(
      MyLocationNotifier.new,
    );

class MyLocationNotifier extends Notifier<PhoneLocationSnapshot?> {
  /// 在飞的定位请求（在飞合并，实现见 `app/in_flight_task.dart`）。
  ///
  /// 三个页面（定位 / 运动健康 / 演示地图）各自起 10s 定时器且主 Tab 保活，
  /// 同一窗口会并发调用 [refresh]；定位 + 逆地理编码链路是秒级，此前会同时
  /// 跑 2 次定位与 2 次逆地理。合并后同一刻只跑一条链路。
  final InFlightTask<void> _refreshTask = InFlightTask<void>();

  @override
  PhoneLocationSnapshot? build() {
    _refreshTask.clear();
    return null;
  }

  /// 取一次「我的定位」。
  ///
  /// [requestPermission] 默认 false（被动链路：进入地图页、10s 定时刷新）；
  /// 用户点「我的定位」按钮时必须显式传 true，否则首次使用永远不会弹系统授权框。
  Future<void> refresh({bool requestPermission = false}) =>
      _refreshTask.run(() => _refresh(requestPermission: requestPermission));

  Future<void> _refresh({bool requestPermission = false}) async {
    final service = ref.read(activityLocationServiceProvider);
    if (!service.shouldAttemptPhoneLocation) return;
    final access = await service.ensureLocationAccess(
      requestPermission: requestPermission,
    );
    if (!access.isReady) return;
    final position = await service.getCurrentPhoneLocation();
    // 值未变化时不写入：`PhoneLocationSnapshot` 有值相等语义，而三个页面对本
    // provider 是整对象 watch（§4 P2-3），静止时每 10s 一拍都会白重建一次
    // 定位页/运动健康地图/演示地图。只有值真的变了才通知。
    final previous = state;
    if (position != null && previous != null && position == previous) {
      return;
    }
    state = position;
  }
}

final apiTransportProvider = Provider<ApiTransport>((ref) {
  final config = ref.watch(appConfigProvider);
  // §7.2 超时分层：连接建立用 connectTimeout（默认与 requestTimeout 同值，
  // 分层前后默认行为一致），各接口的 timeout 覆盖不受影响。
  final transport = createApiTransport(
    connectionTimeout: config.connectTimeout,
  );
  ref.onDispose(transport.close);
  return transport;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  // 网络可达性上报接进接口层（判据与恢复出口见
  // `network/network_reachability_controller_notifier.dart` 与
  // `widgets/network_offline_gate.dart`）：`watch(...notifier)` 拿到的是稳定实例，
  // 状态变化不会重建 ApiClient，也不会重建任何仓储。
  final reachability = ref.watch(networkReachabilityProvider.notifier);
  return ApiClient(
    config.gatewayBaseUrl,
    ref.watch(apiTransportProvider),
    config.requestTimeout,
    onReachability: (reachable) => reachable
        ? reachability.reportReachable()
        : reachability.reportUnreachable(),
  );
});

final sessionStoreProvider = Provider<SessionStore>((ref) {
  final namespace = ref.watch(appConfigProvider).sessionNamespace;
  if (kIsWeb) return MemorySessionStore();
  return PlatformSessionStore(namespace: namespace);
});

/// 全 App 网络可达性：接口层每次请求完成后上报，整页断网接管
/// （`widgets/network_offline_gate.dart`）按它决定是否盖住当前页面；
/// 页面还可以订阅 `reconnectSerial` 在**联网恢复那一次**自动重拉数据。
final networkReachabilityProvider =
    NotifierProvider<NetworkReachabilityNotifier, NetworkReachabilityState>(
      NetworkReachabilityNotifier.new,
    );

final productionSessionExpirationNotifierProvider =
    Provider<SessionExpirationNotifier>((ref) => SessionExpirationNotifier());

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.watch(apiClientProvider));
});

/// 首启网络权限预热（iOS 中国区系统弹窗的触发时机，见
/// `network/startup_network_warmup.dart`）：隐私政策同意后立刻打一枪公开连通性
/// 接口，别让系统弹窗落在首次业务请求上。
final startupNetworkWarmupProvider = Provider<StartupNetworkWarmup>((ref) {
  return PingStartupNetworkWarmup(ref.watch(authApiProvider));
});

final authenticatedApiClientProvider = Provider<AuthenticatedApiClient>((ref) {
  return AuthenticatedApiClient(
    client: ref.watch(apiClientProvider),
    authApi: ref.watch(authApiProvider),
    sessionStore: ref.watch(sessionStoreProvider),
    sessionExpirationNotifier: ref.watch(
      productionSessionExpirationNotifierProvider,
    ),
  );
});

/// 宠物头像缩略图仓储（地图 / 卡片大头针内嵌头像）。
///
/// 只凭 `petId` 取 `GET /coalballpet/pets/{petId}/avatar/thumb?size=192`，
/// 按 `(petId, version, size)` 落盘缓存——与宠物列表是否已返回、与签名地址轮换
/// 都解耦。详见 `network/pet_avatar_thumb_repository.dart`。
final petAvatarThumbRepositoryProvider = Provider<PetAvatarThumbRepository>((
  ref,
) {
  return PetAvatarThumbRepository(ref.watch(authenticatedApiClientProvider));
});

final authAccountApiProvider = Provider<AuthAccountApi>((ref) {
  return AuthAccountApi(ref.watch(authenticatedApiClientProvider));
});

final petMotionRealtimeConfigSourceProvider =
    Provider<PetMotionRealtimeConfigSource>((ref) {
      return PetMotionRealtimeApi(ref.watch(authenticatedApiClientProvider));
    });

final petMotionMqttSessionProvider = Provider<PetMotionMqttSession>((ref) {
  final session = LivePetMotionMqttSession();
  ref.onDispose(() => unawaited(session.disconnect()));
  return session;
});

final productionAuthRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(
    ref.watch(authApiProvider),
    ref.watch(authAccountApiProvider),
    ref.watch(sessionStoreProvider),
  );
});

final productionActivityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => RemoteActivityRepository(
    ActivityApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

final productionDeviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  return RemoteDeviceRepository(
    DeviceApi(ref.watch(authenticatedApiClientProvider)),
  );
});

/// 项圈体表温度生产数据源（设备真实上报值，只读）。
///
/// 走 `GET /coalballpet/devices/items/{license}/temperature`，
/// 契约见 `codex/api/service_gateway_api.md` 8.24.1；与 [WaterLevelRepository]
/// 一样是独立的只读接口，不挂在 [DeviceRepository] 上。
final productionCollarTemperatureRepositoryProvider =
    Provider<CollarTemperatureRepository>((ref) {
      return RemoteCollarTemperatureRepository(
        CollarTemperatureApi(ref.watch(authenticatedApiClientProvider)),
      );
    });

/// 摄像机「今日动态」生产数据源（QueryEventDays + QueryEvents）。
final productionCameraEventRepositoryProvider = Provider<CameraEventRepository>(
  (ref) => RemoteCameraEventRepository(
    CameraEventApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

/// 摄像机「卡回看」生产数据源（QueryRecordDays / QueryRecordSegments /
/// QueryEventDays / QueryEvents，设备直查，HTTP 超时固定 15 秒）。
final productionCameraRecordRepositoryProvider =
    Provider<CameraRecordRepository>(
      (ref) => RemoteCameraRecordRepository(
        CameraRecordApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 摄像机云台生产数据源。
///
/// 走服务端 StartPTZ / StopPTZ 契约（见服务端
/// `docs/ptz_control_app_api.md`）；请求超时放宽到 10 秒。
final productionCameraPtzRepositoryProvider = Provider<CameraPtzRepository>(
  (ref) => RemoteCameraPtzRepository(
    CameraPtzApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

/// 设备控制与计划生产数据源。
///
/// 走 `service_gateway` 的 `/coalballpet/devices/items/...` 控制类接口
/// （契约见 `codex/api/device_control_app_integration.md`，2026-09-10）：
/// 通用命令、项圈报警开关、设备计划列表 / 保存 / 删除。
final productionDeviceControlRepositoryProvider =
    Provider<DeviceControlRepository>(
      (ref) => RemoteDeviceControlRepository(
        DeviceControlApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 立即喂食下行生产数据源（App 直连 device-gateway）。
///
/// 链路：`POST /coalballpet/auth/device-access-token` 换取设备 accessToken →
/// `POST /coalballpet/device/publish/setThing` 下发 `ManualFeed` 并等待设备回复。
/// 与 `/coalballpet/devices/items/{deviceId}/commands` 的命令队列不同，
/// 这条链路不经过 `device_rpc`，也没有幂等键：一次点击即一次真实下行。
/// 契约见 `docs/voice-talk-ptt.md` 第 4 节。
final productionDeviceGatewayRepositoryProvider =
    Provider<DeviceGatewayRepository>(
      (ref) => RemoteDeviceGatewayRepository(
        DeviceGatewayApi(ref.watch(apiClientProvider)),
      ),
    );

/// 喂食记录生产数据源（喂食记录分页查询 + 手动喂食入库上报）。
///
/// 契约见 `docs/喂食记录后端接口需求提示词.md` 与
/// `codex/api/service_gateway_api.md` 8.24 节；后端已实现并发布。
final productionFeedingRecordRepositoryProvider =
    Provider<FeedingRecordRepository>(
      (ref) => RemoteFeedingRecordRepository(
        FeedingRecordApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 喂养统计生产数据源（近 7 天 / 近 30 天聚合，只读）。
///
/// 契约：`GET /coalballpet/devices/items/{license}/feeding_records/stats`，
/// 见 `codex/api/service_gateway_api.md` 8.25.4；后端已实现并发布，服务端一次
/// 聚合每日出粮 / 计划执行 / 余粮与时段分布，客户端不二次累加。
final productionFeedingStatsRepositoryProvider =
    Provider<FeedingStatsRepository>(
      (ref) => RemoteFeedingStatsRepository(
        FeedingStatsApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 智能喂食生产数据源（状态查询 + 用户开关）。
///
/// 契约：`GET/POST /coalballpet/devices/items/{license}/smart_feeding`，
/// 后端已实现并发布。只认设备物理标识 `license`。
final productionSmartFeedingRepositoryProvider =
    Provider<SmartFeedingRepository>(
      (ref) => RemoteSmartFeedingRepository(
        SmartFeedingApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 出粮语音生产数据源（查询/上传/删除/重试）。
///
/// 契约：`GET/POST /coalballpet/devices/items/{license}/feed_voice`；
/// 上传是 multipart，由 Gateway 转 JSON。单语音，保存即替换。
final productionFeedVoiceRepositoryProvider = Provider<FeedVoiceRepository>(
  (ref) => RemoteFeedVoiceRepository(
    FeedVoiceApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

/// 摄像机「全能 AI」生产数据源。
///
/// 后端接口未落地（契约见 `docs/全能AI链路接口契约.md`），生产暂时注入
/// [MockCameraAiRepository]（用户已授权 mock）；后端就绪后切到
/// [RemoteCameraAiRepository] 即可。
final productionCameraAiRepositoryProvider = Provider<CameraAiRepository>(
  (ref) => MockCameraAiRepository(language: ref.watch(appLanguageProvider)),
);

/// AI 搜索生产数据源（AI 关键词搜索 + AI 事件日历）。
///
/// 搜索链路真实后端接口已由 `device_rpc` 实现并冻结契约（`SearchAIMessages` /
/// `GetAIEventDays`，契约见 `docs/全能AI链路接口契约.md` 第 1.1/1.3 节与
/// `codex/api/service_gateway_api.md` 第 8.21 节）。部署环境暂不具备时序/向量库
/// （客户端联调先用 Mock 数据），因此当前先注入 [MockCameraAiRepository] 保持原
/// Mock 行为；环境就绪后把本 provider 替换为
/// `RemoteCameraAiRepository(CameraAiApi(...))` 即可，页面/控制器无需改动。
final productionCameraAiSearchRepositoryProvider = Provider<CameraAiRepository>(
  (ref) => MockCameraAiRepository(language: ref.watch(appLanguageProvider)),
);

/// 「全能AI服务」/「自定义关注」页关注配置生产数据源。
///
/// 自定义关注后端已真实落地（`device_rpc`，契约见
/// `docs/全能AI链路接口契约.md` 第 3 节与 `codex/api/service_gateway_api.md`
/// 第 8.17 节），生产直接使用 [RemoteCameraAiRepository] 的关注接口；
/// AI 事件/搜索/总结链路尚未落地，整体 [productionCameraAiRepositoryProvider]
/// 仍保持 Mock 注入，不影响本数据源。
final productionCameraAiFocusRepositoryProvider = Provider<CameraAiRepository>(
  (ref) => RemoteCameraAiRepository(
    CameraAiApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

/// AI 总结报告生产数据源。
///
/// AI 日总结报告链路（报告列表 / 剩余次数 / 生成状态 / 触发生成 / 关键消息）后端已
/// 真实落地（`device_rpc`，契约见 `docs/全能AI链路接口契约.md` 第 2 节与
/// `codex/api/service_gateway_api.md` 第 8.18 节），生产直接使用
/// [RemoteCameraAiRepository] 的总结接口；AI 事件/搜索链路尚未落地，
/// [productionCameraAiRepositoryProvider] 仍保持 Mock 注入，不影响本数据源。
final productionCameraAiSummaryRepositoryProvider =
    Provider<CameraAiRepository>(
      (ref) => RemoteCameraAiRepository(
        CameraAiApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

/// 全能 AI 开通（毛球余额）生产数据源。
///
/// 后端已实现 `GET/POST /coalballpet/orders/ai_service`（真实逻辑，
/// 契约见 `docs/全能AI链路接口契约.md`），生产直接使用真实仓储；
/// 开通幂等键由 [SecureUuidV7Generator] 生成。
final productionAiServiceRepositoryProvider = Provider<AiServiceRepository>(
  (ref) => RemoteAiServiceRepository(
    AiServiceApi(ref.watch(authenticatedApiClientProvider)),
    SecureUuidV7Generator().generate,
  ),
);

/// 设备套餐台账（按 license 查询）生产数据源。
///
/// 后端已实现 `GET /coalballpet/orders/devices/service_packages`（真实逻辑，
/// 见 `codex/api/service_gateway_api.md`），生产直接使用真实仓储。
final productionDeviceServicePackageRepositoryProvider =
    Provider<DeviceServicePackageRepository>(
      (ref) => RemoteDeviceServicePackageRepository(
        DeviceServicePackageApi(ref.watch(authenticatedApiClientProvider)),
      ),
    );

final productionFirstUseRepositoryProvider = Provider<FirstUseRepository>(
  (ref) => RemoteFirstUseRepository(
    FirstUseApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

final productionHomeRepositoryProvider = Provider<HomeRepository>((ref) {
  return RemoteHomeRepository(
    HomeApi(ref.watch(authenticatedApiClientProvider)),
    SecureUuidV7Generator().generate,
    ageStageStore: ref.watch(petAgeStageStoreProvider),
  );
});

/// 快乐时光云回看素材（`GET .../cloud_record_materials`）与旧版成片
/// （`GET .../memory_videos`）的只读数据源。
final productionHappyTimeRepositoryProvider = Provider<HappyTimeRepository>(
  (ref) => RemoteHappyTimeRepository(
    HappyTimeApi(
      ref.watch(authenticatedApiClientProvider),
      // 服务端数据换算成展示文本（日期 / 时长 / 兜底标题）时按 App 语言出稿。
      messages: ref.watch(happyTimeMessagesProvider),
    ),
  ),
);

final productionOrdersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return RemoteOrdersRepository(
    OrdersApi(ref.watch(authenticatedApiClientProvider)),
    SecureUuidV7Generator().generate,
  );
});

/// 爱心点赞生产数据源（`GET/POST /furball_home/orders/pet_like/*`，见
/// `codex/api/service_gateway_api.md` 第 8.20 节）。
///
/// `main.dart` 固定装配本数据源：首页宠物卡双击点赞 + 爱心档案页共用，
/// 覆盖快照查询、逐次提交点赞、补赞/冻结卡/爱心兑换与任务/会员领取
/// （UI 已接的入口按页面实际展示，其余接口先就绪仓储与解析）。
final productionPetLikeRepositoryProvider = Provider<PetLikeRepository>((ref) {
  return RemotePetLikeRepository(
    PetLikeApi(ref.watch(authenticatedApiClientProvider)),
  );
});

/// 门店任务（线下到店 + 扫码核销）生产数据源，契约见
/// `codex/api/service_gateway_api.md` 第 8.26 节：`GET /orders/store_tasks`、
/// `POST /orders/store_tasks/{taskId}/accept`（客户端不再调用）、
/// `POST /orders/store_tasks/{taskId}/check_in`。
///
/// 服务端三条接口已落地（后端仓库 `docs/store_task_api.md`），因此生产直接装配远端仓库；
/// 演示/预览态由测试与预览脚手架把 `storeTaskRepositoryProvider` 覆盖成
/// `PreviewStoreTaskRepository`，本地示例任务、核销码与护理经历保持不变。
final productionStoreTaskRepositoryProvider = Provider<StoreTaskRepository>((
  ref,
) {
  return RemoteStoreTaskRepository(
    StoreTaskApi(ref.watch(authenticatedApiClientProvider)),
  );
});

final productionAppLinkSourceProvider = Provider<AppLinkSource>(
  (ref) => MethodChannelAppLinkSource(),
);

final productionPaymentGatewayProvider = Provider<PaymentGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  return MethodChannelPaymentGateway(
    config: PaymentGatewayConfig(
      wechatAppId: config.paymentWechatAppId,
      wechatPartnerId: config.paymentWechatPartnerId,
      wechatUniversalLink: config.paymentWechatUniversalLink,
    ),
  );
});

/// App Store 内购生产网关（对应 `ios/Runner/IapBridge.swift` 原生桥）。
///
/// 仅 iOS 生效：方法通道在 Android/桌面平台无原生实现，网关各方法回退
/// 不可用语义，不抛异常；业务侧需先经 `defaultTargetPlatform` 判断平台。
final productionIapGatewayProvider = Provider<IapGateway>(
  (ref) => MethodChannelIapGateway(),
);

final productionPetShareRepositoryProvider = Provider<PetShareRepository>(
  (ref) => RemotePetShareRepository(
    PetShareApi(ref.watch(authenticatedApiClientProvider)),
  ),
);

final productionSessionRestorerProvider = Provider<SessionRestorer>((ref) {
  return SecureSessionRestorer.withProfile(
    sessionStore: ref.watch(sessionStoreProvider),
    validateSession: ref.watch(authAccountApiProvider).validateSession,
  );
});

final productionPrivacyConsentStoreProvider = Provider<PrivacyConsentStore>((
  ref,
) {
  // 2026-10-20：`shared_preferences` 2.5.x 的 Pigeon 在 release 下会抛
  // `NoSuchMethodError`，协议标记读不到、每次冷启动重弹协议。Android 改走原生
  // `SharedPreferences` 的 MethodChannel（见 `privacy_consent_store.dart`），
  // 其他平台仍用 `SharedPreferencesAsync`。
  return createPrivacyConsentStore();
});

final productionPetShareScannerBuilderProvider =
    Provider<PetShareScannerBuilder>(
      (ref) => const MobileScannerPetShareScannerBuilder(),
    );

/// 图片写入手机系统相册（分享二维码等）。
///
/// 纯平台能力、不需要按环境切换，只有一份实现；测试与预览用假实现覆盖。
final systemGallerySaverProvider = Provider<SystemGallerySaver>(
  (ref) => const PhotoManagerSystemGallerySaver(),
);

/// 服务端功能开关（`GET /furball_home/public/feature_flags`）。
///
/// * 启动时由 `SplashGateNotifier` 在隐私政策同意、会话恢复前拉一次；
/// * 回到前台时再拉一次（服务端改配置后无需杀进程，下一次回前台生效）；
/// * 任何失败：入口开关保留当前快照，**地图能力强制关闭**（默认关、失败关），
///   下一次拉取成功且明确返回 true 时才重新打开。
///
/// 放在 infrastructure 文件而不是单独的 provider 文件，是为了让
/// `activityReverseGeocoderProvider` / `amapPlaceApiProvider` 能直接读到
/// [mapEnabledProvider]，避免 provider 文件之间的循环依赖。
final remoteFeatureFlagsProvider =
    NotifierProvider<RemoteFeatureFlagsNotifier, RemoteFeatureFlags>(
      RemoteFeatureFlagsNotifier.new,
    );

/// 地图能力开关（App 内**唯一**闸门）。
///
/// 默认关、失败关。必须同时满足：本地 `.env` 配置了高德 SDK / Web 服务 Key，
/// 且服务端在 `feature_flags.flags.mapEnabled` 里明确返回 `true`，才允许：
/// * 创建 / 渲染高德地图 SDK；
/// * 请求逆地理编码、周边 / 文本检索、路径规划等高德 Web 服务；
/// * 发起客户端「贴路」兜底。
///
/// 字段缺失、旧服务端 404、网络失败、响应非法都按关闭处理。所有地图页面与地图
/// 数据入口只问这一个 provider，不允许各自按平台 / 版本判断。
final mapEnabledProvider = Provider<bool>((ref) {
  // 公开仓库默认没有 Key：不创建地图 SDK、不发 Web 服务请求，页面走不可用占位。
  if (!hasNativeAmapSdkKeyForCurrentPlatform || !hasAmapWebServiceKey) {
    return false;
  }
  return ref
      .watch(remoteFeatureFlagsProvider)
      .isEnabled(RemoteFeatureFlag.mapEnabled);
});

/// 拉取并保存服务端功能开关；失败只记日志、不抛错、不阻塞启动。
final class RemoteFeatureFlagsNotifier extends Notifier<RemoteFeatureFlags> {
  /// 公开配置接口：无鉴权、无副作用，旧服务端没有该路由时返回 404。
  static const String path = '/furball_home/public/feature_flags';

  /// 配置接口是启动链路旁路，超时要比业务接口短：拉不到就走默认口径，
  /// 不能因为一个能力开关把启动 / 回前台拖住。
  static const Duration timeout = Duration(seconds: 4);

  bool _inFlight = false;

  @override
  RemoteFeatureFlags build() {
    ref.listen<bool>(appForegroundProvider, (previous, next) {
      if (next && previous == false) unawaited(refresh());
    });
    return const RemoteFeatureFlags.allEnabled();
  }

  /// 启动时拉一次（幂等；已在请求中直接复用）。
  Future<void> load() => _fetch();

  /// 回前台 / 需要重新对齐服务端配置时再拉一次。
  Future<void> refresh() => _fetch();

  Future<void> _fetch() async {
    if (_inFlight) return;
    _inFlight = true;
    try {
      // versionName 只参与入口开关的版本闸门；地图能力开关与版本无关。
      // 读不到包信息也继续拉取（留空按「不匹配」处理），不能因此把地图永远关死。
      var versionName = '';
      try {
        versionName = (await ref.read(appVersionNameProvider.future)).trim();
      } on Object {
        // 包信息读取失败：留空继续，地图开关仍按服务端返回值生效。
      }
      final response = await ref
          .read(apiClientProvider)
          .getJson(
            path,
            query: <String, String>{'versionName': versionName},
            timeout: timeout,
          );
      if (!ref.mounted) return;
      state = RemoteFeatureFlags.fromJson(response);
    } on Object catch (error) {
      // 旧服务端 404 / 网络抖动 / 响应不合法：入口开关保留当前快照，
      // 但地图能力按「失败关」强制关闭——只要这次没拿到服务端结论，就不调地图 API。
      state = state.withMapDisabled();
      if (appLogEnabled) {
        appLog('远程功能开关拉取失败，地图能力按关闭处理：$error');
      }
    } finally {
      _inFlight = false;
    }
  }
}
