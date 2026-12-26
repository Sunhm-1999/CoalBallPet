import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_link_source.dart';
import '../../activity/activity_messages.dart';
import '../../activity/activity_repository.dart';
import '../../auth/auth_messages.dart';
import '../../auth/auth_repository.dart';
import '../../auth/authenticated_api_client.dart';
import '../../auth/session_restorer.dart';
import '../../config/app_config.dart';
import '../../device/camera_event_repository.dart';
import '../../device/camera_record_repository.dart';
import '../../device/device_control_repository.dart';
import '../../device/device_gateway_repository.dart';
import '../../device/device_messages.dart';
import '../../device/device_repository.dart';
import '../../device/device_temperature_repository.dart';
import '../../device/feeding_record_repository.dart';
import '../../device/feeding_stats_repository.dart';
import '../../device/smart_feeding_repository.dart';
import '../../device/camera_ptz_repository.dart';
import '../../device/camera_ai_repository.dart';
import '../../first_use/first_use_messages.dart';
import '../../first_use/first_use_repository.dart';
import '../../home/collar_associated_pet_cache.dart';
import '../../home/care_scene_guidance.dart';
import '../../home/home_messages.dart';
import '../../home/home_pet_like_messages.dart';
import '../../home/home_repository.dart';
import '../../happy_time/happy_time_messages.dart';
import '../../happy_time/happy_time_repository.dart';
import '../../network/pet_avatar_bytes_cache.dart';
import '../../orders/orders_messages.dart';
import '../../orders/orders_repository.dart';
import '../../orders/ai_service_repository.dart';
import '../../orders/device_service_package_repository.dart';
import '../../payments/payment_gateway.dart';
import '../../payments/iap_gateway.dart';
import '../../pet_guide/pet_guide_messages.dart';
import '../../pet_policy/pet_policy_messages.dart';
import '../../pet_share/pet_share_messages.dart';
import '../../pet_share/pet_share_repository.dart';
import '../../pet_share/pet_share_scanner.dart';
import '../../pet_care/pet_care_record_store.dart';
import '../../privacy_consent_store.dart';
import '../../store_task/store_task_messages.dart';
import '../../webrtc/webrtc_share_models.dart';

// ---- i18n 补齐（2026-10-08）：新增目录 ----
import '../../camera/camera_messages.dart';
import '../../payments/payment_messages.dart';
import '../../profile/profile_messages.dart';
import '../../webrtc/webrtc_messages.dart';
import '../../widgets/common_messages.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

/// Test/preview injection for new-user camera and device setup previews.
final newUserPreviewProvider = Provider<bool>((ref) => false);

final appLanguageProvider = Provider<AppLanguage>(
  (ref) => ref.watch(appConfigProvider).language,
);

final authRepositoryProvider = Provider<AuthRepository?>((ref) => null);

final authMessagesProvider = Provider<AuthMessageCatalog>(
  (ref) => AuthMessageCatalog(ref.watch(appConfigProvider).language),
);

/// App 外部深链来源；生产由 main.dart 覆盖为 MethodChannel 实现。
final appLinkSourceProvider = Provider<AppLinkSource>(
  (ref) => const NoOpAppLinkSource(),
);

/// 待打开的直播/点播分享内容（深链暂存，路由就绪后消费）。
final class PendingWebRtcShareNotifier extends Notifier<PendingWebRtcShare?> {
  @override
  PendingWebRtcShare? build() => null;

  void set(PendingWebRtcShare? share) => state = share;
}

final pendingWebRtcShareProvider =
    NotifierProvider<PendingWebRtcShareNotifier, PendingWebRtcShare?>(
      PendingWebRtcShareNotifier.new,
    );

final activityRepositoryProvider = Provider<ActivityRepository?>((ref) => null);

final deviceRepositoryProvider = Provider<DeviceRepository?>((ref) => null);

/// 喂食器粮仓余量数据源（真实设备上报值，只读）。
///
/// 生产链路复用 [deviceRepositoryProvider]（`RemoteDeviceRepository` 已实现
/// [FeederStorageRepository]）；未装配真实仓库时返回 null（不发请求、不伪造数据）。
final feederStorageRepositoryProvider = Provider<FeederStorageRepository?>((
  ref,
) {
  final repository = ref.watch(deviceRepositoryProvider);
  // 设备仓库与余量读取是两个互不相关的接口，无法靠类型提升，
  // 这里显式转换（生产实现同时具备两种能力）。
  return repository is FeederStorageRepository
      ? repository as FeederStorageRepository
      : null;
});

