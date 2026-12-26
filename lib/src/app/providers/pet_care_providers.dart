import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:coordtransform_dart/coordtransform_dart.dart';
import 'package:geolocator/geolocator.dart';

import '../../pet_care/pet_care_store_tasks.dart';
import '../../store_task/nearby_store_models.dart';
import '../../store_task/nearby_store_search_notifier.dart';

import '../../pet_care/pet_care_messages.dart';
import '../../pet_care/pet_care_models.dart';
import 'infrastructure_providers.dart';
import '../../pet_care/pet_care_record_store.dart';
import '../../pet_care/pet_care_records_notifier.dart';
import '../../pet_care/pet_care_service_api.dart';
import '../../pet_care/preview_pet_care_record_store.dart';
import '../../pet_care/remote_pet_care_record_store.dart';
import '../../store_task/store_task_repository.dart';
import '../../store_task/store_task_controller_notifier.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';

final petCareMessagesProvider = Provider<PetCareMessageCatalog>(
  (ref) => PetCareMessageCatalog(ref.watch(appLanguageProvider)),
);

final productionPetCareRecordStoreProvider = Provider<PetCareRecordStore>((
  ref,
) {
  // 门店演示链路（`storeTaskRepositoryProvider` 是 Preview）下补几项护理经历，
  // 数据留在本机；生产链路下护理记录走服务端，App 手动补录与门店核销回写共用同一份事实。
  if (ref.watch(storeTaskRepositoryProvider) is PreviewStoreTaskRepository) {
    return PreviewPetCareRecordStore(
      SharedPreferencesPetCareRecordStore(ref.watch(sharedPreferencesProvider)),
    );
  }
  return RemotePetCareRecordStore(
    PetCareServiceApi(ref.watch(authenticatedApiClientProvider)),
  );
});

final petCareRecordsProvider =
    NotifierProvider<PetCareRecordsNotifier, PetCareRecordsState>(
      PetCareRecordsNotifier.new,
    );

/// 护理页「附近门店」卡的数据：服务端合作门店为主表，按实际距离排序。
///
/// - 门店只来自服务端门店任务（`storeTaskStateProvider`，带奖励与到店核销）；
/// - `nearbyStoreSearchProvider` 的高德商家只在品牌 + 分店匹配时补电话 / 评分 /
///   营业时间 / 门店图，**纯高德商家不进表**；
/// - 无合作门店时不发高德检索，直接返回空表；无定位或无坐标的行不显示距离，
///   也不参与距离排序（保留原有顺序排在末尾）。
///
/// [status] 供页面渲染加载中 / 失败重试：有定位时先等第一轮周边检索出结果（成功或
/// 失败）再整表展示，避免「先出一家、再补一屏」；失败优先、其次加载中，
/// 最后才是「加载完成但没有门店」。
final nearbyPetCareStoresProvider =
    Provider.family<
      ({StoreTaskLoadStatus status, List<NearbyStore> stores}),
      PetCareKind
    >((ref, kind) {
      final tasks = matchingPetCareStoreTasks(
        kind,
        ref.watch(storeTaskStateProvider.select((state) => state.tasks)),
      ).toList();
      final taskStatus = ref.watch(
        storeTaskStateProvider.select((state) => state.status),
      );
      final search = tasks.isEmpty
          ? NearbyStoreSearchState.initial
          : ref.watch(nearbyStoreSearchProvider(amapNearbyKeywordsFor(kind)));

      // 高德只接受 GCJ-02；CoordinateTransformUtil 返回 [经度, 纬度]。
      NearbyStoreDistanceLookup? distanceFromDevice;
      final location = ref.watch(phoneLocationProvider).asData?.value;
      if (location != null) {
        final point = CoordinateTransformUtil.wgs84ToGcj02(
          location.longitude,
          location.latitude,
        );
        distanceFromDevice = (latitude, longitude) =>
            Geolocator.distanceBetween(point[1], point[0], latitude, longitude);
      }
      final stores = buildNearbyStores(
        tasks: tasks,
        places: search.places,
        distanceFromDevice: distanceFromDevice,
      );
      // 「进来一起加载一起显示」：门店任务（本地/服务端）先到、附近商家后到时，
      // 不要先把半张表渲染出来再补——有定位时等第一轮周边检索出结果（成功或失败）
      // 再整表展示。用户主动「查询附近」刷新时不进这个等待（`hasLoaded` 已为 true），
      // 旧列表继续留在屏幕上，不闪。
      final waitingForNearby =
          tasks.isNotEmpty &&
          location != null &&
          !search.hasLoaded &&
          search.status != NearbyStoreSearchStatus.error;
      final status = switch ((
        waitingForNearby,
        stores.isNotEmpty,
        taskStatus,
        search.status,
      )) {
        (true, _, _, _) => StoreTaskLoadStatus.loading,
        (_, true, _, _) => StoreTaskLoadStatus.ready,
        (_, _, StoreTaskLoadStatus.error, _) ||
        (_, _, _, NearbyStoreSearchStatus.error) => StoreTaskLoadStatus.error,
        (_, _, StoreTaskLoadStatus.loading, _) ||
        (
          _,
          _,
          _,
          NearbyStoreSearchStatus.loading,
        ) => StoreTaskLoadStatus.loading,
        _ => StoreTaskLoadStatus.ready,
      };
      return (status: status, stores: stores);
    });
