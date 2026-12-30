import 'package:flutter/widgets.dart';

import 'gateway_environment.dart';

enum AppLanguage {
  chinese(Locale('zh')),
  english(Locale('en'));

  const AppLanguage(this.locale);

  final Locale locale;

  static AppLanguage parse(String value) {
    return switch (value.trim().toLowerCase()) {
      'en' || 'en-us' || 'en_us' => AppLanguage.english,
      _ => AppLanguage.chinese,
    };
  }
}

class AppConfig {
  /// 「能不能吃」拍照识别的百炼应用调用地址（华北2 北京地域的 DashScope 入口）。
  ///
  /// 客户端直连时使用；换地域或走代理时用 `--dart-define=PET_FOOD_SCAN_BASE_URL=...`
  /// 覆盖。地址末尾保留 `/api/v1/`（`ApiClient` 按相对路径拼接）。
  static const String defaultPetFoodScanBaseUrl =
      'https://dashscope.aliyuncs.com/api/v1/';

  /// 「能不能吃」智能体（百炼应用）ID。
  ///
  /// 应用 ID 不是密钥，可以直接进包。
  static const String defaultPetFoodScanAppId =
      '72a6418176c1476dab7d64f77e264921';

  /// 宠物声音库后端（公开接口，无需鉴权）的基地址。
  ///
  /// 声音目录走 `GET {base}/v1/sounds?species=dog|cat`；音频本身是接口下发的
  /// 腾讯云 COS 预签名绝对地址，App 不拼 host、不请求 `/audio`。
  ///
  /// 当前只部署在 `maoqiu1` 这台（`maoqiu.zhushiai.com/pet` 返回 404），因此不跟
  /// `FURBALL_ENVIRONMENT` 联动；需要换地址时用 `--dart-define=PET_SOUNDS_BASE_URL`。
  static const String defaultPetSoundsBaseUrl =
      'https://maoqiu1.zhushiai.com/pet/';

  AppConfig({
    required this.gatewayBaseUrl,
    required this.environment,
    this.language = AppLanguage.chinese,
    this.requestTimeout = const Duration(seconds: 5),
    Duration? connectTimeout,
    this.reverseGeocodeTimeout = const Duration(seconds: 6),
    this.paymentWechatAppId = '',
    this.paymentWechatPartnerId = '',
    this.paymentWechatUniversalLink = '',
    this.petFoodScanBaseUrl = defaultPetFoodScanBaseUrl,
    this.petFoodScanAppId = defaultPetFoodScanAppId,
    this.petFoodScanApiKey = '',
    this.petFoodScanTimeout = const Duration(seconds: 30),
    this.petSoundsBaseUrl = defaultPetSoundsBaseUrl,
  }) : _connectTimeout = connectTimeout {
    final isLocalHttp =
        gatewayBaseUrl.scheme == 'http' &&
        (gatewayBaseUrl.host == 'localhost' ||
            gatewayBaseUrl.host == '127.0.0.1');
    if ((gatewayBaseUrl.scheme != 'https' && !isLocalHttp) ||
        gatewayBaseUrl.host.isEmpty) {
      throw ArgumentError.value(
        gatewayBaseUrl,
        'gatewayBaseUrl',
        'A valid HTTPS or localhost HTTP Gateway base URL is required.',
      );
    }
    if (environment.trim().isEmpty) {
      throw ArgumentError.value(
        environment,
        'environment',
        'The environment name cannot be empty.',
      );
    }
    if (requestTimeout <= Duration.zero) {
      throw ArgumentError.value(
        requestTimeout,
        'requestTimeout',
        'The request timeout must be positive.',
      );
    }
    if (connectTimeout != null && connectTimeout <= Duration.zero) {
      throw ArgumentError.value(
        connectTimeout,
        'connectTimeout',
        'The connect timeout must be positive.',
      );
    }
    if (reverseGeocodeTimeout <= Duration.zero) {
      throw ArgumentError.value(
        reverseGeocodeTimeout,
        'reverseGeocodeTimeout',
        'The reverse geocode timeout must be positive.',
      );
    }
    final scanBaseUrl = Uri.tryParse(petFoodScanBaseUrl.trim());
    if (scanBaseUrl == null ||
        (scanBaseUrl.scheme != 'https' && scanBaseUrl.scheme != 'http') ||
        scanBaseUrl.host.isEmpty) {
      throw ArgumentError.value(
        petFoodScanBaseUrl,
        'petFoodScanBaseUrl',
        'A valid HTTP(S) URL is required.',
      );
    }
    if (petFoodScanAppId.trim().isEmpty) {
      throw ArgumentError.value(
        petFoodScanAppId,
        'petFoodScanAppId',
        'The pet food scan app id cannot be empty.',
      );
    }
    if (petFoodScanTimeout <= Duration.zero) {
      throw ArgumentError.value(
        petFoodScanTimeout,
        'petFoodScanTimeout',
        'The pet food scan timeout must be positive.',
      );
    }
    final soundsBaseUrl = Uri.tryParse(petSoundsBaseUrl.trim());
    if (soundsBaseUrl == null ||
        soundsBaseUrl.scheme != 'https' ||
        soundsBaseUrl.host.isEmpty) {
      throw ArgumentError.value(
        petSoundsBaseUrl,
        'petSoundsBaseUrl',
        'A valid HTTPS URL is required.',
      );
    }
  }

