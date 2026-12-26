import '../network/api_transport_types.dart';
import 'home_pet_like_api.dart';

/// 爱心点赞业务失败分类（HTTP code + 机器码统一归类）。
///
/// 当前 UI 只消费 submit（触顶/离线队列），补赞/冻结卡/兑换的错误分类为后续
/// UI 迭代预留，本期已随仓储一起就绪并由契约测试覆盖。
enum PetLikeFailureKind {
  conflict,
  invalidDate,
  makeUpOutOfWindow,
  invalidRedeemAmount,
  insufficientHearts,
  monthlyLimitReached,
  insufficientPoints,
  petNotFound,
  petAccessDenied,
  unauthenticated,
  rateLimited,
  serviceUnavailable,
  cancelled,
  timeout,
  connection,
  contract,
  other,
}

/// 爱心点赞数据源（`GET/POST /furball_home/orders/pet_like/*`，见
/// `codex/api/service_gateway_api.md` 第 8.20 节）。
///
/// 失败时抛出 `ApiException` / `FormatException`，由调用方 Notifier 统一
/// 转入离线队列或错误状态（与其他特征一致）。
abstract interface class PetLikeRepository {
  /// 拉取单只宠物爱心快照。
  Future<PetLikeServerSnapshot> fetchSnapshot({
    required String petId,
    RequestCancellation? cancellation,
  });

  /// 提交一次点赞；同一双击的离线补发必须复用 [idempotencyKey]。
  Future<PetLikeSubmitResult> submitLike({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 补赞一个漏签的 UTC 自然日。
  Future<PetLikeMakeUpResult> makeUp({
    required String petId,
    required DateTime dateUtc,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 购买一张冻结卡。
  Future<PetLikeFreezeResult> freeze({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 把爱心兑换为毛球。
  Future<PetLikeRedeemResult> redeem({
    required String petId,
    required int heartsToRedeem,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 领取一条每日任务补给（成长爱心，Step 1）。
  Future<PetLikeTaskBonusResult> claimTaskBonus({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 领取一条一次性设备奖励任务（每类设备首次添加，契约草案）。
  Future<PetLikeDeviceTaskResult> claimDeviceTask({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 领取会员每日成长经验（契约草案，仅会员每日 1 次）。
  Future<PetLikeMemberDailyResult> claimMemberDaily({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });

  /// 购买一份成长爱心补给包（Step 2，扣除毛球）。
  Future<PetLikeSupplementResult> purchaseSupplement({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  });
}

/// 按契约实现的后端仓库。生产装配使用本实现，测试通过 Provider override
/// 注入 fake；预览/测试（未装配生产仓储）继续使用本地点赞统计兜底。
final class RemotePetLikeRepository implements PetLikeRepository {
  const RemotePetLikeRepository(this._api);

  final PetLikeApi _api;

  @override
  Future<PetLikeServerSnapshot> fetchSnapshot({
    required String petId,
    RequestCancellation? cancellation,
  }) => _api.fetchSnapshot(petId: petId, cancellation: cancellation);

  @override
  Future<PetLikeSubmitResult> submitLike({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.submitLike(
    petId: petId,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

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

  @override
  Future<PetLikeFreezeResult> freeze({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.freeze(
    petId: petId,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<PetLikeRedeemResult> redeem({
    required String petId,
    required int heartsToRedeem,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.redeem(
    petId: petId,
    heartsToRedeem: heartsToRedeem,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<PetLikeTaskBonusResult> claimTaskBonus({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.claimTaskBonus(
    petId: petId,
    taskCode: taskCode,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<PetLikeDeviceTaskResult> claimDeviceTask({
    required String petId,
    required String taskCode,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.claimDeviceTask(
    petId: petId,
    taskCode: taskCode,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<PetLikeMemberDailyResult> claimMemberDaily({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.claimMemberDaily(
    petId: petId,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );

  @override
  Future<PetLikeSupplementResult> purchaseSupplement({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) => _api.purchaseSupplement(
    petId: petId,
    idempotencyKey: idempotencyKey,
    cancellation: cancellation,
  );
}
