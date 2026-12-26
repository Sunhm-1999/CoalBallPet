import '../auth/authenticated_api_client.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'pet_motion_realtime_models.dart';

/// 实时通道配置来源的抽象，测试可注入替身。
abstract interface class PetMotionRealtimeConfigSource {
  /// 拉取当前用户实时 MQTT 配置。
  Future<PetMotionMqttConfig> fetchPetMotionMqttConfig({
    RequestCancellation? cancellation,
  });
}

/// 煤球宠物实时宠物事件通道的网关契约。
final class PetMotionRealtimeApi implements PetMotionRealtimeConfigSource {
  const PetMotionRealtimeApi(this._client);

  /// `GET /furball_home/users/realtime/pet_motion/mqtt_config`
  static const mqttConfigPath =
      '/furball_home/users/realtime/pet_motion/mqtt_config';

  /// 部署未启用实时通道时服务端返回的稳定机器码（契约见
  /// `codex/api/service_gateway_api.md` §12）。
  static const realtimeUnavailableCode = 'USER_REALTIME_MQTT_UNAVAILABLE';

  final AuthenticatedApiClient _client;

  /// 拉取当前用户实时接收项圈运动事件的 MQTT 连接参数。
  ///
  /// 契约失败中的「通道未启用」在这里翻译成领域异常
  /// [PetMotionRealtimeUnavailableException]（不可重试），其余失败原样抛出，
  /// 由实时会话按可恢复失败做退避重试。翻译只改失败分类，不改请求与解析行为。
  @override
  Future<PetMotionMqttConfig> fetchPetMotionMqttConfig({
    RequestCancellation? cancellation,
  }) async {
    try {
      final response = await _client.getJson(
        mqttConfigPath,
        cancellation: cancellation,
      );
      return PetMotionMqttConfig.fromJson(response);
    } on ApiException catch (error) {
      if (error.failure case ApiServerFailure(
        statusCode: final statusCode,
        code: final code,
      ) when code == realtimeUnavailableCode) {
        throw PetMotionRealtimeUnavailableException(statusCode: statusCode);
      }
      rethrow;
    }
  }
}
