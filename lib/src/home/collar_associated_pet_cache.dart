import '../app/in_flight_task.dart';
import 'home_models.dart';

/// 「设备 → 关联宠物」解析结果缓存（项圈设备头像 / 绑定宠物行共用）。
///
/// AGENTS §7/§50：共享缓存必须是 Provider 注入的实例，不得写成模块级全局
/// 可变 Map（原实现的 `_associatedPetCache` 无清理、跨账号长期留存）。
///
/// 除了按 deviceId 复用已解析结果，同一 deviceId 的**在飞解析也会合并**：
/// 设备卡片头部与「绑定宠物」行同时挂载时，原实现会让每个宠物各发一次
/// `getDashboard`（§7.4）。解析失败/未命中**不缓存**，允许下次进入页面重试。
final class CollarAssociatedPetCache {
  CollarAssociatedPetCache({this.maxEntries = 32});

  /// 最多保留的解析结果条数（设备数有限，留上界避免长期累积）。
  final int maxEntries;

  final Map<String, HomePet> _resolved = <String, HomePet>{};
  final InFlightTaskMap<HomePet?> _inFlight = InFlightTaskMap<HomePet?>();

  /// 已解析到的关联宠物；未解析过或未命中返回 null。
  HomePet? resolved(String deviceId) => _resolved[deviceId];

  /// 丢弃某台设备已解析的关联宠物。
  ///
  /// 项圈绑定 / 换绑宠物成功后调用：旧的「设备 → 宠物」结果已失效，下一次解析必须
  /// 重新按新关系匹配（否则头像会停留在换绑前那只宠物）。
  void evict(String deviceId) {
    if (deviceId.isEmpty) return;
    _resolved.remove(deviceId);
  }

  /// 丢弃所有指向 [petId] 的已解析结果（宠物删除后清理）。
  ///
  /// 设备关系本身由服务端收口；这里只清 UI 侧「设备 → 关联宠物」的内存缓存，
  /// 避免删除后设备卡头像 / 绑定行还短暂显示已删除的宠物。
  void evictPet(String petId) {
    final id = petId.trim();
    if (id.isEmpty) return;
    _resolved.removeWhere((_, pet) => pet.petId == id);
  }

  /// 清空全部「设备 → 关联宠物」解析结果与在飞槽位（账号注销成功后清理）。
  ///
  /// 注销后旧账号的设备关系全部作废：即便设备列表稍后才刷新，也不该再让设备卡
  /// 短暂显示上一账号的宠物。
  void clear() {
    _resolved.clear();
    _inFlight.clear();
  }

  /// 取 [deviceId] 的关联宠物：命中缓存直接返回，同刻并发共享同一在飞解析；
  /// 未命中时执行 [resolveFresh]（调用方负责实际的 deviceCapabilities 匹配）。
  Future<HomePet?> resolve(
    String deviceId,
    Future<HomePet?> Function() resolveFresh,
  ) {
    if (deviceId.isEmpty) return Future<HomePet?>.value();
    final cached = _resolved[deviceId];
    if (cached != null) return Future<HomePet?>.value(cached);
    return _inFlight.run(deviceId, () async {
      final pet = await resolveFresh();
      if (pet != null) {
        _resolved[deviceId] = pet;
        while (_resolved.length > maxEntries) {
          _resolved.remove(_resolved.keys.first);
        }
      }
      return pet;
    });
  }
}
