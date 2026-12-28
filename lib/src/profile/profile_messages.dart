import '../config/app_config.dart';

/// 「我的」相关页面（账户设置 / 账号与安全 / 收货地址 / 我的订单 / 关于 / 协议与
/// 隐私 / 会员与支付方式展示 / 宠物档案入口）的用户可见文案。
///
/// 与 `ProfileLedgerMessageCatalog` 的分工：**账本 / 明细**（余额、收支流水、
/// 兑换记录）在 `profile/profile_ledger_messages.dart`；本目录收其余「我的」文案。
///
/// 与其余目录同构：按语言切分，全部文案集中在此，页面不散落硬编码（AGENTS §27）。
///
/// 注意：用户协议 / 隐私政策正文属于**长法律文本**，英文版由
/// `widgets/profile_legal_document_texts_en.dart` 的正文表按语言提供
/// （经 `ProfileLegalDocumentBody` 的 `language` 入参取用），
/// **上线前必须经法务复核**（见 `docs/ui调整日志.md` 的登记）。
/// 本目录里的《煤球宠物会员协议》正文同理，同样需法务复核。
final class ProfileMessageCatalog {
  const ProfileMessageCatalog(this.language);

  const ProfileMessageCatalog.chinese() : language = AppLanguage.chinese;

  const ProfileMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  // ---------- 通用 ----------

  String get backLabel => _t('返回', 'Back');

  String get cancelLabel => _t('取消', 'Cancel');

  String get confirmLabel => _t('确定', 'OK');

  String get saveLabel => _t('保存', 'Save');

  String get deleteLabel => _t('删除', 'Delete');

  String get editLabel => _t('编辑', 'Edit');

  String get notFilledLabel => _t('未填写', 'Not set');

  String get genderLabel => _t('性别', 'Gender');

  String get nicknameLabel => _t('昵称', 'Name');

  String get breedLabel => _t('品种', 'Breed');

  /// 「毛色」行：**只读派生值**——取品种目录里那一支自带的毛色（`PetBreedOption.hairColor`，
  /// 与建档页「毛色」行同一口径）。拿不到（裸名品种 / 未选品种）时整行不显示。
  String get hairColorLabel => _t('毛色', 'Coat color');

  /// 「年龄阶段」行：**只读派生值**——按**这只宠物的年龄**算
  /// （不满 1 岁 →「年幼」，其余 →「成年」，年龄未知 →「未知」）。它不是落库字段。
  String get ageStageLabel => _t('年龄阶段', 'Age stage');

  String get lifeStagePuppy => _t('年幼', 'Young');

  String get lifeStageAdult => _t('成年', 'Adult');

  /// 年龄阶段**判不出来**（档案没填生日、服务端也没有整岁年龄）：显示「未知」而不是「成年」
  /// ——与建档页那条口径一致（缺失不等于成年，见 `first_use/first_use_messages.dart`）。
  String get lifeStageUnknown => _t('未知', 'Unknown');

  /// 「品种」行可点开修改后的无障碍标签（2026-10-19：详情页复用建档页那套整页
  /// 「物种与品种」选择器，选猫咪品种会把物种一并改掉）。只作 `Semantics.label`，
  /// 不占版面、不改这一行的可见文字。
  String get selectBreedLabel => _t('选择物种与品种', 'Select species and breed');

  String get birthDateLabel => _t('出生日期', 'Birthday');

  String get selectBirthMonthLabel => _t('选择出生年月', 'Select birth month');

  /// 表单里未选择出生年月时的占位（含「请」，与弹层标题不是同一句）。
  String get birthMonthHint => _t('请选择出生年月', 'Select birth month');

  /// 「体重」行（用户口径 2026-10-23：与创建宠物档案页同一行、同一个滚轮弹层）。
  ///
  /// 2026-10-27 起体重在服务端（`pet.weight_kg` → `HomePet.weightKg`）：详情页进面直接显示
  /// 服务端值，弹层点确定即调用 `POST /coalballpet/users/pets/{petId}/weight` 保存，
  /// 不再写本机 SharedPreferences。
  String get weightLabel => _t('体重', 'Weight');

  /// 体重选择弹层的标题（与「选择出生年月」同构，不是表单占位那句）。
  String get selectWeightLabel => _t('选择体重', 'Select weight');

  /// 体重保存成功 toast（[weight] 是展示值，如 `12.3 kg`）。
  String petWeightSavedToast(String weight) =>
      _t('已记录体重 $weight', 'Weight saved: $weight');

  /// 体重保存失败 toast（服务端不可用 / 网络失败 / 非所有者）；保持原值让用户重试。
  String get petWeightSaveFailed =>
      _t('体重保存失败，请重试', 'Could not save weight. Try again.');

  String get viewLabel => _t('查看', 'View');

  // ---------- 宠物档案（物种 / 年龄 / 生日） ----------

  String get speciesDogLabel => _t('狗狗', 'Dog');

  String get speciesCatLabel => _t('猫咪', 'Cat');

  String get speciesPetLabel => _t('宠物', 'Pet');

  String get ageUnknownLabel => _t('年龄未知', 'Age unknown');

  /// 宠物年龄（岁）。
  String ageYearsLabel(int years) => _t('$years 岁', '$years yrs');

  /// 首屏选过的月龄：在年龄未知的旧建档字段之上补充展示。
  String ageMonthsLabel(int months) => _t('$months个月', '$months mo');

