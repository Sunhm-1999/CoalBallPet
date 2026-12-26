import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../analytics/analytics_api.dart';
import '../../analytics/analytics_app_context.dart';
import '../../analytics/analytics_client.dart';
import '../../analytics/analytics_common_context.dart';
import '../../analytics/analytics_identity.dart';
import '../../analytics/analytics_queue.dart';
import '../../analytics/analytics_reporter.dart';
import '../../analytics/analytics_transport.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';

/// 埋点总开关（编译期常量，默认开启）。
///
/// 上报接口尚未上线时，可用 `--dart-define=FURBALL_ANALYTICS_ENABLED=false`
/// 一次性关停全部埋点请求。
const bool kAnalyticsEnabled = bool.fromEnvironment(
  'FURBALL_ANALYTICS_ENABLED',
  defaultValue: true,
);

/// 干跑开关：只打调试日志、不发网络请求（联调核对字段用）。
const bool kAnalyticsDryRun = bool.fromEnvironment(
  'FURBALL_ANALYTICS_DRYRUN',
  defaultValue: false,
);

/// 分发渠道（`appstore` / `official` / `test`，缺省 `unknown`）。
const String kAnalyticsChannel = String.fromEnvironment(
  'FURBALL_CHANNEL',
  defaultValue: 'unknown',
);

/// 埋点上报入口（历史接口）：保留给早期 19 个点位与预览环境。
///
/// 新点位一律使用 [analyticsClientProvider]：它提供 v2 信封、页面曝光、流程栈、
/// 采样与批量上报能力；本 provider 只为兼容既有调用点存在。
final analyticsReporterProvider = Provider<AnalyticsReporter>(
  (ref) => const NoOpAnalyticsReporter(),
);

/// App 属性来源（平台 / 版本号 / 包名 / 系统版本 / 网关档位）。
final analyticsAppContextSourceProvider = Provider<AnalyticsAppContextSource>(
  (ref) => PackageInfoAnalyticsAppContextSource(
    environment: ref.watch(appConfigProvider).environment,
  ),
);

/// 公共属性来源（语言 / 时区 / 屏幕 / 渠道）。
final analyticsCommonContextSourceProvider =
    Provider<AnalyticsCommonContextSource>(
      (ref) => DefaultAnalyticsCommonContextSource(channel: kAnalyticsChannel),
    );

/// 历史上报通道（`POST /public/analytics/events` 的单事件形态）。
final analyticsApiProvider = Provider<AnalyticsEventUploader>(
  (ref) => AnalyticsApi(ref.watch(apiClientProvider)),
);

/// 生产实现：拼 ID + 采集属性 + 上报真实接口（仅历史接口使用）。
final productionAnalyticsReporterProvider = Provider<AnalyticsReporter>((ref) {
  if (!kAnalyticsEnabled) return const NoOpAnalyticsReporter();
  return RemoteAnalyticsReporter(
    ref.watch(analyticsApiProvider),
    ref.watch(analyticsAppContextSourceProvider),
  );
});

/// 上报通道：生产用 HTTP，干跑模式只打日志。
final analyticsTransportProvider = Provider<AnalyticsTransport>((ref) {
  if (kAnalyticsDryRun) return const DryRunAnalyticsTransport();
  return HttpAnalyticsTransport(
    baseUrl: ref.watch(appConfigProvider).gatewayBaseUrl,
  );
});

/// 上报队列（内存 + 落盘 + 批量 + 重试）。
final analyticsClientProvider = Provider<AnalyticsClient>((ref) {
  late final AnalyticsClient client;
  final AnalyticsClientConfig config = AnalyticsClientConfig(
    enabled: kAnalyticsEnabled,
    appContextSource: ref.watch(analyticsAppContextSourceProvider),
    commonContextSource: ref.watch(analyticsCommonContextSourceProvider),
    identityStore: PreferencesAnalyticsIdentityStore(
      // 合规硬约束：未同意隐私协议时不允许生成安装 ID（docs/埋点方案/05 §5）。
      consentAccepted: () =>
          ref.read(privacyConsentStoreProvider).hasAccepted(),
    ),
    transport: ref.watch(analyticsTransportProvider),
  );
  final AnalyticsQueue queue = AnalyticsQueue(
    transport: config.transport,
    storage: FileAnalyticsQueueStorage(),
    // 队列在 flush 时才回调这里组装信封；此时 client 一定已经构造完成。
    buildBatch: (reports) => client.buildBatch(reports),
  );
  client = AnalyticsClient(
    appContextSource: config.appContextSource,
    commonContextSource: config.commonContextSource,
    identityStore: config.identityStore,
    queue: queue,
    enabled: config.enabled,
  );
  ref.onDispose(client.dispose);
  return client;
});

/// [AnalyticsClient] 的装配参数（只在本文件内使用，避免 provider 之间循环依赖）。
final class AnalyticsClientConfig {
  const AnalyticsClientConfig({
    required this.enabled,
    required this.appContextSource,
    required this.commonContextSource,
    required this.identityStore,
    required this.transport,
  });

  /// 是否启用埋点。
  final bool enabled;

  /// App 属性来源。
  final AnalyticsAppContextSource appContextSource;

  /// 公共属性来源。
  final AnalyticsCommonContextSource commonContextSource;

  /// 身份存储（安装 ID / 会话 ID / 启动计数）。
  final AnalyticsIdentityStore identityStore;

  /// 上报通道。
  final AnalyticsTransport transport;
}
