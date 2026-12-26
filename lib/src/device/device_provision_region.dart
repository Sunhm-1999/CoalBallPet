import 'dart:io';

import 'package:flutter_timezone/flutter_timezone.dart';

import '../protocol/wifi_provision_qr.dart';
import 'time_zone_country_codes.dart';

/// 设备安装地区：两位大写国家码 + IANA 时区。
///
/// 这两项是 Wi-Fi 配网二维码的 `c` / `z` 字段（协议见
/// `../protocol/wifi_provision_qr.dart`）：安装地区由手机所在系统时区确定
/// （时区 → 国家码），再随二维码交给设备。
final class DeviceProvisionRegion {
  const DeviceProvisionRegion({
    required this.countryCode,
    required this.timeZoneId,
  });

  /// ISO 3166-1 alpha-2，两位大写字母。
  final String countryCode;

  /// IANA 时区名称（如 `Asia/Shanghai`）。
  final String timeZoneId;

  /// 拿不到系统地区时的兜底：与蓝牙配网原有默认值、免打扰页兜底同口径。
  ///
  /// 只在国内环境（`Asia/Shanghai`）下与真实安装地区一致；系统时区能读到时不
  /// 会走到这里。
  static const fallback = DeviceProvisionRegion(
    countryCode: 'CN',
    timeZoneId: 'Asia/Shanghai',
  );

  /// SDK 内置规则当前支持的 IANA 时区（`src/Core/Time/Pet_time_zone.c`，
  /// tzdata `2026b`）。
  ///
  /// 列表外的名称能通过二维码语法校验，但 SDK 应用地区时会拒绝（配网失败），
  /// 需要等 SDK 换成完整 tzdata 后才放开，这里如实透传、不做猜测性映射。
  static const supportedTimeZoneIds = <String>{
    'UTC',
    'Asia/Tokyo',
    'Asia/Shanghai',
    'Asia/Kathmandu',
    'America/New_York',
    'America/Los_Angeles',
    'Europe/London',
    'Australia/Sydney',
    'Australia/Lord_Howe',
    'Pacific/Chatham',
  };

  /// 规范国家码：去空白转大写，且必须是 ISO 3166-1 正式分配代码；否则返回 `null`。
  static String? normalizeCountryCode(String raw) {
    final value = raw.trim().toUpperCase();
    return WifiProvisionQrProtocol.isValidCountryCode(value) ? value : null;
  }

  /// 规范 IANA 时区：历史链接名归一为主名称，语法不合法时返回 `null`。
  ///
  /// 语法合法但不在 [supportedTimeZoneIds] 里的名称原样返回：安装时区必须如实
  /// 反映手机所在地区，不能拿别的偏移顶替（否则 OSD 与云端元数据都是错的）。
  static String? normalizeTimeZoneId(String raw) {
    final value = raw.trim();
    final alias = _timeZoneAliases[value];
    if (alias != null) return alias;
    return WifiProvisionQrProtocol.isValidTimeZoneId(value) ? value : null;
  }

