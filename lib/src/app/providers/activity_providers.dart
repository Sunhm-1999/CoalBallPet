import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../activity/activity_repository.dart';
import '../../activity/activity_track_path_resolver.dart';
import '../../activity/activity_track_snap_service.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';

/// 客户端「贴路」兜底服务（高德 Web 服务路径规划）。
///
/// 注入**共享** `http.Client`（与逆地理编码同一套约定）：每次轨迹页现算可能
/// 连发多条路径规划请求，连接复用比每次新建 client 省一个 TLS 往返。
/// 实例级区间缓存随 Provider 存活，跨日期、跨页面复用同一对坐标的结果。
final activityTrackSnapServiceProvider = Provider<ActivityTrackSnapService>((
  ref,
) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ActivityTrackSnapService(client: client);
});

/// 贴路几何解析器：服务端优先、客户端兜底（见 [ActivityTrackPathResolver]）。
final activityTrackPathResolverProvider = Provider<ActivityTrackPathResolver>((
  ref,
) {
  return ActivityTrackPathResolver(
    repository:
        ref.watch(activityRepositoryProvider) ??
        const PreviewActivityRepository(),
    snapService: ref.watch(activityTrackSnapServiceProvider),
    // 地图能力关闭时不许客户端现算（服务端贴路也已停调高德）：只认服务端结果。
    // 另外保留测试环境的全局开关（见 [ActivityTrackSnapService.shouldAttemptNetwork]）。
    allowClientFallback:
        ref.watch(amapAvailableProvider) &&
        ActivityTrackSnapService.shouldAttemptNetwork,
  );
});
