// 设备页共享常量。

import 'package:flutter/material.dart';

const deviceLitterDetailAsset = 'assets/pet_app/pet-golden-shaded.png';
const deviceCameraEventAsset = 'assets/pet_app/device-camera-event.png';

/// 项圈卡片 / 详情菜单共用的动作标签。
///
/// **这是值不是文案**：`DeviceKind.listActions` / `detailActions` 直接把它拼进
/// 动作列表，`DeviceFeatureKind.fromLabel`、页面路由与 `ValueKey` 都按中文字面值
/// 匹配；英文展示名在 `devices_common_types.dart` 的 `deviceActionLabelsEn` 里，
/// 展示处用 `deviceActionLabel(label, language)` 取。
const collarSharedFeatureActions = ['运动轨迹', '安全围栏'];
const deviceTextScaler = TextScaler.noScaling;
const deviceLitterLiveAsset = 'assets/pet_app/device-litter-live.jpg';
const deviceWaterProductAsset = 'assets/pet_app/device-water.webp';
const deviceFeederProductAsset = 'assets/pet_app/gear-feeder.jpg';
const deviceFeederLiveAsset = 'assets/pet_app/profile-about-samoyed.png';
const deviceLitterProductAsset = 'assets/pet_app/gear-litter.jpg';
const deviceCollarProductAsset = 'assets/pet_app/gear-collar.jpg';

/// 设备卡片数据带背景图：喂食器 / 饮水机 / 猫砂盆三张卡片共用一套暖色居家场景，
/// 与摄像头卡片的 [PetAssets.deviceCameraLive] 保持同一视觉语言。
const deviceFeederCardBackdrop = 'assets/pet_app/device-feeder-card.jpg';
const deviceWaterCardBackdrop = 'assets/pet_app/device-water-card.jpg';
const deviceLitterCardBackdrop = 'assets/pet_app/device-litter-card.jpg';

/// 设备卡片右侧数据面板占卡片内容宽度的比例。
///
/// 喂食器 / 饮水机 / 猫砂盆三张卡片共用：背景照片里设备与宠物都在左侧约 1/3 处，
/// 右侧空白墙面正好用于展示数据，因此数据整体靠右、不压住画面主体。
const double deviceOverviewPanelFactor = 0.6;

/// 数据面板最大宽度（dp）：宽屏下卡片被拉宽时面板不再变宽，
/// 避免仪表盘与文字之间出现大片空白。
const double deviceOverviewPanelMaxWidth = 252;

/// 数据面板仪表环直径（dp）与窄屏下限：随面板宽度等比缩小，
/// 窄屏优先保住环右侧的文字列。
const double deviceOverviewRingSize = 92;
const double deviceOverviewRingMinSize = 78;

/// 猫砂盆卡片「排泄物存储量 / 猫砂余量」两行仪表环直径（dp）。
///
/// 该卡片右侧要上下并排两枚环、每枚环右侧还带指标文案列，因此直径小于
/// 单枚环的喂食器 / 饮水机卡片；两行在卡片固定高度内平分空间。
const double deviceLitterOverviewRingSize = 56;