  final Uri gatewayBaseUrl;
  final String environment;

  final AppLanguage language;
  final Duration requestTimeout;

  /// 高德逆地理编码单次请求超时（§7.4 配置分层）。
  ///
  /// 默认 6s，与硬编码时期完全一致；可用
  /// `--dart-define=FURBALL_REVERSE_GEOCODE_TIMEOUT_MS=<ms>` 单独调整。
  final Duration reverseGeocodeTimeout;
  final String paymentWechatAppId;
  final String paymentWechatPartnerId;
  final String paymentWechatUniversalLink;

  /// 「能不能吃」拍照识别（客户端直连百炼应用）的调用地址。
  final String petFoodScanBaseUrl;

  /// 百炼智能体（应用）ID。
  final String petFoodScanAppId;

  /// 百炼 API Key。只从本地 `.env`（`--dart-define-from-file=.env` 的
  /// `PET_FOOD_SCAN_DASHSCOPE_API_KEY`）或 `--dart-define` 注入，不写进仓库；
  /// 为空时识别入口明确报「识别服务未配置」，不会退回演示数据。
  final String petFoodScanApiKey;

  /// 拍照识别的读超时（视觉模型 + 应用编排比普通接口慢）。
  final Duration petFoodScanTimeout;

  /// 宠物声音库后端基地址（公开接口，末尾保留 `/`）。
  final String petSoundsBaseUrl;

  /// 声音服务基地址的 `Uri` 形式，并保证路径以 `/` 结尾。
  ///
  /// `Uri.resolve('v1/sounds')` 会把没有结尾斜杠的 `/pet` 当成文件、丢掉最后一段，
  /// 所以这里统一补一次；`--dart-define` 传 `https://host/pet` 也不会拼错。
  Uri get petSoundsBaseUri {
    final parsed = Uri.parse(petSoundsBaseUrl.trim());
    if (parsed.path.endsWith('/')) return parsed;
    return parsed.replace(path: '${parsed.path}/');
  }

  /// 是否配置了直连识别所需的 API Key。
  bool get hasPetFoodScanApiKey => petFoodScanApiKey.trim().isNotEmpty;

  final Duration? _connectTimeout;

  /// 连接建立（DNS/TCP/TLS + 送出请求）超时（§7.2 超时分层）。
  ///
  /// 未显式配置时与 [requestTimeout] 相同——默认值与分层前的单一 5s 完全一致；
  /// 需要弱网单独放宽连接阶段时，可用
  /// `--dart-define=FURBALL_HTTP_CONNECT_TIMEOUT_MS=<ms>` 覆盖而不影响
  /// 各接口的 `timeout` 覆盖（15s / 10s / 90s SSE）。
  Duration get connectTimeout => _connectTimeout ?? requestTimeout;

  String get sessionNamespace => 'furball_home.${environment.trim()}';

