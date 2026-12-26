import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 埋点的三层身份（docs/埋点方案/05 §3.1）。
///
/// - [clientId]：首次启动（同意隐私政策后）生成的 16 位十六进制随机串，随卸载清除；
/// - [sessionId]：每次「进入前台」生成，用于串联一次使用内的行为；
/// - [userId] 不在客户端：只由服务端在归因时确定，客户端不上报。
@immutable
final class AnalyticsIdentity {
  const AnalyticsIdentity({
    required this.clientId,
    required this.sessionId,
    required this.appSessionIndex,
    required this.isFirstLaunch,
  });

  /// 安装 ID（16 位十六进制）。
  final String clientId;

  /// 当前前台会话 ID。
  final String sessionId;

  /// 本次安装的第几次启动（1 起）。
  final int appSessionIndex;

  /// 是否本次安装后的首次启动。
  final bool isFirstLaunch;
}

/// 身份存储抽象：便于在预览/测试环境替换为内存实现。
abstract interface class AnalyticsIdentityStore {
  /// 读取或创建安装 ID 与启动计数，并生成新的前台会话 ID。
  Future<AnalyticsIdentity> startSession();

  /// 生成一个新的前台会话 ID（不改变安装 ID 与启动计数）。
  AnalyticsIdentity renewSession(AnalyticsIdentity identity);
}

/// 基于 `shared_preferences` 的身份存储。
///
/// 为什么接受一个「是否已同意隐私协议」的回调：未同意前**不允许**生成安装 ID
/// （docs/埋点方案/05 §5），这是合规硬约束，不能靠调用方自觉。
final class PreferencesAnalyticsIdentityStore
    implements AnalyticsIdentityStore {
  PreferencesAnalyticsIdentityStore({
    required this.consentAccepted,
    this.random,
  });

  /// 安装 ID 存储键（随卸载清除）。
  static const String clientIdKey = 'analytics_client_id_v1';

  /// 启动计数存储键。
  static const String launchCountKey = 'analytics_launch_count_v1';

  /// 首次启动标记存储键。
  static const String firstLaunchKey = 'analytics_first_launch_done_v1';

  /// 隐私协议是否已同意；返回 false 时本类不生成任何标识。
  final Future<bool> Function() consentAccepted;

  /// 随机源（测试可注入固定种子）。
  final Random? random;

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  /// 进程内会话序号，用于拼出唯一 sessionId。
  int _sessionSequence = 0;

  @override
  Future<AnalyticsIdentity> startSession() async {
    if (!await consentAccepted()) {
      // 未同意隐私协议：不读也不写任何本地标识，返回空身份（track 会被上层直接丢弃）。
      return const AnalyticsIdentity(
        clientId: '',
        sessionId: '',
        appSessionIndex: 0,
        isFirstLaunch: false,
      );
    }
    final SharedPreferencesAsync preferences = _preferences;
    String clientId = (await _readString(preferences, clientIdKey)) ?? '';
    if (clientId.isEmpty) {
      clientId = _generateClientId();
      await _writeString(preferences, clientIdKey, clientId);
    }
    final bool firstLaunchDone =
        (await _readBool(preferences, firstLaunchKey)) ?? false;
    final int previousCount =
        int.tryParse((await _readString(preferences, launchCountKey)) ?? '') ??
        0;
    final int appSessionIndex = previousCount + 1;
    await _writeString(preferences, launchCountKey, '$appSessionIndex');
    if (!firstLaunchDone) {
      await _writeBool(preferences, firstLaunchKey, true);
    }
    return AnalyticsIdentity(
      clientId: clientId,
      sessionId: _generateSessionId(appSessionIndex),
      appSessionIndex: appSessionIndex,
      isFirstLaunch: !firstLaunchDone,
    );
  }

  @override
  AnalyticsIdentity renewSession(AnalyticsIdentity identity) =>
      AnalyticsIdentity(
        clientId: identity.clientId,
        sessionId: _generateSessionId(identity.appSessionIndex),
        appSessionIndex: identity.appSessionIndex,
        isFirstLaunch: false,
      );

  /// 生成 16 位十六进制安装 ID（与契约 `^[0-9a-f]{16}$` 一致）。
  String _generateClientId() {
    final Random source = random ?? Random.secure();
    final StringBuffer buffer = StringBuffer();
    for (int index = 0; index < 16; index++) {
      buffer.write(source.nextInt(16).toRadixString(16));
    }
    return buffer.toString();
  }

  /// 生成会话 ID：`s-<毫秒时间戳>-<进程序号>`，便于服务端按时间粗排。
  String _generateSessionId(int appSessionIndex) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    return 's-$now-$appSessionIndex-${_sessionSequence++}';
  }

  Future<String?> _readString(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    try {
      return await preferences.getString(key);
    } on Object catch (error) {
      debugPrint('[analytics] 读取 $key 失败：$error');
      return null;
    }
  }

  Future<bool?> _readBool(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    try {
      return await preferences.getBool(key);
    } on Object catch (error) {
      debugPrint('[analytics] 读取 $key 失败：$error');
      return null;
    }
  }

  Future<void> _writeString(
    SharedPreferencesAsync preferences,
    String key,
    String value,
  ) async {
    try {
      await preferences.setString(key, value);
    } on Object catch (error) {
      // 写失败不阻断启动：本次会话仍可上报（只是下次冷启动会重新生成）。
      debugPrint('[analytics] 写入 $key 失败：$error');
    }
  }

  Future<void> _writeBool(
    SharedPreferencesAsync preferences,
    String key,
    bool value,
  ) async {
    try {
      await preferences.setBool(key, value);
    } on Object catch (error) {
      debugPrint('[analytics] 写入 $key 失败：$error');
    }
  }
}
