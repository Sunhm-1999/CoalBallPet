import '../network/api_transport_types.dart';
import 'home_pet_like_api.dart';

/// 爱心补赞数据源（`POST /coalballpet/orders/pet_like/make_up`，见
/// `codex/api/service_gateway_api.md` 第 8.20 节）。
///
/// 其它 `pet_like` 路由及其模型已删除；失败时抛出 `ApiException` /
/// `FormatException`，由调用方处理。
abstract interface class PetLikeRepository {
  /// 补赞一个漏签的 UTC 自然日。
  Future<PetLikeMakeUpResult> makeUp({
    required String petId,
    required DateTime dateUtc,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });
}

/// 按契约实现的后端仓库。生产装配使用本实现，测试通过 Provider override
/// 注入 fake。
final class RemotePetLikeRepository implements PetLikeRepository {
  const RemotePetLikeRepository(this._api);

  final PetLikeApi _api;

  @override
  Future<PetLikeMakeUpResult> makeUp({
    required String petId,
    required DateTime dateUtc,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.makeUp(
    petId: petId,
    dateUtc: dateUtc,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );
}