  /// 幼年档位（宠物卡 meta 兜底文案）。
  String get petAgeYoungLabel => _t('幼年（0–1 岁）', 'Young (0–1 yr)');

  String get noRecordsLabel => _t('暂无记录', 'No records');

  /// 出生年月（表单回显，如「2026年8月」/「Aug 2026」）。
  String birthMonthValue(int year, int month) =>
      _en ? '${monthAbbreviations[month - 1]} $year' : '$year年$month月';

  /// 出生年滚轮标签（如「2026年」/「2026」）。
  String birthYearWheelLabel(int year) => _t('$year年', '$year');

  /// 出生月滚轮标签（如「1月」/「Jan」）。
  String birthMonthWheelLabel(int month) =>
      _en ? monthAbbreviations[month - 1] : '$month月';

  /// 会员有效期等长日期（如「2026年8月19日」/「Aug 19, 2026」）。
  String fullDate(DateTime date) => _en
      ? '${monthAbbreviations[date.month - 1]} ${date.day}, ${date.year}'
      : '${date.year}年${date.month}月${date.day}日';

  /// 英文月份缩写（1 月起）；中文口径不走这张表。
  static const monthAbbreviations = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  // ---------- 宠物入口 / 列表 ----------

  String get addPetLabel => _t('添加宠物', 'Add a pet');

  String get createPetTitle => _t('创建宠物', 'Create a pet');

  String get createPetCopy => _t('建立新的宠物档案', 'Set up a new pet profile');

  String get joinSharedPetTitle => _t('添加分享宠物', 'Add a shared pet');

  String get joinSharedPetCopy =>
      _t('扫描分享二维码加入宠物', 'Scan a share QR code to join');

  String get noPetsTitle => _t('还没有宠物', 'No pets yet');

  String get noPetsCopy =>
      _t('添加第一只宠物，开始记录它的日常', 'Add your first pet to start its diary');

  /// 「查看 ›」列表跳转标签（窄容器，英文保持同宽内）。
  String viewAllPetsSemantic(int count) =>
      _t('查看全部宠物，共$count只', 'View all $count pets');

  /// 「我的宠物」列表行右侧编辑图标的读屏文案（用户口径 2026-10-30：编辑从按钮
  /// 改成一枚图标，进详情）。
  String editPetSemantic(String name) => _t('编辑$name', 'Edit $name');

  String petProfileTitle(String name) => _t('$name资料', '$name Info');

  String get petSettingsTitle => _t('宠物设置', 'Pet Settings');

  String get saveChangesLabel => _t('保存修改', 'Save changes');

  String get savingLabel => _t('保存中…', 'Saving…');

  String get sharePetLabel => _t('分享宠物', 'Share pet');

  String get completePetProfileHint =>
      _t('请完整填写宠物档案', 'Please complete the pet profile');

  /// 被分享的宠物（只读）提示。
  String sharedPetNotice(String name) =>
      _t('由$name分享，仅可查看宠物资料', 'Shared by $name · view only');

  String get familyMemberFallback => _t('家庭成员', 'a family member');

  // ---------- 昵称弹窗 ----------

  String get editNicknameTitle => _t('修改昵称', 'Edit nickname');

  String get newNicknameHint => _t('请输入新的昵称', 'Enter a new nickname');

  /// 昵称命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 与宠物昵称、专属形象名字共用同一份词库（`data/content_safety.dart` 的
  /// `shortNameContainsSensitive`），服务端 `user_rpc` 用同一套词表独立判定。
  /// 命中时**留在输入框**，不要退成通用的「请求参数异常」。
  String get nicknameSensitive => _t(
    '昵称包含敏感词，请重新填写',
    'That name contains blocked words. Please pick another one',
  );

  // ---------- 关于我们 ----------

  String get contactEmailLabel => _t('联系邮箱', 'Contact email');

  String get appName => _t('煤球宠物', 'Meiqiu Pet');

  String versionLabel(String version) => _t('版本 $version', 'Version $version');

  String get appIconSemantic => _t('煤球宠物 app 图标', 'Meiqiu Pet app icon');

  String get aboutMeiqiuTitle => _t('关于煤球', 'About Meiqiu');

  String get aboutIcpMock =>
      _t('苏ICP备00000000号-1A', 'ICP Filing No. 00000000-1A');

  String get aboutCopyrightNotice => _t(
    '©2026 南京煤球科技有限公司 版权所有',
    '©2026 Nanjing Meiqiu Technology Co., Ltd. All rights reserved.',
  );

  String get aboutIntro => _t(
    '我们希望把琐碎的照护变得简单而可靠，让每一次喂食、陪伴和健康记录，都成为人与毛球之间值得珍藏的日常。',
    'We want everyday care to feel simple and dependable — every meal, every moment together, every health record worth keeping.',
  );

  String get aboutBeliefTitle => _t('我们相信', 'What we believe');

  String get aboutPrinciple1Title =>
      _t('理解每一只毛球', 'Every pet is an individual');

  String get aboutPrinciple1Copy =>
      _t('尊重不同的生活节奏', 'Every rhythm deserves respect');

  String get aboutPrinciple2Title => _t('让照护更有把握', 'Care you can count on');

  String get aboutPrinciple2Copy =>
      _t('重要变化及时被看见', 'Important changes, seen early');

