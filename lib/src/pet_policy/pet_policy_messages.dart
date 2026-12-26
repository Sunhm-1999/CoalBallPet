import '../config/app_config.dart';
import 'pet_policy_models.dart';

/// 「养宠政策」页的用户可见文案（语言目录）。
///
/// 写法与 `pet_guide_messages.dart` 一致：同一 getter 给中英两版。
///
/// 边界：**政策正文本身**（条例原文、材料清单、网点地址）是各城市公开信息的原文
/// 摘录，随包数据保持中文，不在这里翻译；本目录只负责页面骨架、分区标题与操作文案。
/// 英文界面下页面会多一行「政策正文为中文」的说明（[contentLanguageNote]），
/// 避免用户以为是漏翻。
final class PetPolicyMessageCatalog {
  const PetPolicyMessageCatalog(this.language);

  const PetPolicyMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ———————————————— 页面骨架 ————————————————

  /// 二级页标题（与首页快捷入口那枚的名字保持一致）。
  String get pageTitle => _english ? 'Pet policies' : '养宠政策';

  /// 返回键的无障碍语义。
  String get backSemantic => _english ? 'Back to Furball House' : '返回毛球小屋';

  /// 进页时给读屏用户的一句总述。
  String get pageIntro => _english
      ? 'City dog policy: regulations, licence steps, service points and banned breeds.'
      : '城市养犬政策：管理条例、狗证办理、办理地点与禁养品种。';

  /// 「全国通用」档在顶栏 / 首屏的短名（英文给 China，避免胶囊被截断）。
  String get nationalShortName => _english ? 'China' : '全国';

  /// 顶栏城市选择器整条的无障碍语义。
  String get citySwitcherSemantic => _english ? 'Choose city policy' : '选择城市政策';

  /// 顶栏展示用：优先区县（参考图「余杭区」），拿不到区县时回落城市名。
  ///
  /// [district] 可能是空字符串（逆地理只给了城市），这时不要露出一个空白胶囊。
  String cityChipLabel({required String city, String? district}) {
    final trimmed = district?.trim() ?? '';
    return trimmed.isEmpty ? city : trimmed;
  }

  /// 选择城市弹层的标题。
  String get citySheetTitle => _english ? 'Choose a city' : '选择城市';

  // ———————————————— 首屏 ————————————————

  /// 首屏大标题前半段（深色字）。
  String get heroTitleLead => _english ? 'City' : '城市';

  /// 首屏大标题后半段（品牌橙字）。
  String get heroTitleAccent => _english ? 'dog policy' : '养犬政策';

  /// 首屏副标题。
  String get heroSubtitle =>
      _english ? 'License your dog, be a responsible owner' : '依法办证 争做文明养犬人';

  /// 首屏整体语义（读屏一次读完标题与副标题）。
  String heroSemantic(String city) => _english
      ? 'Dog policy for $city. $heroSubtitle.'
      : '$city城市养犬政策。$heroSubtitle';

  // ———————————————— 页签 ————————————————

  String tabLabel(PetPolicySection section) => switch (section) {
    PetPolicySection.regulation => _english ? 'Rules' : '管理条例',
    PetPolicySection.license => _english ? 'Licence' : '狗证办理',
    PetPolicySection.offices => _english ? 'Locations' : '办理地点',
    PetPolicySection.banned => _english ? 'Banned' : '禁养品种',
  };

  String get tabBarSemantic => _english ? 'Policy sections' : '政策内容分类';

  // ———————————————— 管理条例 ————————————————

  /// 法规元信息：「现行条例 · 更新于 2026 年 10 月」。
  String lawMeta(String updatedLabel) => _english
      ? 'Current regulation · updated $updatedLabel'
      : '现行条例 · 更新于 $updatedLabel';

  /// 法规摘要标题。
  String get lawSummaryTitle => _english ? 'At a glance' : '适用范围';

  // ———————————————— 狗证办理 ————————————————

  String get conditionsTitle => _english ? 'Who can apply' : '办理条件';

  String get materialsTitle => _english ? 'Documents' : '所需材料';

  String get stepsTitle => _english ? 'How to apply' : '办理流程';

  String get feeTitle => _english ? 'Fee' : '办理费用';

  String get timelineTitle => _english ? 'Processing time' : '办理时限';

  /// 「费用与时限」合并分区的标题（两块信息共用一个小标题）。
  String get feeAndTimelineTitle =>
      _english ? 'Fee & processing time' : '费用与时限';

  String get onlineTitle => _english ? 'Online channels' : '线上渠道';

  String get notesTitle => _english ? 'Good to know' : '注意事项';

  // ———————————————— 办理地点 ————————————————

  /// 线下办理点分区标题。
  String get officesTitle => _english ? 'Service points' : '线下办理点';

  /// 线上办理分区标题（办理地点页顶部先给线上出口）。
  String get officesOnlineTitle => _english ? 'Apply online' : '先线上办理';

  /// 网点列表上方的口径说明（登记窗口与指定免疫点都会列在这里）。
  String get officesNote => _english
      ? 'Points include registration windows and designated vaccination clinics; services vary by point.'
      : '网点包含登记窗口与指定免疫点，具体可办业务以网点现场为准。';

