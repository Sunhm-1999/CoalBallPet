// 毛球摄像机「消息详情」升级入口判定（对齐 xiaohe `MessageUpgradeConfig`）。
//
// 依据设备套餐台账（`deviceServicePackageStateProvider`）解析「云回看 / 全能 AI」
// 开通状态，按 xiaohe `MessageUpgradeConfig.forDevice` 的四态规则决定消息详情页
// 是否展示升级入口及其形态：都未开通 → AI+云回看；只开 AI → 云回看；
// 只开云回看 → 全能 AI；都开通 → 不展示。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_repository.dart';

/// 消息详情页升级入口形态（与 xiaohe `MessageUpgradeKind` 对应）。
enum CameraMessageUpgradeKind { cloud, ai, aiCloud }

/// 套餐对比行（升级目标 vs 当前状态；值为 `null` 时展示勾/叉）。
final class CameraMessageUpgradeRow {
  const CameraMessageUpgradeRow(
    this.label,
    this.upgradedValue,
    this.currentValue,
  );

  /// 权益名称（如「消息类型」「AI 万物检测」）。
  final String label;

  /// 升级后表现；`null` 表示该行用「✓」表达。
  final String? upgradedValue;

  /// 当前表现；`null` 表示该行用「×」表达。
  final String? currentValue;
}

/// 消息详情页升级入口配置：入口显隐 + 按钮文案 + 活动卡文案。
final class CameraMessageUpgradeConfig {
  const CameraMessageUpgradeConfig({
    required this.kind,
    required this.buttonText,
    required this.activityTitle,
    required this.upgradedTitle,
    required this.currentTitle,
    required this.rows,
  });

  /// 入口形态。
  final CameraMessageUpgradeKind kind;

  /// 底部升级按钮文案。
  final String buttonText;

  /// 升级活动卡标题。
  final String activityTitle;

  /// 对比表「升级目标」列头。
  final String upgradedTitle;

  /// 对比表「当前状态」列头。
  final String currentTitle;

  /// 套餐对比行（const 列表，深度不可变）。
  final List<CameraMessageUpgradeRow> rows;