  String get aboutPrinciple3Title => _t('把陪伴留在家里', 'Company that stays home');

  String get aboutPrinciple3Copy =>
      _t('记录共同生活的日常', 'A record of life together');

  String get companyName =>
      _t('南京煤球科技有限公司', 'Nanjing Meiqiu Technology Co., Ltd.');

  // ---------- 我的页头部 ----------

  String get myProfileTitle => _t('我的', 'Me');

  /// 「我的设备」半宽卡片标题。
  String get myDevicesTitle => _t('我的设备', 'My devices');

  /// 「我的设备」半宽卡片上的数量文案。
  String deviceCountLabel(int count) =>
      _t('$count 台', '$count device${count == 1 ? '' : 's'}');

  /// 「我的宠物」半宽卡片上的数量文案。
  String petCountLabel(int count) =>
      _t('$count 只', '$count pet${count == 1 ? '' : 's'}');

  String get checkUpdateLabel => _t('检查更新', 'Check for updates');

  String get alreadyLatestVersionToast =>
      _t('已是最新版本', 'You are on the latest version');

  String get accountSettingsSemantic => _t('账户设置', 'Account settings');

  String get shippingAddressSemantic => _t('收货地址', 'Shipping address');

  // ---------- 收货地址 ----------

  String get defaultAddressLabel => _t('默认地址', 'Default');

  String get setDefaultAddressLabel => _t('设为默认', 'Set default');

  String get defaultAddressSemantic => _t('默认地址', 'Default address');

  String get setDefaultAddressSemantic =>
      _t('设为默认地址', 'Set as default address');

  String get noAddressTitle => _t('还没有收货地址', 'No shipping address yet');

  String get noAddressCopy => _t('新增一个地址，下单时更快', 'Add one to check out faster');

  String get addAddressButton => _t('新增收货地址', 'Add shipping address');

  String get recipientLabel => _t('收货人', 'Recipient');

  String get recipientHint => _t('收货人姓名', 'Recipient name');

  String get phoneLabel => _t('手机号码', 'Phone');

  String get phoneHint => _t('11 位手机号码', '11-digit phone number');

  String get regionLabel => _t('所在地区', 'Region');

  String get regionHint =>
      _t('请选择省 / 市 / 区', 'Choose province / city / district');

  String get regionPickSemantic => _t('选择所在地区', 'Choose region');

  String regionValueSemantic(String region) =>
      _t('所在地区 $region', 'Region $region');

  String get detailAddressLabel => _t('详细地址', 'Street address');

  String get detailAddressHint =>
      _t('街道、门牌号、楼栋和房间号', 'Street, building and room number');

  String get addressTagLabel => _t('地址标签', 'Label');

  String get setAsDefaultTitle => _t('设为默认地址', 'Set as default');

  String get setAsDefaultCopy => _t('下单时优先使用该地址', 'Used first at checkout');

  String get recipientRequiredError =>
      _t('请输入收货人姓名', 'Enter the recipient name');

  String get phoneRequiredError =>
      _t('请输入 11 位手机号', 'Enter an 11-digit phone number');

  String get regionRequiredError => _t('请选择所在地区', 'Choose a region');

  String get detailRequiredError => _t('请输入详细地址', 'Enter the street address');

  /// 地址标签**值**（`家` / `公司` / `学校`）→ 英文展示名。
  ///
  /// 标签是落库值（`AddressBookEntry.tag` 原样保存与匹配），**不随语言改变**；
  /// 只在这里按语言给出展示名，未命中时原样返回。
  String addressTagDisplayName(String tag) {
    if (!_en) return tag;
    return switch (tag) {
      '家' => 'Home',
      '公司' => 'Work',
      '学校' => 'School',
      _ => tag,
    };
  }

  // ---------- 我的订单 ----------

  String orderSemantic(String name) =>
      _t('查看$name订单详情', 'View $name order details');

  /// 订单号右侧那枚复制按钮的**无障碍标签**（图标按钮没有可见文案）。
  String get orderNoCopyLabel => _t('复制订单号', 'Copy order no.');

  /// 复制订单号后的回执（全局 toast）。
  String get orderNoCopied => _t('订单号已复制', 'Order no. copied');

  /// 订单金额行的标签。
  ///
  /// 用户口径 2026-11-02：「实付款」收成「付款」——订单卡与订单详情页共用这一处，
  /// 两边的口径保持一致。
  ///
  /// 用户口径 2026-11-02（第二轮）：再收成「金额」——仍是这两处共用的同一个标签
  /// （订单卡右下角一行、订单详情「订单信息」的合计行）。
  ///
  /// 用户口径（本次任务）：「订单卡片内去掉『金额』文字」——订单卡那一处标签取消，
  /// 卡上只留金额数值。
  ///
  /// 用户口径（订单详情改版任务）：「没有重复信息」——详情页「订单信息」的合计行
  /// 整行去掉（金额下沉到 hero 右上角**唯一一处**大金额：24 号字压着数字自己就说清了
  /// 那是钱，不再需要「金额」这个标签；同一屏原本在「商品信息」里还有第二处金额）。
  /// **本字段因此全仓再无渲染点**；不删它是因为它仍是这条文案的唯一出处
  /// （两轮口径沿革都记在这里），将来要放进商品明细或收据导出时直接复用。
  String get paidAmountLabel => _t('金额', 'Amount');

  String get payNowLabel => _t('去支付', 'Pay now');

