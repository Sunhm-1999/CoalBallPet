import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../pages/agreement_h5_page.dart';

/// 数字服务协议的 **H5 页面地址**（同一台服务器、同一个 nginx `location /xieyi/`）。
///
/// 2026-11-28 上线：`maoqiu.zhushiai.com` 的 nginx 里 `location /xieyi/` →
/// `alias /var/www/xieyi/`；服务器上的文件名**必须保持 ASCII**（中文文件名会让 URL 变成
/// 百分号编码，内嵌 WebView 处理不一致）——下面各地址与服务器上的文件名一一对应。
///
/// 协议改版 / 换域名**只改这一处**：各付费面上那颗可点的协议名立刻指向新地址
/// （行内链接形态与识别器见 `widgets/agreement_link_text.dart`）。
///
/// 云回看 / 云存储支付底栏（`pages/devices_cloud_service_widgets.dart`）。
const String cloudStorageServiceAgreementUrl =
    'https://maoqiu.zhushiai.com/xieyi/cloud-storage-service-agreement.html';

/// 全能 AI 开通页（`pages/camera_ai_upgrade_page.dart`）。
const String allRoundAiServiceAgreementUrl =
    'https://maoqiu.zhushiai.com/xieyi/all-round-ai-service-agreement.html';

/// 智能喂食落地页底栏的协议勾选（`pages/devices_smart_feeding_service_page.dart`）。
///
/// 2026-11-17 新增：协议正文见 `docs/服务协议/智能喂食服务协议.md`（生成 HTML 后与
/// 其它四份一样部署到服务器 `/xieyi/`）。
const String smartFeedingServiceAgreementUrl =
    'https://maoqiu.zhushiai.com/xieyi/smart-feeding-service-agreement.html';

/// 《煤球宠物会员协议》的线上 H5（2026-11-23 上线）。
///
/// 用户口径 2026-11-23（逐字）：「https://maoqiu.zhushiai.com/xieyi/membership-agreement.html
/// 部署好了，换为调用这个 h5」——铲屎官中心的「立即开通」套餐页与增购毛球页底部那颗
/// 「《煤球宠物会员协议》」链接，都从 App 内置长文本改为在 App 内 WebView 打开这一份。
const String membershipAgreementUrl =
    'https://maoqiu.zhushiai.com/xieyi/membership-agreement.html';

/// 在 App 内打开《煤球宠物会员协议》线上 H5（与其它服务协议同一条链路）。
Future<void> openMembershipAgreementH5(
  BuildContext context, {
  required String title,
  required AppLanguage language,
}) {
  return openServiceAgreementH5(
    context,
    url: membershipAgreementUrl,
    title: title,
    language: language,
  );
}

/// 客户端《用户协议》/《隐私政策》的线上 H5（2026-11-19 上线）。
///
/// 2026-11-19 用户口径（逐字）：「我用线上的了，请你把登录、注册和我的页面的所有客户端
/// 写死的协议页面改为调用线上的这两个h5」——三个入口（登录/注册页、首屏隐私弹窗、
/// 「我的」页）原先都渲染客户端内置的长文本
/// （`ProfileLegalDocumentBody`），现在统一在 App 内用 WebView 打开这两份线上页面。
///
/// 文件名与服务器上的一致（ASCII），正文由 `docs/服务协议/build_legal_html.py` 从
/// App 内置文本逐字导出。
const String clientUserAgreementUrl =
    'https://maoqiu.zhushiai.com/xieyi/client-user-agreement.html';
const String clientPrivacyPolicyUrl =
    'https://maoqiu.zhushiai.com/xieyi/client-privacy-policy.html';

/// 在 App 内打开客户端《用户协议》/《隐私政策》的线上 H5。
///
/// [title] 由调用方的文案目录给（顶栏协议名），[language] 决定页内兜底文案语言，
/// [userAgreement] 决定打开哪一份；加载失败 / 平台无 WebView 时由 [AgreementH5Page]
/// 自己走兜底出口，不在这里另做分支。
Future<void> openClientLegalH5(
  BuildContext context, {
  required bool userAgreement,
  required String title,
  required AppLanguage language,
}) {
  return openServiceAgreementH5(
    context,
    url: userAgreement ? clientUserAgreementUrl : clientPrivacyPolicyUrl,
    title: title,
    language: language,
  );
}

/// 在 **App 内**打开某份服务协议：push [AgreementH5Page]，由它在内容区用 WebView 渲染
/// 线上 H5。
///
/// 需求方口径 2026-11-28（逐字）：「这些协议都不应该跳转浏览器打开，而是 app 内部拉起
/// h5」——所以这里**不**调 `url_launcher`；跳系统浏览器只在页内兜底态里保留为出口
/// （当前平台没有 WebView 实现、或主文档加载失败时），那不是默认行为。
///
/// [title] 由各 feature 的文案目录给（顶栏协议名），[language] 决定页内兜底文案语言。
Future<void> openServiceAgreementH5(
  BuildContext context, {
  required String url,
  required String title,
  required AppLanguage language,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          AgreementH5Page(title: title, url: url, language: language),
    ),
  );
}
