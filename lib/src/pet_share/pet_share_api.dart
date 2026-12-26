import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import 'pet_share_models.dart';

final class PetShareApi {
  const PetShareApi(this._client);

  final AuthenticatedApiClient _client;

  Future<PetShareOverviewDto> getOverview({
    required String petId,
    int page = 1,
    int pageSize = 20,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/share',
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
    );
    return PetShareOverviewDto.fromJson(response);
  }

  Future<PetShareInvitationDto> refreshInvitation({
    required String petId,
    required String idempotencyKey,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/share/refresh',
      <String, Object?>{'idempotencyKey': idempotencyKey},
      cancellation: cancellation,
    );
    return PetShareInvitationDto.fromJson(response);
  }

  Future<void> removeCaregiver({
    required String petId,
    required String memberUserUid,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/caregivers/${Uri.encodeComponent(memberUserUid)}',
      const <String, Object?>{},
      cancellation: cancellation,
    );
  }

  /// 退出（撤销）当前账号对一只被分享宠物的照护关系。
  ///
  /// 与 [removeCaregiver] 互为镜像：那个接口由宠物所有者移除**别人**，路径里要带成员
  /// 标识；这个接口只撤销**当前登录账号本人**那条关系，所以路径里只有宠物标识，服务端
  /// 一律以 access token 解析出的身份为准。请求体为空对象（服务端只从 path 取 petId）。
  Future<void> leaveSharedPet({
    required String petId,
    RequestCancellation? cancellation,
  }) async {
    await _client.postJson(
      '/furball_home/users/pets/${Uri.encodeComponent(petId)}/leave',
      const <String, Object?>{},
      cancellation: cancellation,
    );
  }
}