  String get orderInfoTitle => _t('订单信息', 'Order info');

  String get orderNoFieldLabel => _t('订单编号', 'Order no.');

  /// 订单行里的短标签「订单号」（与「订单编号」不是同一句，不要合并）。
  String get orderNoRowLabel => _t('订单号', 'Order no.');

  String get orderedAtLabel => _t('下单时间', 'Ordered at');

  String get paymentMethodFieldLabel => _t('支付方式', 'Payment');

  String get pendingPaymentLabel => _t('待支付', 'Unpaid');

  String get paidLabel => _t('已支付', 'Paid');

  String get paymentFailedLabel => _t('支付失败', 'Payment failed');

  String get processingLabel => _t('处理中', 'Processing');

  String get refundingLabel => _t('退款中', 'Refunding');

  String get refundedLabel => _t('已退款', 'Refunded');

  String get expiredLabel => _t('已过期', 'Expired');

  String get canceledLabel => _t('已取消', 'Canceled');

  String get unknownStateLabel => _t('状态未知', 'Unknown status');

  /// 支付方式未知时的占位：不再用「待支付」冒充支付方式（用户口径：支付方式不能空着）。
  String get unknownPaymentLabel => '—';

  String get cancelOrderLabel => _t('取消订单', 'Cancel order');

  String get cancelOrderConfirmTitle => _t('取消这笔订单？', 'Cancel this order?');

  String get cancelOrderConfirmCopy => _t(
    '取消后订单会关闭，需要时请重新下单。',
    'The order will be closed. Place a new one if you still need it.',
  );

  String get cancelOrderSuccess => _t('订单已取消', 'Order canceled');

  String get cancelOrderFailed =>
      _t('取消失败，请重试', 'Could not cancel — try again');

  String get pendingPaymentCopy =>
      _t('订单已创建，请在 30 分钟内完成支付', 'Order created — pay within 30 minutes');

  String get paidCopy => _t(
    '支付已完成，权益与毛球已按订单内容到账',
    'Paid — your benefits and Furballs are credited',
  );

  String get paymentFailedCopy => _t(
    '支付未成功，如已扣款请联系客服核实',
    'Payment failed — contact support if you were charged',
  );

  String get processingCopy =>
      _t('支付结果确认中，请稍后刷新', 'Confirming payment — refresh in a moment');

  String get refundingCopy =>
      _t('退款申请处理中，结果会同步到这里', 'Refund in progress — the result appears here');

  String get refundedCopy => _t('订单已全额退款', 'Order fully refunded');

  String get expiredCopy => _t(
    '订单超过支付时限未支付已失效，如需购买请重新下单',
    'This order expired unpaid — place a new one to buy',
  );

  String get canceledCopy => _t(
    '订单已取消，不会继续扣款；需要时请重新下单',
    'Canceled — you will not be charged. Place a new order if needed',
  );

  String get unknownStateCopy =>
      _t('订单状态未知，请稍后刷新', 'Order status unknown — refresh in a moment');

  String get memberLabel => _t('会员', 'Member');

  String get monthCardLabel => _t('月卡', 'Monthly');

  String get quarterCardLabel => _t('季卡', 'Quarterly');

  String get yearCardLabel => _t('年卡', 'Yearly');

  String get wechatPayLabel => _t('微信支付', 'WeChat Pay');

  String get alipayLabel => _t('支付宝', 'Alipay');

  /// 毛球支付的展示名。
  String get furballPayLabel => _t('毛球支付', 'Furballs');

  /// iOS「增购毛球」页脚的 App Store 内购按钮文案（与同排「微信支付 / 支付宝」同一命名口径）。
  ///
  /// 用词依据（2026-10-12 查证）：
  /// * 这条链路是 **App Store 内购（In-App Purchase / StoreKit）**，不是 Apple Pay（钱包刷卡）——
  ///   Apple 开发者中文站把 In-App Purchase 译作「[App 内购买项目](https://developer.apple.com/cn/in-app-purchase/)」；
  /// * 「苹果支付」并非 Apple 官方中文名：Apple Pay 在中国大陆的官方物料一直直接写 “Apple Pay”
  ///   （苹果多年未给它起官方中文名，见 <https://www.zhihu.com/question/40529983>）；
  /// * 本工程既有的统一中文口径就是「App Store 支付」（如 [planAppStoreUnsupportedToast] /
  ///   [tierAppStoreUnsupportedToast]），且 `payment_messages.dart` 已注明「微信支付 / 支付宝 /
  ///   App Store」属**品牌名**、不逐字直译。
  ///
  /// 此前该按钮直接复用硬编码英文 `OrdersMessageCatalog.appleSubscriptionLabel`（`Subscribe`），
  /// 中文界面下也显示英文（用户口径 2026-10-12）。
  String get applePayLabel => _t('App Store 支付', 'Subscribe');

  String get deviceCloudPackageLabel => _t('设备云服务套餐', 'Device cloud package');

  String get careOrderLabel => _t('护理预约', 'Care booking');

  String get careMerchantLabel => _t('门店', 'Store');

  String get careScheduledLabel => _t('预约时间', 'Appointment');

  String get topUpPointsOrderLabel => _t('增购毛球', 'Buy Furballs');

  String get orderLabel => _t('订单', 'Order');

