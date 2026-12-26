/// 当前用户实时接收项圈运动事件所需的 MQTT 连接参数。
///
/// 与服务端 `GetPetMotionMqttConfigResponse` 契约一致；密码只允许保存在内存，
/// 不能写入日志或本地持久化。
final class PetMotionMqttConfig {
  const PetMotionMqttConfig({
    required this.mqttUrl,
    required this.username,
    required this.password,
    required this.topic,
    required this.keepAliveSeconds,
  });

  final Uri mqttUrl;
  final String username;
  final String password;
  final String topic;
  final int keepAliveSeconds;

  factory PetMotionMqttConfig.fromJson(Map<String, Object?> json) {
    final urlValue = json['mqttUrl'];
    final username = json['username'];
    final password = json['password'];
    final topic = json['topic'];
    final keepAliveSeconds = json['keepAliveSeconds'];
    if (urlValue is! String ||
        username is! String ||
        password is! String ||
        topic is! String ||
        keepAliveSeconds is! int) {
      throw const FormatException('pet motion mqtt config fields are invalid.');
    }
    final url = Uri.tryParse(urlValue);
    if (url == null ||
        url.host.isEmpty ||
        (url.scheme != 'mqtt' && url.scheme != 'mqtts') ||
        username.isEmpty ||
        password.isEmpty ||
        topic.isEmpty ||
        keepAliveSeconds <= 0) {
      throw const FormatException('pet motion mqtt config fields are invalid.');
    }
    return PetMotionMqttConfig(
      mqttUrl: url,
      username: username,
      password: password,
      topic: topic,
      keepAliveSeconds: keepAliveSeconds,
    );
  }
}

/// 一条已接收的项圈运动实时事件（服务端转发到用户 topic 的信封）。
final class PetMotionRealtimeEvent {
  const PetMotionRealtimeEvent({
    required this.petId,
    required this.eventType,
    required this.seqId,
    required this.occurredAtMs,
    required this.durationMs,
  });

  final String petId;
  final String eventType;
  final String seqId;
  final int occurredAtMs;
  final int durationMs;

  /// 消息去重标识：同一设备同一上报序号只处理一次。
  String get dedupeKey => '$petId:$seqId:$occurredAtMs';

  factory PetMotionRealtimeEvent.fromJson(Map<String, Object?> json) {
    final petId = json['petId'];
    final eventType = json['eventType'];
    final seqId = json['seqId'];
    final occurredAtMs = json['occurredAtMs'];
    final durationMs = json['durationMs'];
    if (petId is! String ||
        petId.isEmpty ||
        eventType is! String ||
        eventType.isEmpty ||
        seqId is! String ||
        seqId.isEmpty ||
        occurredAtMs is! int ||
        occurredAtMs <= 0 ||
        durationMs is! int ||
        durationMs < 0) {
      throw const FormatException('pet motion realtime event is invalid.');
    }
    return PetMotionRealtimeEvent(
      petId: petId,
      eventType: eventType,
      seqId: seqId,
      occurredAtMs: occurredAtMs,
      durationMs: durationMs,
    );
  }
}

/// 实时通道未在部署配置启用：服务端 503 `USER_REALTIME_MQTT_UNAVAILABLE`。
///
/// 契约口径（`codex/code/code.md` 错误码表）：这是**部署级**失败，客户端
/// **不重试建连**。因此它必须与「网络抖动 / 超时 / broker 暂不可达」这类可恢复
/// 失败区分开——否则前台退避重试会白烧在未开启实时通道的环境上，而真正需要重试
/// 的瞬时失败又被同一条路径淹没。
///
/// 出现该失败时实时会话停在 `failed`，等下一次**显式** `connect()`（冷启动、
/// 回前台恢复、设备绑定成功后确保在线）再试。
final class PetMotionRealtimeUnavailableException implements Exception {
  const PetMotionRealtimeUnavailableException({this.statusCode});

  /// 触发该判定的 HTTP 状态码（现网为 503），仅用于日志排查。
  final int? statusCode;

  @override
  String toString() =>
      'PetMotionRealtimeUnavailableException(statusCode: $statusCode)';
}

/// 前台常驻 MQTT 连接状态，供调试与后续页面状态机消费。
enum PetMotionRealtimeConnectionState {
  idle,
  connecting,
  connected,
  disconnected,
  failed,
}

final class PetMotionRealtimeState {
  const PetMotionRealtimeState({
    this.state = PetMotionRealtimeConnectionState.idle,
    this.config,
    this.error,
    this.latestEvent,
    this.latestEventsByPet = const <String, PetMotionRealtimeEvent>{},
  });

  final PetMotionRealtimeConnectionState state;
  final PetMotionMqttConfig? config;
  final Object? error;
  final PetMotionRealtimeEvent? latestEvent;

  /// **每只宠物各自**最近一条运动事件（`petId → 最近一条`）。
  ///
  /// [latestEvent] 只有一条，多宠同屏时（毛球小屋要同时展示账号下所有宠物）
  /// 后到的宠物事件会把前一只顶掉；小屋按 petId 取这一份，才不会「另一只一有
  /// 事件、这一只的动作就断」。写入时机与 [latestEvent] 完全相同（同一道节流 /
  /// 去重），只多保留一份按宠物归档的副本，不额外发包、不加 Timer。
  final Map<String, PetMotionRealtimeEvent> latestEventsByPet;

  /// 某只宠物最近一条运动事件；没有（没绑项圈 / 还没收到）时为 `null`。
  PetMotionRealtimeEvent? latestEventFor(String petId) =>
      latestEventsByPet[petId];

  bool get isConnected => state == PetMotionRealtimeConnectionState.connected;
}