  /// 只开通全能 AI：引导升级云回看。
  static const cloud = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.cloud,
    buttonText: '升级云回看',
    activityTitle: '升级云回看即可查看完整视频',
    upgradedTitle: '云回看升级包',
    currentTitle: '存储卡',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('离线看录像', '可查看', '不可查看'),
      CameraMessageUpgradeRow('录像备份', '损坏也能看', '损坏不可查看'),
      CameraMessageUpgradeRow('存储空间', '空间无上限\n录多少存多少', '卡容量限制'),
      CameraMessageUpgradeRow('存储周期', '录像可存7-365天', '卡容量限制'),
      CameraMessageUpgradeRow('录像远程下载', '支持', '不支持'),
    ],
  );

  /// 只开通云回看：引导升级全能 AI。
  static const ai = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.ai,
    buttonText: '升级全能AI服务',
    activityTitle: '升级全能AI，让报警更智能',
    upgradedTitle: '全能AI',
    currentTitle: '当前',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('AI 万物检测', null, null),
      CameraMessageUpgradeRow('AI 搜索', null, null),
      CameraMessageUpgradeRow('AI 总结', null, null),
      CameraMessageUpgradeRow('AI 事件描述', null, null),
    ],
  );

  /// 都未开通：引导升级「AI + 云回看」组合。
  static const aiCloud = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.aiCloud,
    buttonText: '升级全能AI云回看',
    activityTitle: '"AI + 云回看"更智能',
    upgradedTitle: '全能AI云回看',
    currentTitle: '未升级',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('消息类型', '完整视频片段', '图片'),
      CameraMessageUpgradeRow('存储时长', '7天', '1天'),
      CameraMessageUpgradeRow('AI 万物检测', null, null),
      CameraMessageUpgradeRow('AI 搜索', null, null),
      CameraMessageUpgradeRow('AI 总结', null, null),
      CameraMessageUpgradeRow('AI 事件描述', null, null),
    ],
  );

  /// 只有云回看权益的设备（喂食器等没有全能 AI 的设备）：只按云回看开通
  /// 状态决定是否展示「升级云回看」营销位，不出现 AI / AI+云回看套餐。
  ///
  /// 已开通云回看时返回 `null`，与摄像机「权益都开通后不展示升级入口」一致。
  static CameraMessageUpgradeConfig? forCloudOnly({
    required bool hasCloud,
    AppLanguage language = AppLanguage.chinese,
  }) {
    if (hasCloud) return null;
    return language == AppLanguage.english ? cloudEn : cloud;
  }

  /// 四态判定（与 xiaohe `MessageUpgradeConfig.forDevice` 一致）。
  ///
  /// [hasAi] 为当前设备是否开通全能 AI（含组合包）；[hasCloud] 为是否开通
  /// 云回看。两者都开通时不展示升级入口，返回 `null`。
  /// [language] 决定返回中文表还是英文表（缺省中文，与既有口径一致）。
  static CameraMessageUpgradeConfig? forDevice({
    required bool hasAi,
    required bool hasCloud,
    AppLanguage language = AppLanguage.chinese,
  }) {
    if (hasAi && hasCloud) return null;
    final english = language == AppLanguage.english;
    if (hasAi) return english ? cloudEn : cloud;
    if (hasCloud) return english ? aiEn : ai;
    return english ? aiCloudEn : aiCloud;
  }

  /// 只开通全能 AI：引导升级云回看（英文表）。
  static const cloudEn = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.cloud,
    buttonText: 'Upgrade Cloud Playback',
    activityTitle: 'Upgrade to watch full video clips',
    upgradedTitle: 'Cloud Playback',
    currentTitle: 'Memory Card',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('Watch offline', 'Yes', 'No'),
      CameraMessageUpgradeRow(
        'Video backup',
        'Survives damage',
        'Lost if damaged',
      ),
      CameraMessageUpgradeRow(
        'Storage',
        'No limit\nSave everything',
        'Card capacity',
      ),
      CameraMessageUpgradeRow('Retention', 'Keep 7-365 days', 'Card capacity'),
      CameraMessageUpgradeRow('Remote download', 'Yes', 'No'),
    ],
  );

  /// 只开通云回看：引导升级全能 AI（英文表）。
  static const aiEn = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.ai,
    buttonText: 'Upgrade to All-Round AI',
    activityTitle: 'Upgrade to All-Round AI for smarter alerts',
    upgradedTitle: 'All-Round AI',
    currentTitle: 'Current',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('AI object detection', null, null),
      CameraMessageUpgradeRow('AI search', null, null),
      CameraMessageUpgradeRow('AI summary', null, null),
      CameraMessageUpgradeRow('AI event descriptions', null, null),
    ],
  );

  /// 都未开通：引导升级「AI + 云回看」组合（英文表）。
  static const aiCloudEn = CameraMessageUpgradeConfig(
    kind: CameraMessageUpgradeKind.aiCloud,
    buttonText: 'Upgrade to All-Round AI + Cloud',
    activityTitle: '"AI + Cloud Playback" is smarter',
    upgradedTitle: 'All-Round AI + Cloud',
    currentTitle: 'Not upgraded',
    rows: <CameraMessageUpgradeRow>[
      CameraMessageUpgradeRow('Message type', 'Full video clips', 'Images'),
      CameraMessageUpgradeRow('Retention', '7 days', '1 day'),
      CameraMessageUpgradeRow('AI object detection', null, null),
      CameraMessageUpgradeRow('AI search', null, null),
      CameraMessageUpgradeRow('AI summary', null, null),
      CameraMessageUpgradeRow('AI event descriptions', null, null),
    ],
  );
}

/// 解析设备云回看开通状态（入口事件回调使用，不依赖 autoDispose 生命周期）。
///
/// 优先取已加载的台账状态；台账未加载时直接查数据源，避免进入详情页前
/// 展示与真实权益不符的升级入口。预览/测试无台账数据源时回退 [fallback]。
Future<bool> resolveDeviceCloudPlayback(
  WidgetRef ref, {
  required String license,
  required bool fallback,
}) async {
  final repository = ref.read(deviceServicePackageRepositoryProvider);
  if (repository == null) return fallback;
  final loaded = ref.read(deviceServicePackageStateProvider(license)).ledger;
  if (loaded != null) return loaded.hasCloudPlayback;
  final result = await repository.getServicePackages(license: license);
  return result is OrdersSucceeded<DeviceServicePackageLedger>
      ? result.value.hasCloudPlayback
      : fallback;
}
