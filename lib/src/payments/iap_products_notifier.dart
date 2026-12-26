import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import 'iap_models.dart';

/// StoreKit 商品目录状态：按商品 ID 缓存已拉取商品。
///
/// 仅 iOS 有意义：Android/网关缺失时 [products] 恒为空，业务侧按
/// `defaultTargetPlatform` 决定是否消费。
final class IapProductsState {
  IapProductsState({
    Map<String, IapProduct> products = const <String, IapProduct>{},
  }) : products = Map<String, IapProduct>.unmodifiable(products);

  final Map<String, IapProduct> products;

  IapProduct? productOf(String productId) => products[productId];
}

/// 按需拉取并缓存 StoreKit 商品（幂等：已缓存的 ID 不再重复请求）。
final class IapProductsNotifier extends Notifier<IapProductsState> {
  @override
  IapProductsState build() => IapProductsState();

  /// 拉取缺失的商品并合并进目录；网关缺失/非 iOS 场景静默跳过。
  Future<void> ensure(Iterable<String> productIds) async {
    final gateway = ref.read(iapGatewayProvider);
    if (gateway == null) return;
    final missing = <String>{
      for (final id in productIds)
        if (id.isNotEmpty && !state.products.containsKey(id)) id,
    };
    if (missing.isEmpty) return;
    List<IapProduct> fetched;
    try {
      fetched = await gateway.fetchProducts(missing.toList(growable: false));
    } on Object {
      return; // 拉取失败保留现有目录，调用方按不可用处理。
    }
    if (fetched.isEmpty) return;
    final merged = <String, IapProduct>{...state.products};
    for (final product in fetched) {
      merged[product.productId] = product;
    }
    state = IapProductsState(products: merged);
  }
}

final iapProductsProvider =
    NotifierProvider<IapProductsNotifier, IapProductsState>(
      IapProductsNotifier.new,
    );
