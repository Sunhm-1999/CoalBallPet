import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../pages/agreement_h5_page.dart';

/// 数字服务协议的**内置 HTML 资源路径**。
///
/// 协议正文随包放在 `assets/legal/`：旧域名上的线上页面仍带旧品牌、旧公司名和
/// 内部核对附录，因此 App 不再请求线上协议页，统一渲染内置版本。
const String cloudStorageServiceAgreementAsset =
    'assets/legal/cloud-storage-service-agreement.html';

/// 全能 AI 服务协议。
const String allRoundAiServiceAgreementAsset =
    'assets/legal/all-round-ai-service-agreement.html';

/// 智能喂食服务协议。
const String smartFeedingServiceAgreementAsset =
    'assets/legal/smart-feeding-service-agreement.html';

/// 在 **App 内**打开某份内置服务协议：push [AgreementH5Page]，由它在内容区用
/// WebView 渲染随包 HTML。
///
/// [title] 由各 feature 的文案目录给（顶栏协议名），[language] 决定页内兜底文案语言。
Future<void> openServiceAgreementH5(
  BuildContext context, {
  required String assetPath,
  required String title,
  required AppLanguage language,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => AgreementH5Page(
        title: title,
        assetPath: assetPath,
        language: language,
      ),
    ),
  );
}
