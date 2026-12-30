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
  if (!ref.watch(amapAvailableProvider)) {
    return const ActivityReverseGeocoder(enabled: false);
  }
  final client = http.Client();
  ref.onDispose(client.close);
  return ActivityReverseGeocoder(
    client: client,
    timeout: ref.watch(appConfigProvider).reverseGeocodeTimeout,
  );
});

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

/// 爱心补赞生产数据源（`POST /coalballpet/orders/pet_like/make_up`）。
final productionPetLikeRepositoryProvider = Provider<PetLikeRepository>((ref) {
  return RemotePetLikeRepository(
    PetLikeApi(ref.watch(authenticatedApiClientProvider)),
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

/// 本地高德地图能力是否可用。
///
/// 只有当前平台的 AMap SDK Key 与 Web 服务 Key 都配置时才允许创建地图 SDK、
/// 请求逆地理编码等服务。公开仓库默认没有 Key，页面走不可用占位。
final amapAvailableProvider = Provider<bool>(
  (_) => hasNativeAmapSdkKeyForCurrentPlatform && hasAmapWebServiceKey,
);