  /// 会员套餐的每月毛球后缀（已按语言格式化好的数量）。
  String monthlyPointsSuffix(String points) =>
      _t(' · 每月到账 $points 毛球', ' · $points Furballs monthly');

  /// 会员套餐的每月毛球**独立成句**（已按语言格式化好的数量）。
  ///
  /// 与 [monthlyPointsSuffix] 同一件事的两种排布：订单卡的商品名里已经写了周期
  /// （「会员 · 月卡」），副标题再带一遍周期就是重复信息，所以卡片这一行只留
  /// 「每月到账 N 毛球」这句独有的内容。
  String monthlyPointsLabel(String points) =>
      _t('每月到账 $points 毛球', '$points Furballs monthly');

  /// 毛球数量（已按语言格式化好的数量）。
  String pointsAmountLabel(String points) =>
      _t('$points 毛球', '$points Furballs');

  /// 当前语言是否为英文；给 `formatProfilePoints` 这类纯函数传口径用。
  bool get isEnglish => _en;

  // ---------- 账号与安全（重置密码 / 注销） ----------

  String get securityVerifyPhoneTitle => _t('验证当前手机号', 'Verify your phone');

  String get securitySetPasswordTitle => _t('设置新密码', 'Set a new password');

  String get securitySetPasswordCopy =>
      _t('设置后请使用新密码登录账号', 'Use the new password to sign in afterwards');

  String securityCodeSentTo(String phone) =>
      _t('验证码将发送至 $phone', 'We will text a code to $phone');

  String get securityCodeHint => _t('短信验证码', 'SMS code');

  String get securitySendingCode => _t('发送中…', 'Sending…');

  String securityResendIn(int seconds) =>
      _t('${seconds}s 后重发', 'Resend in ${seconds}s');

  String get securityGetCode => _t('获取验证码', 'Get code');

  String get securityNewPasswordHint => _t('新密码', 'New password');

  String get securityConfirmPasswordHint => _t('确认新密码', 'Confirm password');

  String get securityResetSucceeded => _t('重置成功', 'Password reset');

  /// 改密码成功后的告知弹窗标题（确认后回登录页）。
  String get securityPasswordChangedTitle => _t('密码已修改', 'Password changed');

  /// 改密码成功后的告知弹窗正文（按钮文案复用 `AuthMessageCatalog.reloginLabel`）。
  String get securityPasswordChangedBody =>
      _t('请使用新密码重新登录', 'Sign in again with your new password');

  String get securityResetting => _t('正在重置…', 'Resetting…');

  String get securityFinishReset => _t('完成重置', 'Finish reset');

  String get securityNextStep => _t('下一步', 'Next');

  /// 重置密码第一步：验证码为空 / 位数不对时点「下一步」的 toast
  /// （2026-11-19 用户口径：「点击要有 toast 提示如果没有输入验证码」）。
  String get securityEnterCodeFirst =>
      _t('请先输入 6 位验证码', 'Enter the 6-digit code first');

  String get securityStepVerifyPhone => _t('验证手机号', 'Verify phone');

  String get deactivationNoticeTitle => _t('注销账号后', 'After account deletion');

  String get deactivationNoticeBody => _t(
    '• 宠物档案与成长记录将被清除\n• 所有用户数据将被清除且无法恢复\n• 会员权益与毛球余额将失效',
    '• Pet profiles and growth records will be erased\n• All your data will be erased and cannot be recovered\n• Membership benefits and Furball balance will expire',
  );

  // ---------- 建档 / 扫码加宠流程 ----------

  /// 建档表单里预填的宠物名（用户可直接改）。
  String get defaultPetName => _t('毛球', 'Furball');

  String get photoScanTitle => _t('拍照识别宠物', 'Scan with photo');

  String get photoCaptureHint =>
      _t('请拍摄宠物完整身体', 'Take a full-body photo of your pet');

  String get retakePhotoLabel => _t('重新拍摄', 'Retake');

  String get usePhotoLabel => _t('使用这张照片', 'Use photo');

  String get recognizingTitle => _t('煤球正在识别', 'Meiqiu is scanning');

  String get recognizingCopy => _t('正在识别宠物信息', 'Reading your pet info');

  String get createPetProfileTitle => _t('创建宠物档案', 'Create pet profile');

  /// 页脚那颗主按钮的文案：用户口径 2026-11-05「底部按钮文字改成 保存就行了」
  /// （与 `FirstUseMessageCatalog.savePetProfile` 同口径的短词，页面标题已经讲了
  /// 「创建宠物档案」）。
  String get savePetProfileLabel => _t('保存', 'Save');

  /// ⚠ 现网**没有界面再用它**（用户口径 2026-11-05：「创建宠物档案页面的
  /// 『物种和品种』的文字不要」）：建档立绘卡的身份块不再渲染这行小标题，本 getter
  /// 保留给可能的历史引用，界面侧不再消费。
  String get identityLabel => _t('物种与品种', 'Species & breed');

  String get identityBadge => _t('头像识别', 'From photo');

  /// 「基础资料」卡标题右侧那枚宠物头像的读屏语义（用户口径 2026-11-06：头像从
  /// 立绘卡挪进基础资料卡）。与 `FirstUseMessageCatalog.petIdentityPhotoSemantic`
  /// 同一句，两条建档流程读出来是同一样东西。
  String get petPhotoAvatarSemantic => _t('已识别的宠物头像', 'Recognized pet photo');

  String get basicInfoTitle => _t('基础资料', 'Basic info');

