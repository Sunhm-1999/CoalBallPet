import '../store_task/store_task_models.dart';
import 'pet_care_models.dart';

/// Returns the store services that can support a care item.
///
/// Store tasks are still supplied by the backend. This mapping only groups
/// those existing services under the matching care detail page.
List<StoreTask> matchingPetCareStoreTasks(
  PetCareKind kind,
  List<StoreTask> tasks,
) {
  return List<StoreTask>.unmodifiable(
    tasks.where((task) => storeTaskSupportsPetCare(task, kind)),
  );
}

bool storeTaskSupportsPetCare(StoreTask task, PetCareKind kind) {
  final taskCode = task.taskCode.toLowerCase();
  final serviceName = task.serviceName.toLowerCase();

  bool matchesCodeOrService(List<String> codes, List<String> services) {
    return codes.any(taskCode.contains) || services.any(serviceName.contains);
  }

  return switch (kind) {
    PetCareKind.bath => matchesCodeOrService(
      const <String>['bath'],
      const <String>['洗澡'],
    ),
    PetCareKind.brushing => matchesCodeOrService(
      const <String>['brushing', 'grooming'],
      const <String>['梳毛', '去浮毛', '美容'],
    ),
    PetCareKind.ears => matchesCodeOrService(
      const <String>['ear', 'checkup'],
      const <String>['耳部', '洗耳', '体检'],
    ),
    PetCareKind.dental => matchesCodeOrService(
      const <String>['dental', 'oral', 'teeth'],
      const <String>['洗牙', '口腔', '牙齿'],
    ),
    PetCareKind.nails => matchesCodeOrService(
      const <String>['nail', 'paw', 'grooming'],
      const <String>['指甲', '脚垫', '美容'],
    ),
    PetCareKind.deworming => matchesCodeOrService(
      const <String>['deworm', 'parasite'],
      const <String>['驱虫'],
    ),
  };
}

/// 护理项 → 高德周边检索关键词（多个关键词用 `|` 分隔，高德按「任一命中」返回）。
///
/// 关键词只表达「这类服务通常在哪类门店做」，不按高德分类硬过滤：高德分类
/// （宠物用品店 / 宠物诊所 / 生活服务…）与门店实际服务口径并不一致，
/// 过滤反而会漏掉真实可预约的门店，最终由用户按门店名与地址自行判断。
String amapNearbyKeywordsFor(PetCareKind kind) => switch (kind) {
  PetCareKind.bath => '宠物洗澡',
  PetCareKind.brushing => '宠物美容',
  PetCareKind.ears => '宠物医院',
  PetCareKind.dental => '宠物洗牙|宠物医院',
  PetCareKind.nails => '宠物美容|宠物医院',
  PetCareKind.deworming => '宠物医院',
};
