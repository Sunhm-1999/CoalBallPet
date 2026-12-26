import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pet_food/pet_food_buy_store_api.dart';
import '../../pet_food/pet_food_buy_store_notifier.dart';
import 'infrastructure_providers.dart';

/// 「能不能吃 · 去哪买」线下购买门店目录接口客户端。
///
/// 页面 / Notifier 只依赖它，不直接拼 HTTP（AGENTS §36）。
final petFoodBuyStoreApiProvider = Provider<PetFoodBuyStoreApi>(
  (ref) => PetFoodBuyStoreApi(ref.watch(authenticatedApiClientProvider)),
);

/// 「去哪买」门店列表的唯一状态：服务端购买门店目录为主表，高德同名商家补展示资料。
///
/// 列表只在用户进入搭配详情页时按手机定位拉一次；重新定位 / 重试走
/// [PetFoodBuyStoresNotifier.load]，不做轮询。
final petFoodBuyStoresProvider =
    NotifierProvider<PetFoodBuyStoresNotifier, PetFoodBuyStoresState>(
      PetFoodBuyStoresNotifier.new,
    );