/// 饮水机水位数据源（真实设备上报值，只读）。
///
/// 生产链路复用 [deviceRepositoryProvider]（`RemoteDeviceRepository` 已实现
/// [WaterLevelRepository]）；未装配真实仓库时返回 null（不发请求、不伪造数据）。
final waterLevelRepositoryProvider = Provider<WaterLevelRepository?>((ref) {
  final repository = ref.watch(deviceRepositoryProvider);
  // 设备仓库与水位读取是两个互不相关的接口，无法靠类型提升，
  // 这里显式转换（生产实现同时具备两种能力）。
  return repository is WaterLevelRepository
      ? repository as WaterLevelRepository
      : null;
});

/// 项圈体表温度数据源（真实设备上报值，只读）。
///
/// 默认 null：未装配真实仓库时不发请求、不伪造数据。生产链路由 `main.dart`
/// 覆盖为 `productionCollarTemperatureRepositoryProvider`
///（`RemoteCollarTemperatureRepository`）。
final collarTemperatureRepositoryProvider =
    Provider<CollarTemperatureRepository?>((ref) => null);

/// 摄像机「今日动态」事件数据源。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionCameraEventRepositoryProvider`。
final cameraEventRepositoryProvider = Provider<CameraEventRepository?>(
  (ref) => null,
);

/// 摄像机「卡回看」设备直查数据源。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionCameraRecordRepositoryProvider`。
final cameraRecordRepositoryProvider = Provider<CameraRecordRepository?>(
  (ref) => null,
);

/// 摄像机云台方向控制数据源。
///
/// 默认 null：后端 PTZ 契约未落地（见 [CameraPtzRepository] 文档），
/// 生产装配暂时注入 [MockCameraPtzRepository]（用户已授权 mock），
/// 测试通过 override 注入可控替身。
final cameraPtzRepositoryProvider = Provider<CameraPtzRepository?>(
  (ref) => null,
);

/// 摄像机「全能 AI」数据源（AI 事件 / 搜索 / 总结 / 自定义关注 / 反馈）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionCameraAiRepositoryProvider`。
final cameraAiRepositoryProvider = Provider<CameraAiRepository?>((ref) => null);

/// 设备控制与计划数据源（通用命令 / 项圈报警开关 / 设备计划）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionDeviceControlRepositoryProvider`。
/// 为 null 时设备页计划与立即动作回退到本地演示状态。
final deviceControlRepositoryProvider = Provider<DeviceControlRepository?>(
  (ref) => null,
);

/// 喂食记录数据源（`GET/POST /furball_home/devices/items/{license}/feeding_records`）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionFeedingRecordRepositoryProvider`。
/// 为 null 时喂食记录页不发请求（不再回退本地演示数据）。
final feedingRecordRepositoryProvider = Provider<FeedingRecordRepository?>(
  (ref) => null,
);

/// 喂食器当日喂食汇总数据源（`GET .../feeding_records/summary`，只读）。
///
/// 生产链路复用 [feedingRecordRepositoryProvider]（`RemoteFeedingRecordRepository`
/// 已实现 [FeedingSummaryRepository]）；未装配真实仓库、或替身只实现了记录分页时
/// 返回 null——摘要页展示占位符，不伪造「今日喂食」次数。
final feedingSummaryRepositoryProvider = Provider<FeedingSummaryRepository?>((
  ref,
) {
  final repository = ref.watch(feedingRecordRepositoryProvider);
  if (repository is! FeedingSummaryRepository) return null;
  return repository as FeedingSummaryRepository;
});

/// 喂养统计数据源（`GET .../feeding_records/stats?range=7d|30d`，只读）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionFeedingStatsRepositoryProvider`
/// （`RemoteFeedingStatsRepository`，后端统计接口已发布）。
/// 未装配时记录页顶部的统计卡与「喂养统计」页不发请求、也不展示假数字。
final feedingStatsRepositoryProvider = Provider<FeedingStatsRepository?>(
  (ref) => null,
);

/// 智能喂食数据源（`GET/POST /furball_home/devices/items/{license}/smart_feeding`）。
///
/// 默认 null：生产默认链路由 `main.dart` 装配 `productionSmartFeedingRepositoryProvider`；
/// 未装配时详情卡不发请求、也不展示（不伪造「已开通」状态）。
final smartFeedingRepositoryProvider = Provider<SmartFeedingRepository?>(
  (ref) => null,
);

/// 演示/预览态喂食记录数据源。
///
/// 进程内保持同一实例：演示模式下「立即喂食」上报的手动喂食会写进这份
/// 本地 Mock，打开喂食记录页即可看到，行为与真实链路一致且不发真实请求。
final previewFeedingRecordRepositoryProvider =
    Provider<FeedingRecordRepository>(
      (ref) => PreviewFeedingRecordRepository(),
    );