  String get petNameLabel => _t('宠物昵称', 'Pet name');

  /// 昵称超过上限（12 字）时的提示：与 `FirstUseMessageCatalog.petNameTooLong`
  /// 同一句，四处宠物昵称输入框口径一致。
  String get petNameTooLong =>
      _t('宠物名称过长，请重新填写', 'That pet name is too long. Enter a new one');

  /// 昵称命中内容安全词库时的提示：与
  /// `FirstUseMessageCatalog.petNameSensitive` 同一句；命中即拦住创建 / 保存。
  String get petNameSensitive => _t(
    '宠物昵称包含敏感词，请重新填写',
    'That pet name contains blocked words. Enter a new one',
  );

  /// 昵称**去首尾空白后为空**时的提示。
  ///
  /// 「宠物设置」与「我的-宠物详情」两处保存前自己拦，文案与建档页
  /// `FirstUseMessageCatalog.requiredPetName` 同一句：这个字段确实没填，
  /// 不该把服务端的 `USER_REQUEST_FIELD_INVALID` 落到通用提示
  /// （「请求参数异常，请稍后重试」——用户根本不知道要改哪里）。
  String get petNameRequired => _t('请填写宠物昵称', 'Enter a pet name');

  String get ageLabel => _t('年龄', 'Age');

  String get scanSharedPetTitle => _t('扫描分享宠物', 'Scan shared pet');

  String get scanFrameHint =>
      _t('将分享二维码放入框内', 'Put the share QR code in the frame');

  String get scanFrameCopy =>
      _t('识别成功后会显示宠物的信息', 'The pet info appears once scanned');

  // ---------- 增购毛球 ----------

  String get currentFurballsLabel => _t('当前毛球', 'Current Furballs');

  String get creditedImmediately =>
      _t('购买成功后立即到账', 'Credited right after payment');

  /// 增购档位卡副文案（与余额卡的「购买成功后立即到账」不是同一句）。
  String get topUpOptionCopy => _t('支付成功后立即到账', 'Credited right after payment');

  String get topUpPointsTitle => _t('毛球补充', 'Furball top-up');

  String topUpSemantic(String points) =>
      _t('增购$points毛球', 'Buy $points Furballs');

  // 2026-11-23 用户口径（逐字）：「底部的支付模块就显示套餐名称：多少毛球 下面是金额，
  // 不要显示增购多少毛球」——原 `topUpSummaryLabel`（「增购 X 毛球」）已无引用，删除；
  // 页脚首行改用档位卡同一句 `pointsAmountLabel`（「X 毛球」）。

  String get noTopUpOptionsLabel => _t('暂无增购套餐', 'No top-up options');

  String get recommendedBadge => _t('推荐', 'Popular');

  String get paymentAmountLabel => _t('支付金额', 'Amount');

  String get creditedPointsLabel => _t('到账毛球', 'Furballs');

  String get topUpContentLabel => _t('增购内容', 'Top-up');

  String get arrivalTimeLabel => _t('到账时间', 'Credited at');

  // ---------- 支付提示 / 结果 ----------

  String get paymentResultTimeoutToast =>
      _t('未等到支付结果，可再次点击「去支付」', 'No payment result yet — tap “Pay now” again');

  String get completeSubscriptionInAppStore =>
      _t('请在 App Store 内完成订阅', 'Complete the subscription in the App Store');

  String get paymentInProgressToast =>
      _t('正在处理上一笔支付，请稍候', 'Finishing the previous payment — one moment');

  String get orderOnlinePaymentUnsupportedToast =>
      _t('该订单暂不支持在线支付', 'This order cannot be paid online');

  String get paymentParamsFailedToast =>
      _t('支付参数生成失败，请稍后重试', 'Could not start the payment — try again later');

  String get orderAlreadyPaidToast =>
      _t('该订单已支付', 'This order is already paid');

  String get orderExpiredToast =>
      _t('订单已过期，如需购买请重新下单', 'This order expired — place a new one to buy');

  String get devicePaymentUnsupportedToast => _t(
    '当前设备暂不支持该支付方式',
    'This payment method is not supported on this device',
  );

  String petProfileCreatedToast(String name) =>
      _t('已创建$name的宠物档案', 'Created a profile for $name');

  String get petProfileSavedToast => _t('宠物档案已保存', 'Pet profile saved');

  String get gotItLabel => _t('知道了', 'Got it');

  // ---------- 增购 / 订单结果 ----------

  String get topUpSucceededTitle => _t('增购成功', 'Top-up complete');

  /// 「$points 毛球已到账，当前余额 」——句尾留一个空格给后面的余额富文本。
  String pointsCreditedPrefix(String points) =>
      _t('$points 毛球已到账，当前余额 ', '$points Furballs credited · balance ');

  String get pointsAutoCreditCopy =>
      _t('支付结果确认后，毛球将自动到账', 'Furballs arrive once the payment is confirmed');

  String get confirmOrderLabel => _t('确认订单', 'Confirm order');

  String get doneLabel => _t('完成', 'Done');

  String confirmPaymentLabel(String price) => _t('确认支付 $price', 'Pay $price');

  // ---------- 退出 / 注销 ----------

