import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../realtime/pet_motion_realtime_models.dart';
import '../../realtime/pet_motion_realtime_notifier.dart';

/// 当前用户前台实时 MQTT 会话状态。
final petMotionRealtimeStateProvider =
    NotifierProvider<PetMotionRealtimeNotifier, PetMotionRealtimeState>(
      PetMotionRealtimeNotifier.new,
    );

/// 直播/点播信令连接复用的 MQTT 账号：启动时下发的**用户级**凭据。
///
/// 与实时会话（项圈运动）是同一套账号，原生侧不再有任何兜底账号。
/// 未连接/未取到配置时为 null：起流会失败，原生会打 error 日志并中止本次建流。
final webRtcMqttCredentialsProvider = Provider<PetMotionMqttConfig?>(
  (ref) => ref.watch(petMotionRealtimeStateProvider).config,
);

/// 取直播/点播信令要用的 MQTT 账号：启动实时会话已下发的用户级凭据。
///
/// 只读已缓存的配置，不发请求、不加延迟：实时会话在 App 启动时就已建连
/// （`app.dart` 的 resumed 路径）。拿不到时返回 null，原生会拒绝建流并在
/// 运行日志里打 error（没有兜底账号）。
PetMotionMqttConfig? resolveWebRtcMqttConfig(Ref ref) {
  return ref.read(webRtcMqttCredentialsProvider);
}
