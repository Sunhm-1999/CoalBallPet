import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

/// 埋点公共属性（docs/埋点方案/05 §2.2 的 `common` 段）。
///
/// 白名单之外一律不采集：这里只有语言、时区、屏幕、网络、渠道与启动序号，
/// 全部属于 L0 公开信息，不含任何可识别个人的字段。
@immutable
final class AnalyticsCommonContext {
  const AnalyticsCommonContext({
    required this.locale,
    required this.timezone,
    required this.screen,
    required this.channel,
    required this.isFirstLaunch,
    required this.appSessionIndex,
    required this.sdkEnabled,
    this.network = 'unknown',
    this.model = '',
  });

  /// 采集失败时的兜底：字段缺失也要把事件本身送出去。
  static const AnalyticsCommonContext empty = AnalyticsCommonContext(
    locale: '',
    timezone: '',
    screen: '',
    channel: '',
    isFirstLaunch: false,
    appSessionIndex: 0,
    sdkEnabled: true,
  );

  /// BCP 47 语言标签（如 `zh_CN`）。
  final String locale;

  /// IANA 时区名（如 `Asia/Shanghai`）。
  final String timezone;

  /// 逻辑宽高 @DPR（如 `390x844@3`）。
  final String screen;

  /// 分发渠道（构建期 `FURBALL_CHANNEL`）。
  final String channel;

  /// 是否本次安装后的首次启动。
  final bool isFirstLaunch;

  /// 本次安装的第几次启动（1 起）。
  final int appSessionIndex;

  /// 上报时 SDK 总开关状态，便于识别「关停期数据」。
  final bool sdkEnabled;

  /// 网络类型；工程未引入 connectivity_plus，默认 `unknown`（见埋点方案 06 §9 的可选项说明）。
  final String network;

  /// 机型（可选，不含序列号）；未接入 device_info_plus 时为空串。
  final String model;

  Map<String, Object?> toJson() => <String, Object?>{
    if (locale.isNotEmpty) 'locale': locale,
    if (timezone.isNotEmpty) 'timezone': timezone,
    if (screen.isNotEmpty) 'screen': screen,
    'network': network,
    if (channel.isNotEmpty) 'channel': channel,
    'isFirstLaunch': isFirstLaunch,
    'appSessionIndex': appSessionIndex,
    'sdkEnabled': sdkEnabled,
    if (model.isNotEmpty) 'model': model,
  };
}

/// 公共属性来源；读取失败必须返回可用兜底，不得把异常抛给埋点调用方。
abstract interface class AnalyticsCommonContextSource {
  /// 读取一次公共属性。
  ///
  /// [isFirstLaunch] / [appSessionIndex] 由会话身份（[AnalyticsIdentity]）提供，
  /// 来源实现只负责平台侧字段，避免两处各存一份启动计数。
  Future<AnalyticsCommonContext> read({
    required bool sdkEnabled,
    required bool isFirstLaunch,
    required int appSessionIndex,
  });
}

/// 默认实现：语言/时区/屏幕来自系统能力，渠道来自编译期常量。
///
/// 为什么不在构造时一次性采集：屏幕尺寸依赖首帧后的视图，
/// 启动早期读取会拿到 0；因此由调用方在首帧之后触发采集并缓存。
final class DefaultAnalyticsCommonContextSource
    implements AnalyticsCommonContextSource {
  DefaultAnalyticsCommonContextSource({
    required this.channel,
    this.localeReader = defaultAnalyticsLocaleReader,
    this.screenReader = defaultAnalyticsScreenReader,
    this.timezoneReader = defaultAnalyticsTimezoneReader,
  });

  /// 分发渠道（`--dart-define=FURBALL_CHANNEL`，缺省 `unknown`）。
  final String channel;

  /// 语言标签读取器。
  final String Function() localeReader;

  /// 屏幕描述读取器。
  final String Function() screenReader;

  /// 时区读取器。
  final Future<String> Function() timezoneReader;

  String _timezone = '';

  @override
  Future<AnalyticsCommonContext> read({
    required bool sdkEnabled,
    required bool isFirstLaunch,
    required int appSessionIndex,
  }) async {
    if (_timezone.isEmpty) {
      try {
        _timezone = (await timezoneReader()).trim();
      } on Object catch (error) {
        debugPrint('[analytics] 读取时区失败，按空值上报：$error');
      }
    }
    return AnalyticsCommonContext(
      locale: _safeRead(localeReader),
      timezone: _timezone,
      screen: _safeRead(screenReader),
      channel: channel.trim(),
      isFirstLaunch: isFirstLaunch,
      appSessionIndex: appSessionIndex,
      sdkEnabled: sdkEnabled,
    );
  }

  /// 读取器失败时返回空串，绝不能让埋点采集抛错到调用方。
  String _safeRead(String Function() reader) {
    try {
      return reader().trim();
    } on Object catch (error) {
      debugPrint('[analytics] 读取公共属性失败，按空值上报：$error');
      return '';
    }
  }
}

/// 默认语言读取：取当前平台语言标签并把 `-` 统一成 `_`（与既有配置口径一致）。
String defaultAnalyticsLocaleReader() =>
    PlatformDispatcher.instance.locale.toString().replaceAll('-', '_');

/// 默认屏幕读取：逻辑宽高 + DPR（不含安全区细节）。
String defaultAnalyticsScreenReader() {
  final FlutterView? view = PlatformDispatcher.instance.implicitView;
  if (view == null || view.physicalSize.isEmpty) return '';
  final double devicePixelRatio = view.devicePixelRatio;
  final double width = view.physicalSize.width / devicePixelRatio;
  final double height = view.physicalSize.height / devicePixelRatio;
  return '${width.round()}x${height.round()}@${devicePixelRatio.toStringAsFixed(1)}';
}

/// 默认时区读取：`flutter_timezone` 返回 IANA 名称。
Future<String> defaultAnalyticsTimezoneReader() async {
  final local = await FlutterTimezone.getLocalTimezone();
  return local.identifier;
}
