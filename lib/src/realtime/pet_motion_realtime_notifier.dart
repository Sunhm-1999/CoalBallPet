import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_foreground_provider.dart';
import '../app/providers/infrastructure_providers.dart';
import '../config/app_log.dart';
import 'pet_motion_realtime_models.dart';

/// 管理当前登录用户的前台实时 MQTT 会话。
///
/// 只负责「取配置 → 建连 → 订阅 → 断开」；事件如何驱动页面状态属于下一步需求，
/// 本文件不消费消息内容。
final class PetMotionRealtimeNotifier extends Notifier<PetMotionRealtimeState> {
  PetMotionRealtimeNotifier({DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  /// 可注入时钟（测试确定性）；生产默认取系统时间。
  final DateTime Function() _now;

  /// 事件写入最小间隔：同一宠物同一动作类型的连续上报（服务端 10 分钟静止
  /// 心跳、活跃期突发多条）在间隔内不重复写 latestEvent，消费端（宠物卡骨骼
  /// 动画）不会被同一动作反复重置；类型/宠物变化或超过间隔仍立即/按时写入，
  /// 不丢失状态语义。
  static const _minEventWriteInterval = Duration(seconds: 3);

  /// **一次性行为事件**（客户端收到就播一遍、播完自己回待机，现网为项圈
  /// `turn_around` 转身）：每一次上报都是**一次独立行为**，被同类节流吞掉就是
  /// 「狗确实转身了、卡面却没动」。这类事件只要 `seqId` 与上一条不同就立即写入；
  /// 静止/轻微/剧烈这类**连续状态**仍按 [_minEventWriteInterval] 节流（服务端
  /// 静止心跳与活跃期突发的主力，且卡面对它们本来就是持续播放，晚一点写入不丢
  /// 可见性）。新增一次性行为事件时在这里登记。
  static const _oneShotEventTypes = <String>{'turn_around'};

  /// 建连失败自动重试：指数退避 1s → 2s → 4s … **封顶 32s、不设次数上限**，
  /// 只在前台发起；成功/主动断开/手动 connect 会重置计数与挂起 Timer。
  ///
  /// 为什么不再「5 次后放弃」：达上限停在 failed 之后，进程内就再没有建连时机
  /// （`connect()` 只在冷启动/进首页、回前台、设备增删后调用），于是用户在 App 内
  /// 新绑定项圈后设备事件永远到不了——MQTT 事件收不到、首页宠物卡不联动，必须大退
  /// 重启才恢复。这是前台常驻通道，持续退避重试才是正确语义。
  ///
  /// 唯一的**不重试**分支是部署未启用实时通道
  /// （[PetMotionRealtimeUnavailableException]，契约口径「客户端不重试建连」）：
  /// 退避重试也不可能成功，只会白烧电量。
  static const _retryBaseDelay = Duration(seconds: 1);
  static const _retryMaxDelay = Duration(seconds: 32);

  /// 退避左移的倍数上限（2^5 = 32，与 [_retryMaxDelay] 同口径）：
  /// 长失败下继续左移既无收益，也会让 [Duration] 溢出。
  static const _retryMaxShift = 5;

  int _generation = 0;

  /// 最近一次实际写入 latestEvent 的时刻。
  DateTime? _lastEventWriteAt;

  /// 最近一次实际写入的 `(petId, eventType)` 组合。
  String? _lastEventWriteKey;

  /// 最近一次写入的**一次性行为事件**去重键（`petId:seqId:occurredAtMs`）：
  /// 这类事件不受同类节流限制，但同一条上报重复到达时仍只写一次。
  String? _lastOneShotWriteKey;

  Timer? _retryTimer;

  /// 已连续失败的建连次数（每次失败 +1，成功/断开/手动 connect 重置为 0）。
  int _retryFailures = 0;

  @override
  PetMotionRealtimeState build() {
    // 退避重试 Timer 随 provider 一起释放（AGENTS §9）：容器销毁后挂起的重试
    // 已无意义，留着会让「不持有未清理 Timer」这条不变量在这一个文件上失效。
    ref.onDispose(() {
      _retryTimer?.cancel();
      _retryTimer = null;
    });
    return const PetMotionRealtimeState();
  }

  /// 登录后建立实时连接：拉取服务端 MQTT 参数、连接并订阅当前用户 topic。
  ///
  /// 手动/恢复路径调用（connect 内部幂等 + generation 防护）：已连接/正在建连时
  /// 直接返回；否则重开一次建连，并**重置退避计数**——所以「回前台恢复」与
  /// 「设备绑定后确保在线」这类显式调用都能把 `failed` 会话重新拉起来，也顺带把
  /// 退后台期间被推迟的那次重试补上。
  Future<void> connect() async {
    if (state.state == PetMotionRealtimeConnectionState.connecting ||
        state.isConnected) {
      return;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryFailures = 0;
    await _connectOnce();
  }

  Future<void> _connectOnce() async {
    final generation = ++_generation;
    state = PetMotionRealtimeState(
      state: PetMotionRealtimeConnectionState.connecting,
      latestEventsByPet: state.latestEventsByPet,
    );
    try {
      final config = await ref
          .read(petMotionRealtimeConfigSourceProvider)
          .fetchPetMotionMqttConfig();
      if (!ref.mounted || generation != _generation) return;
      final session = ref.read(petMotionMqttSessionProvider);
      await session.connect(
        config: config,
        clientId:
            'furball_home_pet_motion_${DateTime.now().microsecondsSinceEpoch}',
        onConnected: () {
          if (!ref.mounted || generation != _generation) return;
          if (appLogEnabled) {
            // broker 与 topic 一起打：排查「连上了但收不到事件」时要能一眼比对
            // App 实际订阅的 broker/topic 与服务端配置是否一致。
            appLog(
              'pet_motion_mqtt connected broker=${config.mqttUrl.authority} '
              'topic=${config.topic}',
            );
          }
          _retryFailures = 0;
          state = PetMotionRealtimeState(
            state: PetMotionRealtimeConnectionState.connected,
            config: config,
            latestEventsByPet: state.latestEventsByPet,
          );
        },
        onDisconnected: () {
          if (!ref.mounted || generation != _generation) return;
          state = PetMotionRealtimeState(
            state: PetMotionRealtimeConnectionState.disconnected,
            config: config,
            latestEventsByPet: state.latestEventsByPet,
          );
        },
        onMessage: (topic, payload) {
          _handleMessage(topic, payload, generation);
        },
      );
    } on PetMotionRealtimeUnavailableException catch (error) {
      if (!ref.mounted || generation != _generation) return;
      state = PetMotionRealtimeState(
        state: PetMotionRealtimeConnectionState.failed,
        error: error,
        latestEventsByPet: state.latestEventsByPet,
      );
      // 部署未启用实时通道：按契约**不重试建连**，停在 failed 等下一次显式
      // connect（冷启动 / 回前台 / 设备增删后确保在线），不排退避 Timer。
      if (appLogEnabled) {
        appLog(
          'pet_motion_mqtt unavailable: status=${error.statusCode ?? 503}',
        );
      }
    } on Object catch (error) {
      if (!ref.mounted || generation != _generation) return;
      state = PetMotionRealtimeState(
        state: PetMotionRealtimeConnectionState.failed,
        error: error,
        latestEventsByPet: state.latestEventsByPet,
      );
      // 不打印完整错误链路，避免 MQTT 凭据或 broker 内部地址进入常规日志。
      if (appLogEnabled) {
        appLog('pet_motion_mqtt connect failed: ${error.runtimeType}');
      }
      _scheduleRetry();
    }
  }

  /// 建连失败后的指数退避重试：退避封顶 32s、**不设次数上限**，只在前台发起；
  /// 取消/重排/计数重置语义见 [_retryBaseDelay] 与 `connect()`。
  void _scheduleRetry() {
    _retryTimer?.cancel();
    final shift = math.min(_retryFailures, _retryMaxShift);
    final delay = Duration(
      milliseconds: math.min(
        _retryBaseDelay.inMilliseconds << shift,
        _retryMaxDelay.inMilliseconds,
      ),
    );
    _retryFailures += 1;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      if (!ref.mounted) return;
      if (!ref.read(appForegroundProvider)) {
        // 退后台：本次不发起网络请求，也不在这里重排（后台不该起连接）。这次被
        // 推迟的重试不会丢——回前台由 app.dart resumed 路径 connect() 重新拉起，
        // 而 connect() 会取消本 Timer 并重置退避计数，等价于补发一次。
        return;
      }
      unawaited(_connectOnce());
    });
  }

  /// 收到 topic 消息时打印并更新最新事件，供首页宠物卡等页面消费。
  void _handleMessage(String topic, String payload, int generation) {
    if (!ref.mounted || generation != _generation) return;
    // 联调打印：客户端不做业务判断，收到即记录 topic 与原始消息体。
    // 全 App 最高频日志路径之一（服务端静止心跳 + 活跃期突发），
    // 用编译期开关包住：release 下连字符串都不会拼。
    if (appLogEnabled) {
      appLog('pet_motion_mqtt message topic=$topic payload=$payload');
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) {
        throw const FormatException('payload must be a JSON object');
      }
      final event = PetMotionRealtimeEvent.fromJson(
        Map<String, Object?>.from(decoded),
      );
      if (appLogEnabled) {
        appLog(
          'pet_motion_mqtt parsed petId=${event.petId} '
          'eventType=${event.eventType} seqId=${event.seqId} '
          'durationMs=${event.durationMs}',
        );
      }
      if (!ref.mounted || generation != _generation) return;
      // 节流/去重：仅当「(petId, eventType) 变化」或「距上次写入 ≥ 3s」时
      // 才把事件写入 latestEvent；否则保留上一条（消费端语义不变，静止心跳
      // 与突发多条不再造成高频状态写入与 UI 重建）。
      // 一次性行为事件（转身）例外：**新的一次上报**（seqId/发生时刻与上一条
      // 不同）总是立即写入，否则同类节流会让「第二次转身」在卡面上彻底丢失。
      final now = _now();
      final key = '${event.petId}:${event.eventType}';
      final typeOrPetChanged = key != _lastEventWriteKey;
      final oneShotReport =
          _oneShotEventTypes.contains(event.eventType) &&
          event.dedupeKey != _lastOneShotWriteKey;
      final intervalElapsed =
          _lastEventWriteAt == null ||
          now.difference(_lastEventWriteAt!) >= _minEventWriteInterval;
      if (!typeOrPetChanged && !oneShotReport && !intervalElapsed) return;
      _lastEventWriteAt = now;
      _lastEventWriteKey = key;
      if (_oneShotEventTypes.contains(event.eventType)) {
        _lastOneShotWriteKey = event.dedupeKey;
      }
      state = PetMotionRealtimeState(
        state: PetMotionRealtimeConnectionState.connected,
        config: state.config,
        latestEvent: event,
        latestEventsByPet: Map<String, PetMotionRealtimeEvent>.unmodifiable(
          <String, PetMotionRealtimeEvent>{
            ...state.latestEventsByPet,
            event.petId: event,
          },
        ),
      );
    } on Object catch (error) {
      if (appLogEnabled) {
        appLog('pet_motion_mqtt message parse failed: ${error.runtimeType}');
      }
    }
  }

  /// 主动断开实时连接（退出登录、页面销毁或切后台需要释放连接时调用）。
  Future<void> disconnect() async {
    _generation += 1;
    // 新会话（断线重连/回前台恢复）首条事件不被上一会话的节流窗口吞掉。
    _lastEventWriteAt = null;
    _lastEventWriteKey = null;
    _lastOneShotWriteKey = null;
    // 取消进行中的指数退避重试（登出/后台释放连接不自动重连）。
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryFailures = 0;
    final session = ref.read(petMotionMqttSessionProvider);
    await session.disconnect();
    if (!ref.mounted) return;
    state = const PetMotionRealtimeState(
      state: PetMotionRealtimeConnectionState.disconnected,
    );
  }
}
