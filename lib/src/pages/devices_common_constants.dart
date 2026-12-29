// 设备页共享常量。

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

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
const deviceFeederLiveAsset = 'assets/pet_app/profile-about-samoyed.png';

/// 五款设备共用的产品图（透明底 PNG，一款型号一张）。
const deviceWaterProductAsset = PetAssets.deviceWater;
const deviceFeederProductAsset = PetAssets.deviceFeeder;
const deviceLitterProductAsset = PetAssets.deviceLitter;
const deviceCollarProductAsset = PetAssets.deviceCollar;

/// 设备卡片右侧数据面板占卡片内容宽度的比例。
///
/// 喂食器 / 饮水机 / 猫砂盆三张卡片共用：透明底产品图放在左侧，右侧用于展示数据，
/// 数据整体靠右、不压住产品主体。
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