  /// 网点为空时的说明。
  String get officesEmpty => _english
      ? 'No service point is listed for this city yet. Apply online or call 12345 for the latest list.'
      : '暂未收录该城市的线下网点，可先线上办理，或拨打 12345 咨询最新网点。';

  /// 网点电话按钮。
  String get callLabel => _english ? 'Call' : '拨打';

  /// 网点地址复制按钮。
  String get copyAddressLabel => _english ? 'Copy address' : '复制地址';

  /// 复制成功提示。
  String get copiedToast => _english ? 'Copied' : '已复制到剪贴板';

  /// 拨号失败提示。
  String get callFailedToast =>
      _english ? 'Could not open the dialer' : '没能打开拨号';

  /// 网点卡片的读屏语义。
  String officeSemantic(PetPolicyOffice office) {
    final area = office.area.trim();
    final prefix = area.isEmpty ? '' : '$area ';
    return _english
        ? '$prefix${office.name}. ${office.address}'
        : '$prefix${office.name}。${office.address}';
  }

  // ———————————————— 禁养品种 ————————————————

  String get bannedTitle => _english ? 'Banned breeds' : '禁养犬品种';

  /// 名单为空时的说明。
  String get bannedEmpty => _english
      ? 'No banned-breed list is available for this city yet. Check the local public security bureau announcement.'
      : '暂未收录该城市的禁养犬名单，请以当地公安机关最新公布为准。';

  /// 禁养提示条的第一行。
  String get bannedAlertTitle =>
      _english ? 'Not allowed in restricted areas' : '重点管理区禁止饲养';

  String get bannedAlertBody => _english
      ? 'Keeping a banned breed in a restricted area may lead to removal of the dog and a fine.'
      : '在重点管理区饲养禁养犬只，可能被收容犬只并处以罚款。';

  // ———————————————— 定位提示 ————————————————

  /// 定位中提示条。
  String get locatingNotice => _english ? 'Locating your city…' : '正在定位当前城市…';

  /// 定位失败（无权限 / 服务关闭 / 超时）提示条标题。
  String get locationUnavailableTitle =>
      _english ? 'Location unavailable' : '没能定位到当前城市';

  /// 定位失败提示条正文：说明正在看哪一档内容。
  String locationUnavailableBody(String city) => _english
      ? 'Showing $city guidance. Choose your city or try locating again.'
      : '当前展示$city，可手动选择城市或重新定位。';

  /// 定位被系统拒绝时的提示。
  String get locationDeniedBody => _english
      ? 'Allow location access to open your city policy automatically.'
      : '开启定位权限后，进入页面会自动打开你所在城市的政策。';

  /// 「去开启定位」按钮。
  String get openLocationSettings => _english ? 'Open settings' : '去开启定位';

  /// 定位权限被拒时的整页空态：说明为什么这里没有内容。
  ///
  /// 用户口径 2026-10-21（逐字）：「提示只要一个毛小球，然后加提示需要去开启定位权限
  /// 这类的文案，加上一个按钮，按钮文案：去开启」；同日再收短：「提示文案太长了」——
  /// 19 字压到 13 字，360dp 窄屏一行读完。
  String get permissionEmptyTitle =>
      _english ? 'Turn on location to see local policies' : '开启定位，查看本地养宠政策';

  /// 空态按钮文案（用户指定「去开启」）。
  String get openPermissionAction => _english ? 'Turn on' : '去开启';

  /// 「重新定位」按钮。
  String get retryLocate => _english ? 'Locate again' : '重新定位';

  /// 定位到了，但该城市尚未收录时的提示标题。
  String unsupportedCityTitle(String city) =>
      _english ? '$city is not covered yet' : '暂未收录$city的政策';

  /// 未收录城市的正文。
  String get unsupportedCityBody => _english
      ? 'Showing the national guidance for now. You can switch to a nearby covered city.'
      : '先展示全国通用政策，也可以切换到已收录的城市查看。';

  // ———————————————— 页尾 ————————————————

  String get sourcesTitle => _english ? 'Sources' : '信息来源';

  /// 页尾免责声明。
  String get disclaimerTitle =>
      _english ? 'Please verify locally' : '以当地最新规定为准';

  String disclaimerBody(String updatedLabel) => _english
      ? 'Policy data is compiled from public sources and was last updated in $updatedLabel. Rules and fees may change; always follow the latest announcement from your local public security and urban management departments.'
      : '政策信息来自公开渠道，最后更新于$updatedLabel。各地规定、收费与网点可能调整，办理前请以当地公安、城管等部门最新公告为准。';

  /// 英文界面下的政策正文说明。
  String get contentLanguageNote => _english
      ? 'Policy text below is provided in Chinese, as published by local authorities.'
      : '';

  /// 来源链接打开失败。
  String get sourceOpenFailed =>
      _english ? 'Could not open this link' : '链接打不开，请稍后再试';

  /// 来源链接的读屏语义。
  String sourceSemantic(String title) =>
      _english ? 'Open source: $title' : '打开来源：$title';
}