  // 2026-10-26 用户口径：「退出登录弹窗里面的标题文案不对，应该是确认退出登录？然后小文案
  // 说明的也不对」——标题由「确认退出账号？」改为「确认退出登录？」；说明改成讲清
  // 「要做的事（重新登录）+ 不受影响的东西（档案与设备数据）」，不再用「返回登录状态」
  // 这种后台视角的措辞。行文案同步从「退出账号」收到「退出登录」，全链路一个说法。
  String get logoutConfirmTitle => _t('确认退出登录？', 'Sign out?');

  // 2026-10-26 用户口径：「小文案对了，但是字数有点太多了」——压到一句 23 字：
  // 只留「需重新登录」+「档案与设备数据仍保留」，去掉「才能继续使用」这层解释。
  String get logoutConfirmCopy => _t(
    '退出后需重新登录，宠物档案与设备数据仍会保留。',
    'You will need to sign in again; pet profiles and device data stay.',
  );

  String get confirmLogoutLabel => _t('确认退出', 'Sign out');

  String get loggedOutToast => _t('已退出登录', 'Signed out');

  /// 注销（申请注销账号）成功、被带回登录 / 注册欢迎页时的完成提示。
  ///
  /// 2026-11-10 用户口径（逐字）：「注销成功，退出登录注册欢迎页的时候，应该要有
  /// 页面中间的 toast 提示呀。提示：注销成功」——退出登录原本已有 [loggedOutToast]，
  /// 注销走同一条回欢迎页的跳转却没有提示，这里补一条与之一致的居中 toast。
  String get deactivatedToast => _t('注销成功', 'Account deleted');

  String get logoutRowLabel => _t('退出登录', 'Sign out');

  String get deactivationRowLabel => _t('注销账号', 'Delete account');

  String get deactivationApplyLabel => _t('申请注销账号', 'Request account deletion');

  String get deactivationConfirmTitle => _t('确认申请注销？', 'Delete your account?');

  String get deactivationConfirmCopy => _t(
    '提交后将进入账号注销流程，请再次确认这是你的真实意愿。',
    'This starts account deletion — please confirm this is what you want.',
  );

  String get confirmDeactivationLabel => _t('确认注销', 'Delete account');

  String get deactivationNoticeHeadline => _t('注销前请确认', 'Before you delete');

  String get deactivationAcknowledgeLabel =>
      _t('我已阅读并知晓注销账号的影响', 'I understand what account deletion means');

  /// 未勾选上面那条须知就点「申请注销账号」时的中间 toast 文案
  /// （2026-11-19 用户口径：按钮保持红色，未勾选点击只给提示）。
  String get deactivationAgreementRequiredToast =>
      _t('请先勾选下方的注销须知', 'Check the acknowledgment box first');

  String get deactivationIrreversibleCopy => _t(
    '注销完成后，当前账号将无法继续登录，相关内容也无法恢复。',
    'Once deleted you cannot sign in again and your content cannot be recovered.',
  );

  // ---------- 账户设置 / 账号与安全 ----------

  String get personalCenterTitle => _t('个人中心', 'Profile');

  String get defaultUserName => _t('用户', 'User');

  String personalCenterEntrySemantic(String name) =>
      _t('个人中心，$name', 'Profile, $name');

  String get userIdLabel => _t('用户ID', 'User ID');

  String get birthdayLabel => _t('生日', 'Birthday');

  String get emailLabel => _t('邮箱', 'Email');

  String get notSetLabel => _t('未设置', 'Not set');

  String get loginAccountHint => _t(
    '账户关联后可以直接通过绑定的账号进行快捷登录',
    'Link an account to sign in quickly with it',
  );

  String get userGenderMale => _t('男', 'Male');

  String get userGenderFemale => _t('女', 'Female');

  String get userGenderPrivate => _t('保密', 'Private');

  String get changeAvatarSemantic => _t('更换头像', 'Change avatar');

  String get avatarUpdatedToast => _t('头像已更新', 'Avatar updated');

  String get avatarUpdateFailedToast =>
      _t('头像更新失败，请重试', 'Could not update avatar. Try again.');

  String get editEmailTitle => _t('设置邮箱', 'Set email');

  String get emailHint => _t('请输入邮箱地址', 'Enter your email address');

  String get emailInvalidToast =>
      _t('请输入正确的邮箱地址', 'Enter a valid email address');

  String get emailSavedToast => _t('邮箱已更新', 'Email updated');

  String get notificationsTitle => _t('消息通知', 'Notifications');

  String notificationsSemantic(bool hasUnread) => hasUnread
      ? _t('消息通知，有未读消息', 'Notifications, unread messages')
      : _t('消息通知', 'Notifications');

  String get systemNotificationLabel => _t('系统通知', 'System');

  String get securityReminderTitle => _t('账户安全提醒', 'Account security reminder');

  String get securityReminderBody => _t(
    '请妥善保管登录信息，不要向他人透露验证码。',
    'Keep your sign-in details safe and never share verification codes.',
  );

  String get noMoreNotifications => _t('暂无更多消息', 'No more notifications');

  String get accountSecurityLabel => _t('账号与安全', 'Account & security');

  String get phonePasswordDetail => _t('手机号与密码', 'Phone & password');

  /// 「注销账号」行的副标题。
  String get deactivationRowHint =>
      _t('永久删除账号与数据', 'Delete your account and data');

  /// 「账号与安全」页的手机号行标签（比表单里的「手机号码」更短）。
  String get phoneShortLabel => _t('手机号', 'Phone');

