import '../home/home_failure_mapper.dart';
import '../home/home_repository.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import '../theme/pet_tokens.dart';
import 'happy_time_api.dart';
import 'happy_time_messages.dart';
import 'happy_time_models.dart';

/// 快乐时光的数据源：只提供可被用户挑选的云回看素材，以及旧版已上传成片。
///
/// 新保存的私人回忆由 `HappyTimeMemoryStore` 在本机长期持有，不经过这个接口；
/// 旧成片仍只读地并入时间流，所以保留 [getLibrary] 的 `videos` 部分。
abstract interface class HappyTimeRepository {
  Future<HomeResult<HappyTimeLibrary>> getLibrary({
    required String petId,
    RequestCancellation? cancellation,
  });
}

/// 按现有 `service_gateway` 契约读取云回看素材与旧版回忆视频。
final class RemoteHappyTimeRepository implements HappyTimeRepository {
  const RemoteHappyTimeRepository(this._api);

  final HappyTimeApi _api;

  @override
  Future<HomeResult<HappyTimeLibrary>> getLibrary({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    final materialsFuture = _perform(
      () => _api.getCloudRecordMaterials(cancellation: cancellation),
    );
    final videosFuture = _perform(
      () => _api.getMemoryVideos(cancellation: cancellation),
    );
    final materialsResult = await materialsFuture;
    final videosResult = await videosFuture;
    return HomeSucceeded<HappyTimeLibrary>(
      HappyTimeLibrary(
        materials: switch (materialsResult) {
          HomeSucceeded<List<HappyTimeMaterialClip>>(:final value) => value,
          HomeFailed<List<HappyTimeMaterialClip>>() =>
            const <HappyTimeMaterialClip>[],
        },
        videos: switch (videosResult) {
          HomeSucceeded<List<HappyTimeVideoFile>>(:final value) => value,
          HomeFailed<List<HappyTimeVideoFile>>() =>
            const <HappyTimeVideoFile>[],
        },
        materialsFailed:
            materialsResult is HomeFailed<List<HappyTimeMaterialClip>>,
        videosFailed: videosResult is HomeFailed<List<HappyTimeVideoFile>>,
      ),
    );
  }

  Future<HomeResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return HomeSucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return HomeFailed<T>(mapApiFailureToHomeFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return HomeFailed<T>(
        HomeFailure(
          kind: HomeFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return HomeFailed<T>(
        HomeFailure(
          kind: HomeFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}

/// 预览模式的线上演示素材；真实生产装配见 [RemoteHappyTimeRepository]。
final class PreviewHappyTimeRepository implements HappyTimeRepository {
  const PreviewHappyTimeRepository({
    this.messages = const HappyTimeMessageCatalog.chinese(),
  });

  final HappyTimeMessageCatalog messages;

  @override
  Future<HomeResult<HappyTimeLibrary>> getLibrary({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    if (cancellation?.isCancelled ?? false) {
      return const HomeFailed<HappyTimeLibrary>(
        HomeFailure(kind: HomeFailureKind.cancelled),
      );
    }
    return HomeSucceeded<HappyTimeLibrary>(
      buildPreviewHappyTimeLibrary(messages: messages),
    );
  }
}

const happyTimeOnlineMaterialVideos = <String>[
  'https://xiaohe-public-1311597033.cos.ap-nanjing.myqcloud.com/vedio/dog1.mp4',
  'https://xiaohe-public-1311597033.cos.ap-nanjing.myqcloud.com/vedio/dog2.mp4',
  'https://xiaohe-public-1311597033.cos.ap-nanjing.myqcloud.com/vedio/dog3.mp4',
];

/// 预览用三条真实视频素材；新保存的记忆不依赖这里的数据。
HappyTimeLibrary buildPreviewHappyTimeLibrary({
  DateTime? today,
  HappyTimeMessageCatalog messages = const HappyTimeMessageCatalog.chinese(),
}) {
  final now = today ?? DateTime.now();
  final localToday = DateTime(now.year, now.month, now.day);
  final yesterday = localToday.subtract(const Duration(days: 1));
  final threeDaysAgo = localToday.subtract(const Duration(days: 3));
  return HappyTimeLibrary(
    materials: List<HappyTimeMaterialClip>.unmodifiable(<HappyTimeMaterialClip>[
      for (var index = 0; index < happyTimeOnlineMaterialVideos.length; index++)
        HappyTimeMaterialClip(
          id: 'dog${index + 1}',
          title: messages.previewClipTitle(index + 1),
          meta: messages.previewClipMeta(index + 1),
          duration: messages.emptyDurationLabel,
          imageAsset: PetAssets.petSamoyed,
          capturedAt: switch (index) {
            0 => DateTime(
              localToday.year,
              localToday.month,
              localToday.day,
              14,
              38,
            ),
            1 => DateTime(
              yesterday.year,
              yesterday.month,
              yesterday.day,
              15,
              6,
            ),
            _ => DateTime(
              threeDaysAgo.year,
              threeDaysAgo.month,
              threeDaysAgo.day,
              10,
              0,
            ),
          },
          videoUrl: happyTimeOnlineMaterialVideos[index],
        ),
    ]),
    videos: const <HappyTimeVideoFile>[],
  );
}