  factory AppConfig.fromEnvironment() {
    // 网关域名两种配置方式（详见 `gateway_environment.dart`）：
    // - 档位：`--dart-define=FURBALL_ENVIRONMENT=zhushi|dev|maoqiu`，
    //   `zhushi` → https://zhushi-test.smartcloudcon.com，
    //   `dev` → https://maoqiu1.zhushiai.com（**不传时的默认档**），
    //   `maoqiu` → https://maoqiu.zhushiai.com（正式，需显式传）；
    // - 显式 URL：`--dart-define=FURBALL_GATEWAY_BASE_URL=<url>` 优先级最高，
    //   本地代理、临时自建网关沿用该写法。
    const rawBaseUrl = String.fromEnvironment('FURBALL_GATEWAY_BASE_URL');
    // 2026-12-24 用户口径：「这个 App 就默认链接访问 maoqiu1.zhushiai.com 就行了」——
    // **不带参数构建时默认连开发环境**（`https://maoqiu1.zhushiai.com`，会话命名空间
    // `furball_home.dev`）。
    //
    // 历史：2026-10-27 默认 `dev` → 10-30 改正式 → 11-05 改回 `dev` → 11-10 改正式
    // → 2026-12-24 改回 `dev`。
    // 需要连正式 / 联调环境时显式传 `--dart-define=FURBALL_ENVIRONMENT=maoqiu|zhushi`。
    const rawEnvironment = String.fromEnvironment(
      'FURBALL_ENVIRONMENT',
      defaultValue: GatewayEnvironment.defaultEnvironment,
    );
    const rawLanguage = String.fromEnvironment(
      'FURBALL_LANGUAGE',
      defaultValue: 'zh',
    );
    const rawTimeoutMs = String.fromEnvironment(
      'FURBALL_REQUEST_TIMEOUT_MS',
      defaultValue: '5000',
    );
    const rawConnectTimeoutMs = String.fromEnvironment(
      'FURBALL_HTTP_CONNECT_TIMEOUT_MS',
    );
    const rawReverseGeocodeTimeoutMs = String.fromEnvironment(
      'FURBALL_REVERSE_GEOCODE_TIMEOUT_MS',
    );
    const rawPaymentWechatAppId = String.fromEnvironment(
      'FURBALL_PAYMENT_WECHAT_APP_ID',
    );
    const rawPaymentWechatPartnerId = String.fromEnvironment(
      'FURBALL_PAYMENT_WECHAT_PARTNER_ID',
    );
    const rawPaymentWechatUniversalLink = String.fromEnvironment(
      'FURBALL_PAYMENT_WECHAT_UNIVERSAL_LINK',
    );
    // 「能不能吃」拍照识别：应用 ID 可写死默认值；Key 只从本地 `.env`
    // （`--dart-define-from-file=.env`）或 `--dart-define` 注入，不写进仓库。
    const rawPetFoodScanBaseUrl = String.fromEnvironment(
      'PET_FOOD_SCAN_BASE_URL',
      defaultValue: AppConfig.defaultPetFoodScanBaseUrl,
    );
    const rawPetFoodScanAppId = String.fromEnvironment(
      'PET_FOOD_SCAN_APP_ID',
      defaultValue: AppConfig.defaultPetFoodScanAppId,
    );
    const rawPetFoodScanApiKey = String.fromEnvironment(
      'PET_FOOD_SCAN_DASHSCOPE_API_KEY',
    );
    const rawPetFoodScanTimeoutMs = String.fromEnvironment(
      'PET_FOOD_SCAN_TIMEOUT_MS',
      defaultValue: '30000',
    );
    const rawPetSoundsBaseUrl = String.fromEnvironment(
      'PET_SOUNDS_BASE_URL',
      defaultValue: AppConfig.defaultPetSoundsBaseUrl,
    );
    final baseUrl = Uri.tryParse(
      GatewayEnvironment.resolveGatewayBaseUrl(
        rawBaseUrl: rawBaseUrl,
        rawEnvironment: rawEnvironment,
      ),
    );
    if (baseUrl == null || baseUrl.host.isEmpty) {
      throw StateError('FURBALL_GATEWAY_BASE_URL is not a valid URL.');
    }
    final timeoutMs = int.tryParse(rawTimeoutMs);
    if (timeoutMs == null || timeoutMs <= 0) {
      throw StateError(
        'FURBALL_REQUEST_TIMEOUT_MS must be a positive integer.',
      );
    }
    final rawConnectTimeout = rawConnectTimeoutMs.trim();
    Duration? connectTimeout;
    if (rawConnectTimeout.isNotEmpty) {
      final connectTimeoutMs = int.tryParse(rawConnectTimeout);
      if (connectTimeoutMs == null || connectTimeoutMs <= 0) {
        throw StateError(
          'FURBALL_HTTP_CONNECT_TIMEOUT_MS must be a positive integer.',
        );
      }
      connectTimeout = Duration(milliseconds: connectTimeoutMs);
    }
    final rawReverseGeocodeTimeout = rawReverseGeocodeTimeoutMs.trim();
    var reverseGeocodeTimeout = const Duration(seconds: 6);
    if (rawReverseGeocodeTimeout.isNotEmpty) {
      final reverseGeocodeTimeoutMs = int.tryParse(rawReverseGeocodeTimeout);
      if (reverseGeocodeTimeoutMs == null || reverseGeocodeTimeoutMs <= 0) {
        throw StateError(
          'FURBALL_REVERSE_GEOCODE_TIMEOUT_MS must be a positive integer.',
        );
      }
      reverseGeocodeTimeout = Duration(milliseconds: reverseGeocodeTimeoutMs);
    }
    final petFoodScanTimeoutMs = int.tryParse(rawPetFoodScanTimeoutMs.trim());
    if (petFoodScanTimeoutMs == null || petFoodScanTimeoutMs <= 0) {
      throw StateError('PET_FOOD_SCAN_TIMEOUT_MS must be a positive integer.');
    }

    return AppConfig(
      gatewayBaseUrl: baseUrl,
      environment: GatewayEnvironment.sessionEnvironmentName(rawEnvironment),
      language: AppLanguage.parse(rawLanguage),
      requestTimeout: Duration(milliseconds: timeoutMs),
      connectTimeout: connectTimeout,
      reverseGeocodeTimeout: reverseGeocodeTimeout,
      paymentWechatAppId: rawPaymentWechatAppId.trim(),
      paymentWechatPartnerId: rawPaymentWechatPartnerId.trim(),
      paymentWechatUniversalLink: rawPaymentWechatUniversalLink.trim(),
      petFoodScanBaseUrl: rawPetFoodScanBaseUrl.trim(),
      petFoodScanAppId: rawPetFoodScanAppId.trim(),
      petFoodScanApiKey: rawPetFoodScanApiKey.trim(),
      petFoodScanTimeout: Duration(milliseconds: petFoodScanTimeoutMs),
      petSoundsBaseUrl: rawPetSoundsBaseUrl.trim(),
    );
  }
}