/// 设备主动下行数据源（立即喂食直连 device-gateway `setThing`）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionDeviceGatewayRepositoryProvider`。
/// 为 null 时喂食器页保留原有的本地演示出粮流程。
final deviceGatewayRepositoryProvider = Provider<DeviceGatewayRepository?>(
  (ref) => null,
);

/// 「全能AI服务」/「自定义关注」页关注配置数据源。
///
/// 与 [cameraAiRepositoryProvider] 独立：关注配置后端已真实落地，生产默认链路由
/// `main.dart` 装配 `productionCameraAiFocusRepositoryProvider`（Remote 真实接口）；
/// 测试与显式 preview 不注入时回退 [cameraAiRepositoryProvider]（Mock 演示态）。
final cameraAiFocusRepositoryProvider = Provider<CameraAiRepository?>(
  (ref) => null,
);

/// AI 总结报告数据源（报告列表 / 剩余次数 / 生成状态 / 触发生成 / 关键消息）。
///
/// 与 [cameraAiRepositoryProvider] 独立：总结链路后端已真实落地，生产默认链路由
/// `main.dart` 装配 `productionCameraAiSummaryRepositoryProvider`（Remote 真实接口）；
/// 测试与显式 preview 不注入时回退 [cameraAiRepositoryProvider]（Mock 演示态）。
final cameraAiSummaryRepositoryProvider = Provider<CameraAiRepository?>(
  (ref) => ref.watch(cameraAiRepositoryProvider),
);

/// AI 搜索数据源（AI 搜索页：关键词搜索 + AI 事件日历打点）。
///
/// 与 [cameraAiRepositoryProvider] 独立：搜索链路真实后端接口
/// （`GET /furball_home/devices/ai/search`、`GET /furball_home/devices/ai/events/days`）
/// 已冻结契约（`codex/api/service_gateway_api.md` 第 8.21 节），接入代码保留在生产
/// 装配链路上，但部署环境暂不具备时序/向量库，`productionCameraAiSearchRepositoryProvider`
/// 当前先指向 [MockCameraAiRepository]；环境就绪后把该 provider 替换为
/// [RemoteCameraAiRepository] 即可，页面/控制器无需改动。测试与显式 preview
/// 不注入时回退 [cameraAiRepositoryProvider]（Mock 演示态）。
final cameraAiSearchRepositoryProvider = Provider<CameraAiRepository?>(
  (ref) => ref.watch(cameraAiRepositoryProvider),
);

/// 全能 AI 开通数据源（毛球余额，套餐目录 / 概览 / 开通）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionAiServiceRepositoryProvider`。
final aiServiceRepositoryProvider = Provider<AiServiceRepository?>(
  (ref) => null,
);

/// 设备套餐台账数据源（按 license 查询，权益唯一真实来源）。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionDeviceServicePackageRepositoryProvider`。
final deviceServicePackageRepositoryProvider =
    Provider<DeviceServicePackageRepository?>((ref) => null);

final deviceMessagesProvider = Provider<DeviceMessageCatalog>(
  (ref) => DeviceMessageCatalog(ref.watch(appConfigProvider).language),
);

final firstUseRepositoryProvider = Provider<FirstUseRepository?>((ref) => null);

final firstUseMessagesProvider = Provider<FirstUseMessageCatalog>(
  (ref) => FirstUseMessageCatalog(ref.watch(appConfigProvider).language),
);

final homeRepositoryProvider = Provider<HomeRepository?>((ref) => null);

final homeMessagesProvider = Provider<HomeMessageCatalog>(
  (ref) => HomeMessageCatalog(ref.watch(appConfigProvider).language),
);