  /// 手机号行的用途说明。
  String get phoneUsageHint => _t('用于登录与找回密码', 'For sign-in and recovery');

  String get changePasswordLabel => _t('修改密码', 'Change password');

  /// 修改密码行的建议说明。
  String get passwordSuggestion => _t('建议定期更换', 'Update it regularly');

  String get passwordSetDetail => _t('已设置', 'Set');

  String get resetPasswordTitle => _t('重置密码', 'Reset password');

  // ---------- 收货地址（页面壳） ----------

  String get shippingAddressTitle => _t('收货地址', 'Shipping address');

  String get addAddressAction => _t('新增', 'Add');

  String get editAddressTitle => _t('编辑收货地址', 'Edit shipping address');

  String get saveAddressLabel => _t('保存地址', 'Save address');

  String get addressSavedToast => _t('地址已保存', 'Address saved');

  String get defaultAddressSetToast => _t('已设为默认地址', 'Set as default address');

  String get deleteAddressTitle => _t('删除收货地址', 'Delete address');

  String deleteAddressCopy(String name) => _t(
    '删除后无法恢复，确认删除「$name」的地址吗？',
    'This cannot be undone. Delete the address for “$name”?',
  );

  String get addressDeletedToast => _t('地址已删除', 'Address deleted');

  // ---------- 订单列表 / 宠物列表 / 帮助 ----------

  String get myOrdersTitle => _t('我的订单', 'My orders');

  String get orderFilterAll => _t('全部', 'All');

  String get ordersEmptyTitle => _t('这里还没有订单', 'No orders yet');

  String get orderDetailTitle => _t('订单详情', 'Order details');

  String get myPetsTitle => _t('我的宠物', 'My pets');

  String get addPetAction => _t('新增宠物', 'Add pet');

  String petDetailTitle(String name) => _t('$name详情', '$name details');

  /// 宠物详情页右上角「删除宠物」图标的无障碍语义。
  String deletePetSemantic(String name) => _t('删除宠物$name', 'Delete pet $name');

  /// 删除自有宠物的二次确认标题。
  String get deletePetDialogTitle => _t('删除宠物？', 'Delete pet?');

  /// 删除自有宠物的二次确认正文：必须带宠物名，并明确数据会被清除且不可恢复。
  String deletePetDialogBody(String name) => _t(
    '删除「$name」后，会一并删除它的档案、日历和提醒；照片、护理/日记等数据也会被清除，且不可恢复。',
    'Deleting "$name" also removes its archive, care calendar and reminders, '
        'along with its photos, care records and diary. This cannot be undone.',
  );

  /// 删除自有宠物的确认按钮（destructive）。
  String get deletePetDialogConfirm => _t('删除', 'Delete');

  /// 删除成功 / 404 按已删除处理后的 toast。
  String get petDeletedToast => _t('已删除', 'Deleted');

  /// 删除失败（非 404）的 toast；保留当前页，允许再次操作。
  String get petDeleteFailedToast =>
      _t('删除失败，请稍后重试', 'Could not delete this pet. Please try again.');

  /// 「我的宠物」列表为空（删掉最后一只）时的空态标题。
  String get petsEmptyTitle => _t('还没有宠物', 'No pets yet');

  /// 「我的宠物」列表为空时的操作提示（入口仍是右上角「新增宠物」）。
  String get petsEmptyHint =>
      _t('点击右上角「新增宠物」创建一只', 'Tap "Add pet" to create one');

  String get helpFeedbackTitle => _t('帮助与反馈', 'Help & feedback');

  // 2026-11-19 用户口径（逐字）：「顶部毛小球下面的文案太小了，大一些，最好简洁一些」
  // ——原句「遇到问题时，毛小球和照护团队都会在这里陪你解决。」23 字压成 18 字，
  // 字号在帮助页那边同步从 micro 提到 label。
  String get helpFeedbackCopy =>
      _t('遇到问题？煤球和照护团队都在这里。', 'Stuck? Meiqiu and the care team are here.');

  String get contactUsLabel => _t('联系我们', 'Contact us');

  /// 帮助与反馈页「联系方式」标题（2026-11-19 用户口径：「讲底部的联系我们改为
  /// 联系方式」，该页标题单独用这一条，其它入口仍用 [contactUsLabel]）。
  String get contactMethodLabel => _t('联系方式', 'Contact information');

  /// 帮助与反馈页「联系方式」下方窄输入框的提示（2026-11-19 用户口径：
  /// 「联系方式的输入框就是一个高度窄的输入框，输入框里面的提示文案要改一下」）。
  String get contactMethodHint => _t('请输入手机号或邮箱', 'Phone or email');

  String get submitFeedbackLabel => _t('提交反馈', 'Send feedback');

  String get feedbackHint =>
      _t('告诉我们你遇到的问题或建议', 'Tell us what happened or what you need');

  String get userAgreementTitle => _t('用户协议', 'Terms of Service');

  String get privacyPolicyTitle => _t('隐私政策', 'Privacy Policy');

  String get reloadLabel => _t('重新加载', 'Reload');

  String get selectTopUpPlanTitle => _t('选择增购套餐', 'Choose a top-up plan');

  String get plansLoadingLabel => _t('套餐加载中…', 'Loading plans…');

  // ---------- 毛球数量 ----------

  /// 账本 / 订单里「毛球」的单位名。
  String get furballUnit => _t('毛球', 'Furballs');
}
