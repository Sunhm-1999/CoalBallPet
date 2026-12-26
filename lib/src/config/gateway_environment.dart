/// 网关域名环境档位（纯 Dart，不依赖 Flutter；域名只写在这一份表里）。
///
/// 运行期通过 `--dart-define=FURBALL_ENVIRONMENT=<档位>` 选择网关域名：
/// - `zhushi`：联调环境 `https://zhushi-test.smartcloudcon.com`，会话命名空间
///   `furball_home.zhushi`；
/// - `dev`：开发环境 `https://maoqiu1.zhushiai.com`，会话命名空间
///   `furball_home.dev`。**2026-12-24 起这是不传参数时的默认档**；
/// - `maoqiu` / `production`：正式环境 `https://maoqiu.zhushiai.com`（会话命名空间仍是
///   历史 `furball_home.production`），需显式传参。
///
/// 显式 `--dart-define=FURBALL_GATEWAY_BASE_URL=<url>` 优先级最高，用于本地代理
/// 或临时自建网关，既有用法保持不变。
class GatewayEnvironment {
  const GatewayEnvironment._();

  /// 联调环境档位名（`-DFURBALL_ENVIRONMENT=zhushi`）。
  static const String zhushi = 'zhushi';

  /// 开发环境档位名（`-DFURBALL_ENVIRONMENT=dev`）。
  static const String dev = 'dev';

  /// 不传 `FURBALL_ENVIRONMENT` 时的默认档位：开发环境（maoqiu1）。
  static const String defaultEnvironment = dev;

  /// 正式环境档位名（`-DFURBALL_ENVIRONMENT=maoqiu`，与 [production] 等价）。
  static const String maoqiu = 'maoqiu';

  /// 历史默认环境名，会话命名空间继续沿用该取值。
  static const String production = 'production';

  /// 联调环境网关域名（与设备模拟器站点 `zhushi-device.smartcloudcon.com`
  /// 同机不同 vhost：只有 `zhushi-test` 这台的接口会返回 JSON，`zhushi-device`
  /// 只是静态模拟器页面，POST 一律 405）。
  static const String zhushiGatewayBaseUrl =
      'https://zhushi-test.smartcloudcon.com';

  /// 开发环境网关域名。
  static const String devGatewayBaseUrl = 'https://maoqiu1.zhushiai.com';

  /// 正式环境网关域名。
  static const String maoqiuGatewayBaseUrl = 'https://maoqiu.zhushiai.com';

  /// 档位名 → 网关域名；新增档位只改这里一处。
  static const Map<String, String> profiles = <String, String>{
    zhushi: zhushiGatewayBaseUrl,
    dev: devGatewayBaseUrl,
    maoqiu: maoqiuGatewayBaseUrl,
    production: maoqiuGatewayBaseUrl,
    'prod': maoqiuGatewayBaseUrl,
  };

  /// 归一化档位名：`zhushi` / `dev` 各自走独立环境，正式环境的几个别名
  /// （`maoqiu` / `production` / `prod`）归到正式，其余未识别 / 空取值沿用
  /// 历史兜底，按正式环境处理。
  static String normalize(String rawName) {
    return switch (rawName.trim().toLowerCase()) {
      zhushi => zhushi,
      dev => dev,
      _ => maoqiu,
    };
  }

  /// 档位对应的网关域名。
  static String gatewayBaseUrlFor(String rawName) =>
      profiles[normalize(rawName)]!;

  /// 最终网关域名：显式 URL > 档位名 > 默认档位（`dev`）。
  static String resolveGatewayBaseUrl({
    required String rawBaseUrl,
    required String rawEnvironment,
  }) {
    final explicit = rawBaseUrl.trim();
    if (explicit.isNotEmpty) {
      return explicit;
    }
    return gatewayBaseUrlFor(rawEnvironment);
  }

  /// 会话命名空间（`AppConfig.sessionNamespace`）使用的环境名：联调环境独立成
  /// 命名空间（`furball_home.zhushi`）；开发环境同理（`furball_home.dev`）；
  /// 正式环境的几个别名统一成历史 `production`（`furball_home.production`），
  /// 避免因别名不同导致既有登录态失效；空取值沿用历史 `production` 命名空间。
  static String sessionEnvironmentName(String rawName) {
    final name = rawName.trim();
    return switch (name.toLowerCase()) {
      zhushi => zhushi,
      dev => dev,
      // 正式环境的几个别名都必须落回历史
      // `production` 命名空间，否则既有登录态会因命名空间变化而失效。
      maoqiu || production || 'prod' => production,
      '' => production,
      _ => name,
    };
  }
}