final petLikeMessagesProvider = Provider<PetLikeMessageCatalog>(
  (ref) => PetLikeMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 门店任务（线下到店扫码核销）文案目录。
final storeTaskMessagesProvider = Provider<StoreTaskMessageCatalog>(
  (ref) => StoreTaskMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 快乐时光云回看素材与旧版成片数据源。
///
/// 默认 null：测试与显式 preview 通过 override 注入；生产默认链路由
/// `main.dart` 装配 `productionHappyTimeRepositoryProvider`。
final happyTimeRepositoryProvider = Provider<HappyTimeRepository?>(
  (ref) => null,
);

final happyTimeMessagesProvider = Provider<HappyTimeMessageCatalog>(
  (ref) => HappyTimeMessageCatalog(ref.watch(appConfigProvider).language),
);

final ordersRepositoryProvider = Provider<OrdersRepository?>((ref) => null);

final ordersMessagesProvider = Provider<OrdersMessageCatalog>(
  (ref) => OrdersMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 首页照护入口卡底部那两行引导（动作句 + 依据句）的文案目录。
final careGuidanceMessagesProvider = Provider<CareGuidanceMessageCatalog>(
  (ref) => CareGuidanceMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 新手指南页的文案目录（页面、要点卡、锚点条都从这里取字，AGENTS §27）。
final petGuideMessagesProvider = Provider<PetGuideMessageCatalog>(
  (ref) => PetGuideMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 养宠政策页的文案目录（页面骨架与操作文案；政策正文是随包数据）。
final petPolicyMessagesProvider = Provider<PetPolicyMessageCatalog>(
  (ref) => PetPolicyMessageCatalog(ref.watch(appConfigProvider).language),
);

final petShareRepositoryProvider = Provider<PetShareRepository?>((ref) => null);

final petShareMessagesProvider = Provider<PetShareMessageCatalog>(
  (ref) => PetShareMessageCatalog(ref.watch(appConfigProvider).language),
);

// ---- i18n 补齐（2026-10-08）：新增目录的 Provider ----
//
// 与既有 `xxxMessagesProvider` 同一口径：语言只在 `appConfigProvider` 一处读取，
// 目录本身无状态，测试可 overrideWithValue 注入指定语言的目录。

/// 摄像头专属文案（AI 服务 / 云回看 / 画面操作 / 消息中心）。
final cameraMessagesProvider = Provider<CameraMessageCatalog>(
  (ref) => CameraMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 「我的」其余页面文案（账户设置 / 账号与安全 / 收货地址 / 我的订单 / 关于 / 协议）。
final profileMessagesProvider = Provider<ProfileMessageCatalog>(
  (ref) => ProfileMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 活动 / 轨迹文案。
final activityMessagesProvider = Provider<ActivityMessageCatalog>(
  (ref) => ActivityMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 支付与购买流程文案。
final paymentMessagesProvider = Provider<PaymentMessageCatalog>(
  (ref) => PaymentMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 实时音视频文案。
final webRtcMessagesProvider = Provider<WebRtcMessageCatalog>(
  (ref) => WebRtcMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 跨 feature 通用组件文案（确认 / 取消 / 保存 / 加载中 / 重试…）。
final commonMessagesProvider = Provider<CommonMessageCatalog>(
  (ref) => CommonMessageCatalog(ref.watch(appConfigProvider).language),
);

final petShareScannerBuilderProvider = Provider<PetShareScannerBuilder?>(
  (ref) => null,
);

/// 宠物护理手动记录的本地数据源；生产在 `main.dart` 注入持久化实现，测试注入 fake。
final petCareRecordStoreProvider = Provider<PetCareRecordStore?>((ref) => null);

final paymentGatewayProvider = Provider<PaymentGateway?>((ref) => null);

/// App Store 内购网关（StoreKit 2，仅 iOS）。
///
/// 默认 null：生产默认链路由 `main.dart` 装配
/// `productionIapGatewayProvider`；测试通过 override 注入 fake。
final iapGatewayProvider = Provider<IapGateway?>((ref) => null);

final privacyConsentStoreProvider = Provider<PrivacyConsentStore>(
  (ref) => MemoryPrivacyConsentStore(accepted: true),
);

final sessionRestorerProvider = Provider<SessionRestorer>(
  (ref) => const NoSessionRestorer(),
);

final sessionExpirationNotifierProvider = Provider<SessionExpirationNotifier>(
  (ref) => SessionExpirationNotifier(),
);

/// 宠物头像字节共享缓存：地图类大头针（运动健康页 / 其地图子组件 / 轨迹端点
/// marker）复用同一份头像字节，同一刻只发一次请求（详见
/// `network/pet_avatar_bytes_cache.dart`）。按 Riverpod 规范以 Provider 注入，
/// 不用模块级单例。
final petAvatarBytesCacheProvider = Provider<PetAvatarBytesCache>(
  (ref) => PetAvatarBytesCache(),
);

/// 「设备 → 关联宠物」解析结果缓存（项圈设备头像 / 绑定宠物行共用）：
/// 按 deviceId 复用结果并合并在飞解析，替代原先的模块级全局可变 Map
/// （AGENTS §7/§50；详见 `home/collar_associated_pet_cache.dart`）。
final collarAssociatedPetCacheProvider = Provider<CollarAssociatedPetCache>(
  (ref) => CollarAssociatedPetCache(),
);
