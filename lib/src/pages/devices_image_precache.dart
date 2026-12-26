// §6 P2-3 设备页资源预取策略。
//
// 预取只做一件事：把「首屏会画出来的图片」按展示侧 `cacheWidth` 的尺寸先解码
// 一次，让首帧少一次同步解码；不改变任何显示内容与几何。
//
// - 只在首次进入设备页时执行一次。此前 12 项预取挂在 `didChangeDependencies`
//   上无条件执行，键盘弹起/主题变化/旋转等任何依赖变化都会整套重跑；
// - 每项宽度取展示侧真实 `cacheWidth`。此前用的是未 Resize 的全尺寸 key，
//   而展示侧全部带 `cacheWidth`（`ResizeImage`），预热的 key 根本不会被读取——
//   等于白解码，其中两张宠物 idle 全尺寸图（home-samoyed-idle.webp 2.8MB、
//   home-cat-generic-idle.webp 0.9MB）最贵；
// - 详情层/浮层里的大图（camera 详情 900、命令抓图 720 等）仍在打开时按需解码，
//   与改造前一致。

import '../theme/pet_tokens.dart';
import 'devices_common_constants.dart';

/// 单条预取目标：资源路径 + 展示侧解码宽度。
final class DeviceImagePrecacheTarget {
  const DeviceImagePrecacheTarget(this.asset, this.width);

  final String asset;

  /// 展示侧 `Image.asset(..., cacheWidth:)` 使用的宽度，保证预热 key 与
  /// 实际渲染读取的 key 一致。
  final int width;
}

/// 设备页首屏预取清单（[petImage] 为当前选中宠物的本地形象图）。
List<DeviceImagePrecacheTarget> deviceImagePrecacheTargets({
  required String petImage,
}) {
  return <DeviceImagePrecacheTarget>[
    // 底部导航宠物头像：asset 与网络图加载/失败回退都是 108
    // （`pet_bottom_nav.dart`）。两种物种都预热，切换宠物后同样命中。
    if (petImage.isNotEmpty) DeviceImagePrecacheTarget(petImage, 108),
    const DeviceImagePrecacheTarget(PetAssets.homeSamoyedIdle, 108),
    const DeviceImagePrecacheTarget(PetAssets.homeCatGenericIdle, 108),
    // 设备商品缩略图（`DeviceProductCard`，96）。
    const DeviceImagePrecacheTarget(deviceFeederProductAsset, 96),
    const DeviceImagePrecacheTarget(deviceLitterProductAsset, 96),
    const DeviceImagePrecacheTarget(deviceCollarProductAsset, 96),
    const DeviceImagePrecacheTarget(deviceWaterProductAsset, 96),
    const DeviceImagePrecacheTarget(PetAssets.deviceCamera, 96),
    // 设备卡实况图：列表卡一律按 700 解码（`DeviceLiveImage` 非 detail 分支，
    // `devices_common_display.dart:286` 的 `detail ? 900 : 700`）。
    // 摄像机列表卡用 device-camera-live.jpg（1536×1024）——此前清单漏了它，
    // 首帧仍要同步解码；喂食器/饮水机/项圈列表卡的 `_ => PetAssets.petSamoyed`
    // 同样漏预热（该素材在导航处只预热了 108，与 700 不是同一个 key）。
    const DeviceImagePrecacheTarget(deviceLitterLiveAsset, 700),
    const DeviceImagePrecacheTarget(PetAssets.deviceCameraLive, 700),
    const DeviceImagePrecacheTarget(PetAssets.petSamoyed, 700),
    // 喂食器详情视频区（224dp ⇒ 900）：详情层大图按策略是「打开时按需解码」，
    // 此项为既有预热保留（体积小，且不改变详情打开时序）。
    const DeviceImagePrecacheTarget(deviceFeederLiveAsset, 900),
    // 消息详情头像 120（详情大图 900 按需解码）。
    const DeviceImagePrecacheTarget(deviceCameraEventAsset, 120),
  ];
}

/// 设备页图片预取执行器：保证整套预取在一个页面实例内只跑一次。
final class DeviceImagePrecache {
  DeviceImagePrecache(this._warm);

  /// 实际执行预取的注入点（生产为 `precacheImage(ResizeImage(...))`）。
  final void Function(DeviceImagePrecacheTarget target) _warm;

  bool _done = false;

  /// 是否已执行过预取。
  bool get done => _done;

  /// 首次调用时按 [petImage] 生成清单并逐项预热；重复调用不做事。
  void warmOnce({required String petImage}) {
    if (_done) return;
    _done = true;
    for (final target in deviceImagePrecacheTargets(petImage: petImage)) {
      _warm(target);
    }
  }
}