  /// 与 SDK 内置规则等价的历史链接名（tzdata `backward`）→ 主名称。
  ///
  /// 只收录「与目标时区规则完全相同」的链接名：手机把系统时区报成这些旧名字时
  /// 归一到 SDK 认识的主名称，避免本来正确的时区被判成协议错误。
  static const _timeZoneAliases = <String, String>{
    // Asia/Shanghai 的旧链接名。
    'PRC': 'Asia/Shanghai',
    'Asia/Chongqing': 'Asia/Shanghai',
    'Asia/Chungking': 'Asia/Shanghai',
    'Asia/Harbin': 'Asia/Shanghai',
    // Asia/Tokyo。
    'Japan': 'Asia/Tokyo',
    // Asia/Kathmandu。
    'Asia/Katmandu': 'Asia/Kathmandu',
    // Europe/London 的旧链接名。
    'GB': 'Europe/London',
    'GB-Eire': 'Europe/London',
    'Europe/Belfast': 'Europe/London',
    'Europe/Guernsey': 'Europe/London',
    'Europe/Isle_of_Man': 'Europe/London',
    'Europe/Jersey': 'Europe/London',
    // America/New_York / America/Los_Angeles 的旧链接名。
    'US/Eastern': 'America/New_York',
    'US/Pacific': 'America/Los_Angeles',
    // Australia/Sydney 的旧链接名。
    'Australia/ACT': 'Australia/Sydney',
    'Australia/Canberra': 'Australia/Sydney',
    'Australia/NSW': 'Australia/Sydney',
    // UTC 的 Etc 写法与旧名字。
    'Etc/UTC': 'UTC',
    'Etc/Universal': 'UTC',
    'Etc/Zulu': 'UTC',
    'Etc/GMT': 'UTC',
    'Etc/GMT+0': 'UTC',
    'Etc/GMT-0': 'UTC',
    'Etc/GMT0': 'UTC',
    'Etc/Greenwich': 'UTC',
    'GMT': 'UTC',
    'Universal': 'UTC',
    'Zulu': 'UTC',
  };

  @override
  bool operator ==(Object other) =>
      other is DeviceProvisionRegion &&
      other.countryCode == countryCode &&
      other.timeZoneId == timeZoneId;

  @override
  int get hashCode => Object.hash(countryCode, timeZoneId);

  @override
  String toString() => 'DeviceProvisionRegion($countryCode, $timeZoneId)';
}

/// 解析手机当前的安装地区。
///
/// 抽成接口是为了让预览 / 测试用 `overrideWithValue` 注入固定地区，不触碰平台插件。
abstract interface class DeviceProvisionRegionResolver {
  Future<DeviceProvisionRegion> resolve();
}

/// 生产实现：安装地区由手机系统时区确定——时区名取 `flutter_timezone`，国家码按
/// 「IANA 时区 → 国家码」表（`time_zone_country_codes.dart`，tzdata 2026.6）换算；
/// 时区不在表内时才退回系统区域设置（`Platform.localeName`），最后兜底默认地区。
///
/// 不能用界面语言或时区偏移（`GMT+8`）顶替：固定偏移无法表达夏令时，界面语言
/// 也可能与安装地无关。
final class SystemDeviceProvisionRegionResolver
    implements DeviceProvisionRegionResolver {
  const SystemDeviceProvisionRegionResolver();

  @override
  Future<DeviceProvisionRegion> resolve() async {
    String? timeZoneId;
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      timeZoneId = DeviceProvisionRegion.normalizeTimeZoneId(local.identifier);
    } on Object {
      // 系统时区拿不到（无插件实现的预览环境等）：落回兜底安装时区。
    }
    final resolvedTimeZoneId =
        timeZoneId ?? DeviceProvisionRegion.fallback.timeZoneId;
    // 安装地区按手机时区确定：时区名 → 国家码。时区不在表内（自定义 / 未知
    // 名称）才退回系统区域设置，最后兜底默认地区。
    final countryCode =
        DeviceProvisionRegion.normalizeCountryCode(
          timeZoneCountryCodes[resolvedTimeZoneId] ?? '',
        ) ??
        _countryCodeFromLocale() ??
        DeviceProvisionRegion.fallback.countryCode;
    return DeviceProvisionRegion(
      countryCode: countryCode,
      timeZoneId: resolvedTimeZoneId,
    );
  }

  /// 从系统区域设置里取国家/地区子标签：`zh_CN` / `zh-Hans-CN` / `en_US_POSIX`
  /// 都取第一个两位字母子标签。
  static String? _countryCodeFromLocale() {
    final parts = Platform.localeName.replaceAll('-', '_').split('_');
    for (var index = 1; index < parts.length; index++) {
      final part = parts[index];
      if (part.length != 2) continue;
      final country = DeviceProvisionRegion.normalizeCountryCode(part);
      if (country != null) return country;
    }
    return null;
  }
}
