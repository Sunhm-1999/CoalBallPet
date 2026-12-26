import '../network/api_transport_types.dart';
import 'activity_repository.dart';
import 'activity_track_path.dart';
import 'activity_track_snap_service.dart';
import 'route_track_geometry.dart';

/// 贴路几何的统一解析链路（所有轨迹页面共用）：
///
/// 1. 先请求服务端 `activity/track_path`（契约见 `codex/api/service_gateway_api.md`）；
///    结果可用且**没有在本地判定为漂移的点上留下未补路的长弦**（见
///    [activityTrackPathCrossesDriftFix]）时直接采用；
/// 2. 服务端暂时给不出（`paths: []` / 404 未生成 / 失败）时，用
///    [ActivityTrackSnapService] 在客户端调高德路径规划现算（同一套阈值）；
/// 3. 都拿不到就返回 `null`，调用方继续用本地「去尖刺 + 圆角加密」几何。
///
/// 任何一步失败都不会抛错、不会阻塞轨迹展示。
class ActivityTrackPathResolver {
  const ActivityTrackPathResolver({
    required this.repository,
    required this.snapService,
    this.allowClientFallback = true,
  });

  final ActivityRepository repository;
  final ActivityTrackSnapService snapService;

  /// 是否允许客户端兜底现算（关掉后只认服务端结果，省高德配额）。
  final bool allowClientFallback;

  Future<ActivityTrackPath?> resolve({
    required String petId,
    required String license,
    required DateTime localDate,
    required List<RouteTrackFix> fixes,
    int algorithmVersion = ActivityTrackPath.clientAlgorithmVersion,
    RequestCancellation? cancellation,
  }) async {
    if (fixes.length < 2) return null;
    final pet = petId.trim();
    if (pet.isEmpty) return null;

    // 本地「去尖刺 + 分段」几何：既是兜底绘制几何，也是本地漂移判定的事实来源。
    final geometry = RouteTrackGeometry.fromFixes(fixes);

    final serverResult = await repository.getTrackPath(
      petId: pet,
      license: license,
      localDate: localDate,
      algorithmVersion: algorithmVersion,
      cancellation: cancellation,
    );
    if (cancellation?.isCancelled ?? false) return null;
    if (serverResult is ActivitySucceeded<ActivityTrackPath?>) {
      final serverPath = serverResult.value;
      if (serverPath != null &&
          serverPath.isUsable &&
          !activityTrackPathCrossesDriftFix(
            path: serverPath,
            geometry: geometry,
          )) {
        return serverPath;
      }
    }
    if (!allowClientFallback) return null;

    // 用与绘制同一份分段：段内补路、段间（物理空档）不补。
    if (geometry.fixIndexSegments.isEmpty) return null;
    return snapService.snap(
      fixes: fixes,
      fixIndexSegments: geometry.fixIndexSegments,
      petId: pet,
      license: license,
      date: localDate,
      cancellation: cancellation,
    );
  }
}
