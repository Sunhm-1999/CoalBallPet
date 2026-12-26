import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../network/api_client.dart';
import '../../pet_food/pet_food_messages.dart';
import '../../pet_food/pet_food_scan_agent.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';

/// 「能不能吃」拍照识别的客户端直连数据源。
///
/// 未配置 API Key 时返回 `null`：页面据此明确提示「识别服务未配置」，**不退回演示
/// 数据**（演示条目会把一张随便拍的照片说成苹果/巧克力，用户会当真）。
///
/// Key 只从本地 `.env`（`--dart-define-from-file=.env` 的
/// `PET_FOOD_SCAN_DASHSCOPE_API_KEY`）或 `--dart-define` 注入，仓库不保存明文（编译后
/// 仍会随安装包分发）；APP_ID 是应用标识（非密钥），默认值写在 [AppConfig]。
final petFoodScanAgentProvider = Provider<PetFoodScanAgent?>((ref) {
  final config = ref.watch(appConfigProvider);
  if (!config.hasPetFoodScanApiKey) return null;
  final messages = PetFoodMessageCatalog(config.language);
  // `ApiClient` 用 `Uri.resolve` 拼相对路径：基址必须以 `/` 结尾，否则最后一段会被
  // 相对路径替换掉（`.../api/v1` + `apps/...` → `.../api/apps/...`）。
  final baseUrl = config.petFoodScanBaseUrl.trim().endsWith('/')
      ? config.petFoodScanBaseUrl.trim()
      : '${config.petFoodScanBaseUrl.trim()}/';
  return PetFoodScanAgent(
    ApiClient(
      Uri.parse(baseUrl),
      ref.watch(apiTransportProvider),
      config.requestTimeout,
    ),
    config.petFoodScanAppId,
    config.petFoodScanApiKey,
    fallbackNote: messages.scanFallbackNote,
    timeout: config.petFoodScanTimeout,
  );
});
