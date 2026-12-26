import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';

import 'src/app.dart';
import 'src/app/providers/analytics_providers.dart';
import 'src/app/providers/app_providers.dart';
// 组2 已停用（home_idle_generation）：本文件不再注入该链路的 provider，
// `digital_pet_providers.dart` 已无其它用处。
// import 'src/app/providers/digital_pet_providers.dart';
import 'src/app/providers/infrastructure_providers.dart';
import 'src/app/providers/pet_care_providers.dart';
import 'src/app/providers/knowledge_qa_providers.dart';
import 'src/app/providers/startup_timing_providers.dart';
import 'src/app/screen_orientation.dart';
import 'src/config/app_config.dart';
import 'src/config/app_log.dart';
import 'src/home/home_pet_like_controller_notifier.dart';
import 'src/store_task/store_task_controller_notifier.dart';

Future<void> main() async {
  // 冷启动计时起点（埋点 `onboard_startup.home_first_frame.coldStartMs`）：进程执行到
  // 这里的**第一刻**，早于 MediaKit / 配置解析等初始化。计时器随进程唯一，经
  // `ProviderScope.overrides` 注入（见 `startup_timing_providers.dart`）。
  final coldStartTiming = ColdStartTiming(processStartedAt: DateTime.now());
  WidgetsFlutterBinding.ensureInitialized();
  // Lucide 图标字库按单一字重做编译期树摇，避免把 7 个字重全部打进包。
  LucideIcons.forceCompileTimeTreeShaking();
  // 视频播放（media_kit / libmpv 软解）需要先初始化原生库：
  // 参赛素材的本地视频预览在 Android/iOS 都用它，避开机型硬解差异。
  MediaKit.ensureInitialized();
  // 启动链路（§7.1）：首帧前只保留系统 UI 模式与屏幕方向设置，其余串行
  // await 已后置——
  // - 本地 UI 偏好（shared_preferences + 两处 JSON 解析）：runApp 之后异步恢复，
  //   见 `app/providers/ui_preferences_bootstrap.dart`。
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // 全 App 默认竖屏：手机转了页面不跟着翻。只有「全屏看画面」的两处会临时
  // 切横屏，退出时用 `appPortraitOrientations` 复位，见
  // `app/screen_orientation.dart`。
  await SystemChrome.setPreferredOrientations(appPortraitOrientations);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  final config = AppConfig.fromEnvironment();
  // 环境档位只由构建期 `--dart-define=FURBALL_ENVIRONMENT` 决定，运行期不可切换；
  // 漏传时默认 dev（maoqiu1）。打一行日志，避免「本地明明是 dev 却上报
  // production」这类问题只能靠猜（埋点 environment 直接取自这里）。
  if (kDebugMode) {
    appLog(
      '[config] environment=${config.environment} '
      'gateway=${config.gatewayBaseUrl}',
    );
  }
  runApp(
    ProviderScope(
      overrides: [
        // 冷启动计时：`main()` 第一行记录的进程启动时刻（首帧埋点的 `coldStartMs`）。
        coldStartTimingProvider.overrideWithValue(coldStartTiming),
        appConfigProvider.overrideWithValue(config),
        authRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionAuthRepositoryProvider),
        ),
        activityRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionActivityRepositoryProvider),
        ),
        deviceRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionDeviceRepositoryProvider),
        ),
        // 项圈体表温度（最近一次上报值 + 高温告警）走 device_rpc 真实接口。
        collarTemperatureRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCollarTemperatureRepositoryProvider),
        ),
        cameraPtzRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraPtzRepositoryProvider),
        ),
        deviceControlRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionDeviceControlRepositoryProvider),
        ),
        // 立即喂食走 device-gateway 直连下行（`ManualFeed`），不经过
        // `device_rpc` 命令队列与幂等键。
        deviceGatewayRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionDeviceGatewayRepositoryProvider),
        ),
        // 喂食记录（分页查询 + 手动喂食入库）走 device_rpc 真实接口。
        feedingRecordRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionFeedingRecordRepositoryProvider),
        ),
        // 喂养统计（近 7 天 / 近 30 天）走 device_rpc 真实统计接口（后端已发布）。
        feedingStatsRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionFeedingStatsRepositoryProvider),
        ),
        // 智能喂食（状态 + 用户开关）走 device_rpc 真实接口。
        smartFeedingRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionSmartFeedingRepositoryProvider),
        ),
        cameraAiRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraAiRepositoryProvider),
        ),
        // 关注配置（智能重点推送）已接真实后端，与整体 AI 数据源分开装配。
        cameraAiFocusRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraAiFocusRepositoryProvider),
        ),
        // AI 总结报告已接真实后端，与整体 AI 数据源分开装配。
        cameraAiSummaryRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraAiSummaryRepositoryProvider),
        ),
        // AI 搜索（关键词搜索 + AI 事件日历）接入代码已保留，与整体 AI 数据源分开
        // 装配；部署环境暂不具备时序/向量库，productionCameraAiSearchRepositoryProvider
        // 当前指向 Mock，环境就绪后替换该 provider 为 Remote 即可。
        cameraAiSearchRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraAiSearchRepositoryProvider),
        ),
        aiServiceRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionAiServiceRepositoryProvider),
        ),
        deviceServicePackageRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionDeviceServicePackageRepositoryProvider),
        ),
        cameraEventRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraEventRepositoryProvider),
        ),
        cameraRecordRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionCameraRecordRepositoryProvider),
        ),
        firstUseRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionFirstUseRepositoryProvider),
        ),
        // 组2 专属待机形象（home_idle_generation）已停用：不注入生产仓储 ⇒
        // repository 为 null ⇒ 调用点全部 no-op（2026-10-04）
        // homeIdleGenerationRepositoryProvider.overrideWith(
        //   (ref) => ref.watch(productionHomeIdleGenerationRepositoryProvider),
        // ),
        homeRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionHomeRepositoryProvider),
        ),
        happyTimeRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionHappyTimeRepositoryProvider),
        ),
        ordersRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionOrdersRepositoryProvider),
        ),
        petLikeRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionPetLikeRepositoryProvider),
        ),
        // 门店任务（爱心档案任务区 → 领取 → 到店扫码核销）：后端三条接口尚未
        // 实现，生产暂装配预览数据源打通 UI 闭环；契约落地后只需把
        // productionStoreTaskRepositoryProvider 换成 Remote，这里不动。
        storeTaskRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionStoreTaskRepositoryProvider),
        ),
        petCareRecordStoreProvider.overrideWith(
          (ref) => ref.watch(productionPetCareRecordStoreProvider),
        ),
        paymentGatewayProvider.overrideWith(
          (ref) => ref.watch(productionPaymentGatewayProvider),
        ),
        iapGatewayProvider.overrideWith(
          (ref) => ref.watch(productionIapGatewayProvider),
        ),
        petShareRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionPetShareRepositoryProvider),
        ),
        sessionExpirationNotifierProvider.overrideWith(
          (ref) => ref.watch(productionSessionExpirationNotifierProvider),
        ),
        sessionRestorerProvider.overrideWith(
          (ref) => ref.watch(productionSessionRestorerProvider),
        ),
        privacyConsentStoreProvider.overrideWith(
          (ref) => ref.watch(productionPrivacyConsentStoreProvider),
        ),
        // 埋点上报：真实接口（契约见 docs/后端接口契约修改.md，
        // 服务端路由待实现；FURBALL_ANALYTICS_ENABLED=false 可整体关停）。
        analyticsReporterProvider.overrideWith(
          (ref) => ref.watch(productionAnalyticsReporterProvider),
        ),
        petShareScannerBuilderProvider.overrideWith(
          (ref) => ref.watch(productionPetShareScannerBuilderProvider),
        ),
        appLinkSourceProvider.overrideWith(
          (ref) => ref.watch(productionAppLinkSourceProvider),
        ),
        // 知识问答已接真实后端（SSE 流式提问 + 每日免费额度 + 毛球扣费）。
        knowledgeQaRepositoryProvider.overrideWith(
          (ref) => ref.watch(productionKnowledgeQaRepositoryProvider),
        ),
      ],
      child: const FurballHomeApp(),
    ),
  );
}
