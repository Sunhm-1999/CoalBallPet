import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../network/api_client.dart';
import '../../pet_translator/pet_translator_api.dart';
import '../../pet_translator/pet_translator_repository.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';

/// 宠物翻译的独立 HTTP 客户端。
///
/// 翻译服务是**公开接口**（`https://maoqiu1.zhushiai.com/pet/`），不挂登录态，
/// 因此不经过 `AuthenticatedApiClient`，也不加任何鉴权头；传输层仍复用全 App 的
/// [apiTransportProvider] 与网络可达性上报，断网整页接管与其它接口一致。
///
/// 基地址走 `AppConfig.petTranslateBaseUri`（末尾保证 `/`），接口路径是相对路径
/// `v1/translate`，拼接结果为 `/pet/v1/translate`，不会重复 `/pet`。
final petTranslatorApiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final reachability = ref.watch(networkReachabilityProvider.notifier);
  return ApiClient(
    config.petTranslateBaseUri,
    ref.watch(apiTransportProvider),
    config.requestTimeout,
    onReachability: (reachable) => reachable
        ? reachability.reportReachable()
        : reachability.reportUnreachable(),
  );
});

/// 翻译接口（生产装配）：公开 ApiClient + 一次上传 / 解析。
final productionPetTranslatorRepositoryProvider =
    Provider<PetTranslatorRepository>((ref) {
      return RemotePetTranslatorRepository(
        PetTranslatorApi(ref.watch(petTranslatorApiClientProvider)),
      );
    });

/// 页面使用的翻译数据源。
///
/// 默认直接走生产实现；预览 / 页面测试可用 `overrideWithValue` 注入 fake。
final petTranslatorRepositoryProvider = Provider<PetTranslatorRepository>(
  (ref) => ref.watch(productionPetTranslatorRepositoryProvider),
);
