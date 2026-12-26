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
  /// 服务端值，弹层点确定即调用 `POST /furball_home/users/pets/{petId}/weight` 保存，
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

  String get createPetCopy =>
      _t('拍照识别并建立新的宠物档案', 'Snap a photo to build a new profile');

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
      _t('南京逐时科技有限公司', 'Nanjing Zhushi Technology Co., Ltd.');

  // ---------- 我的页头部 / 任务入口 ----------

  String get accountSettingsSemantic => _t('账户设置', 'Account settings');

  String get shippingAddressSemantic => _t('收货地址', 'Shipping address');

  String get openMembershipSemantic => _t('打开会员中心', 'Open membership');

  String openMembershipTierSemantic(String tier) =>
      _t('打开会员中心，当前为$tier', 'Open membership · $tier');

  String get taskCenterTitle => _t('任务中心', 'Task center');

  String get dailyCareTasksLabel => _t('每日照护任务', 'Daily care tasks');

  String todayTasksProgress(int completed, int total) =>
      _t('今日任务 $completed/$total', 'Today $completed/$total');

  String get taskCenterEntryLabel => _t('任务中心 ›', 'Task center ›');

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

  // 会员订单的档位名**不再走「X会员」**（2026-10-27 用户口径：「里面的名称不应该显示
  // 什么什么会员呀，而是应该跟铲屎官中心里面的一样，显示青铜铲屎官、白银铲屎官等等」）：
  // 订单卡的商品名与图标都改用铲屎官中心的等级映射（`profileMembershipTierLabel` /
  // `profileMembershipTierBadgeAsset`），原先那套 `freeMemberLabel / goldMemberLabel /
  // platinumMemberLabel / diamondMemberLabel / premiumMemberLabel` 已随之删除。
  // 只有「未知档位」还留着下面这句通用兜底。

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
  /// （「白银铲屎官 · 月卡」，2026-10-27 起订单档位名直接用铲屎官中心的等级名），
  /// 副标题再带一遍周期就是重复信息，所以卡片这一行只留「每月到账 N 毛球」这句独有的内容。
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

  String get recognizingTitle => _t('毛小球正在识别', 'Maoqiu is scanning');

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

  String get agreeMembershipTitle =>
      _t('请先同意会员协议', 'Accept the membership terms first');

  String get topUpAgreementBody => _t(
    '增购毛球前，请阅读并同意《煤球宠物会员协议》。',
    'Please read and accept the Meiqiu Pet Membership Agreement before buying Furballs.',
  );

  String get agreeAndPayLabel => _t('同意并支付', 'Agree & pay');

  /// 开通会员前必须先同意的协议弹层正文。
  String get membershipAgreementBody => _t(
    '开通会员前，请阅读并同意《煤球宠物会员协议》。',
    'Please read and accept the Meiqiu Pet Membership Agreement before subscribing.',
  );

  String get paymentAmountLabel => _t('支付金额', 'Amount');

  String get creditedPointsLabel => _t('到账毛球', 'Furballs');

  String get topUpContentLabel => _t('增购内容', 'Top-up');

  String get arrivalTimeLabel => _t('到账时间', 'Credited at');

  // ---------- 会员（铲屎官）中心 ----------

  String get tierBronzeLabel => _t('青铜铲屎官', 'Bronze Pet Parent');

  String get tierSilverLabel => _t('白银铲屎官', 'Silver Pet Parent');

  String get tierGoldLabel => _t('黄金铲屎官', 'Gold Pet Parent');

  String get tierPlatinumLabel => _t('铂金铲屎官', 'Platinum Pet Parent');

  String get tierDiamondLabel => _t('钻石铲屎官', 'Diamond Pet Parent');

  String get tierSilverShortLabel => _t('白银', 'Silver');

  String get tierGoldShortLabel => _t('黄金', 'Gold');

  String get tierPlatinumShortLabel => _t('铂金', 'Platinum');

  String get tierDiamondShortLabel => _t('钻石', 'Diamond');

  /// 档位进度轴 / 徽章用的青铜短名（与上面四个短名同一口径）。
  String get tierBronzeShortLabel => _t('青铜', 'Bronze');

  /// 等级徽章下的状态行：免费档位（青铜）。
  String get tierLevelFreeLabel => _t('免费档位', 'Free tier');

  /// 等级徽章下的状态行：付费档位但当前未开通。
  ///
  /// ⚠ 2026-10-15 起**不再渲染**（用户口径：「不需要白银、黄金等下面有个尚未开通，
  /// 我都不需要这个文案」—— 铲屎官中心只在「正在看的就是当前生效的付费档」时才显示
  /// 状态行，内容是「有效期至 …」）；文案保留原值，避免动到共享文案目录里既有的
  /// 取值口径。
  String get tierLevelUnownedLabel => _t('尚未开通', 'Not subscribed');

  /// 档位进度轴的无障碍说明（轴上只画点与短名，读屏要有完整语义）。
  String tierProgressSemantic(String tier) =>
      _t('我的等级进度：$tier', 'My tier progress: $tier');

  /// 权益卡标题：`黄金铲屎官 · 4项权益`。
  String tierBenefitsTitle(String tier, int count) =>
      _t('$tier · $count项权益', '$tier · $count benefits');

  /// 权益图标右上角的小标签（参考图里的「专属」胶囊）。
  ///
  /// ⚠ 2026-10-16 起**页面里不再渲染**（用户口径：「删除铲屎官中心所有权益右上角的
  /// 专属」）；文案保留原值，避免动到共享文案目录里既有的取值口径。
  String get exclusiveBenefitTagLabel => _t('专属', 'Exclusive');

  /// 权益卡底部提示（下一个档位未知 / 无更多权益时的降级文案）。
  String tierUpgradeHint(String tier) =>
      _t('提升至 $tier 享更多专属权益', 'Upgrade to $tier for more benefits');

  /// 权益卡底部提示（参考图口径：带上下一档的一项具体权益）。
  String tierUpgradeHintWithBenefit(String tier, String benefit) =>
      _t('提升至 $tier 享「$benefit」专属权益', 'Upgrade to $tier for "$benefit"');

  /// 已在最高档位时，权益卡底部提示。
  String get tierTopLevelHint => _t('已是最高等级', 'Highest tier reached');

  String tierCurrentSemantic(String tier) =>
      _t('$tier，当前等级', '$tier · current tier');

  String tierBenefitsSemantic(String tier) =>
      _t('查看$tier权益', 'View $tier benefits');

  String get myFurballsLabel => _t('我的毛球', 'My Furballs');

  String get furballDetailsSemantic => _t('查看我的毛球明细', 'View Furball details');

  /// 「我的」页「铲屎官中心」入口下面那一行「我的毛球」入口的文案（进毛球明细）。
  ///
  /// 2026-11-19 用户口径（逐字）：「改为在我的页面的铲屎官中心的入口下面显示一个我的毛球的
  /// 入口，点击进入的就是毛球明细，然后标题改为我的毛球」。
  String get myFurballEntryLabel => _t('我的毛球', 'My Furballs');

  String get validUntilLabel => _t('有效期至', 'Valid until');

  String validUntilValue(String date) => _t('有效期至 $date', 'Valid until $date');

  String get currentPlanLabel => _t('当前会员', 'Current plan');

  String get activeLabel => _t('已生效', 'Active');

  String get membershipLifetimeLabel =>
      _t('会员有效期 · 终身', 'Membership · Lifetime');

  String get membershipUnknownLabel => _t('会员有效期 · --', 'Membership · --');

  String get manageMembershipLabel => _t('管理会员  ›', 'Manage membership ›');

  String get viewDetailsLabel => _t('查看明细', 'Details');

  String get topUpEntryLabel => _t('＋ 增购毛球', '＋ Buy Furballs');

  String get buyFurballsLabel => _t('购买毛球', 'Buy Furballs');

  String get activityFurballsLabel => _t('活动毛球', 'Activity Furballs');

  String get benefitFurballAllowance => _t('毛球补给', 'Furball allowance');

  String get benefitCloudPlaybackDiscount =>
      _t('云回看折扣', 'Cloud playback discount');

  String get benefitDeviceAiDiscount => _t('设备AI折扣', 'Device AI discount');

  String get benefitMallDiscount => _t('权益折扣', 'Benefit discount');

  /// 每月毛球（数量已按语言格式化）。
  String furballsPerMonth(String points) =>
      _t('$points 毛球/月', '$points Furballs/mo');

  /// 云回看天数（权益格子里的一行）。
  String cloudPlaybackDaysLabel(int days) =>
      _t('$days 天云回看', '$days-day playback');

  String benefitHelpSemantic(String label) => _t('查看$label说明', 'About $label');

  String get membershipSubscribeLabel => _t('立即开通', 'Subscribe');

  String get membershipUpgradeLabel => _t('升级', 'Upgrade');

  /// 购买意向（首次开通）——与页脚按钮的「立即开通」不是同一句，不要合并。
  String get membershipOpenIntentLabel => _t('首次开通', 'Subscribe');

  /// 购买意向（升级）——与页脚按钮的「升级」不是同一句，不要合并。
  String get membershipUpgradeIntentLabel => _t('立即升级', 'Upgrade now');

  /// 购买意向（排期购买）。
  String get membershipNextIntentLabel => _t('购买排期套餐', 'Buy queued plan');

  String get membershipQueueLabel => _t('排期开通', 'Queue');

  String get restorePurchasesLabel => _t('恢复购买', 'Restore purchases');

  /// 选择套餐页的标题。
  ///
  /// 2026-11-23 用户口径（逐字）：「标题要改一下，就是选择套餐」——原来是
  /// 「选择<档位名>套餐」（如「选择黄金铲屎官套餐」），现在固定成四个字。
  String get choosePlanTitle => _t('选择套餐', 'Choose a plan');

  /// 周期月数（1 / 3 / 12）。
  String cycleMonthsLabel(int months) => _t(
    months == 1 ? '1 个月' : '$months 个月',
    months == 1 ? '1 month' : '$months months',
  );

  /// 周期短标签（月 / 季 / 年）。
  String get cycleMonthShortLabel => _t('月', 'Mo');

  String get cycleQuarterShortLabel => _t('季', 'Qtr');

  String get cycleYearShortLabel => _t('年', 'Yr');

  String chooseCycleSemantic(String cycle) => _t('选择$cycle', 'Choose $cycle');

  /// 单价（如「5000 毛球/月」）。
  String pointsPerCycle(String points, String cycle) =>
      _t('$points 毛球/$cycle', '$points Furballs/$cycle');

  String get amountDueLabel => _t('应付金额', 'Total');

  // ---------- 会员协议 ----------
  //
  // 2026-11-23 起正文只维护**线上 H5**：`docs/服务协议/煤球宠物会员协议.md`
  // → `deliverables/legal/membership-agreement.html`
  // → `https://maoqiu.zhushiai.com/xieyi/membership-agreement.html`。
  // App 内只保留协议名（H5 页顶栏标题），原先内置的「更新日期 + 八节正文」文案
  // 与整页渲染（`ProfileMembershipTermsPage`）一并下线。

  String get membershipTermsTitle =>
      _t('煤球宠物会员协议', 'Meiqiu Pet Membership Agreement');

  // ---------- 会员套餐与支付结果 ----------

  String selectedPlanLabel(String planName) =>
      _t('已选 $planName', '$planName selected');

  String get planFieldLabel => _t('套餐', 'Plan');

  String get planCycleFieldLabel => _t('套餐周期', 'Billing cycle');

  String get effectiveImmediatelyLabel => _t('立即生效', 'Starts now');

  String get effectiveAtFieldLabel => _t('生效时间', 'Starts');

  String get queueOrderFieldLabel => _t('排期顺序', 'Queue');

  String queueOrderValue(int position, String time) =>
      _t('第 $position 个 · $time生效', '#$position · starts $time');

  String get planValidityFieldLabel => _t('套餐有效期', 'Valid until');

  String get paymentResultTitle => _t('支付结果', 'Payment result');

  String queuedPlanNotice(String planName, int position) => _t(
    '$planName已排为第 $position 个待生效套餐',
    '$planName is queued as plan #$position',
  );

  String planActivatedNotice(String planName) =>
      _t('$planName权益已经同步生效', '$planName is now active');

  String get backToMembershipLabel => _t('返回会员中心', 'Back to membership');

  String get refreshResultLabel => _t('刷新结果', 'Refresh');

  String get refreshingResultLabel => _t('正在刷新结果', 'Refreshing');

  String get paymentConfirmingTitle => _t('支付结果确认中', 'Confirming payment');

  String get paymentPendingBenefitsCopy => _t(
    '支付结果确认后，会员权益将自动生效',
    'Your benefits activate once the payment is confirmed',
  );

  /// 待确认轮询跑满上限（约 1 分钟）仍未认领到排期时的标题：页面不再转圈，
  /// 换成明确的「没等到」状态并保留刷新/返回出口（2026-11-11）。
  String get paymentTimeoutTitle => _t('未等到支付结果', 'No payment result yet');

  String get paymentTimeoutCopy => _t(
    '如果你已经完成支付，权益会在支付确认后自动生效。可以点「刷新结果」再查一次，或先返回会员中心查看。',
    'If you have paid, benefits activate once the payment is confirmed. Tap “Refresh” to check again, or go back to the membership center.',
  );

  String get managementTitle => _t('管理', 'Manage');

  String get queuedPlansTitle => _t('待生效套餐', 'Queued plans');

  String countUnitLabel(int count) => _t('$count 个', '$count');

  String get noQueuedPlansLabel => _t('暂无待生效套餐', 'No queued plans');

  String get highestTierHint => _t(
    '当前已是最高等级，暂时没有需要管理的套餐排期',
    'You are on the highest tier — no plans to manage',
  );

  String get recommendedPlanTitle => _t('推荐套餐', 'Recommended plan');

  String get freePlanIntro => _t(
    '从日常毛球补给、云回看到设备基础能力，先把常用照护权益准备齐全。',
    'Daily Furballs, cloud playback and core device features — the essentials first.',
  );

  String daysLabel(int days) => _t('$days 天', '$days days');

  String get perkFurballsPerMonth => _t('毛球/月', 'Furballs/mo');

  String get perkCloudPlayback => _t('云回看', 'Cloud playback');

  String get perkDeviceFeatures => _t('设备能力', 'Device features');

  String get deviceAiLabel => _t('设备 AI', 'Device AI');

  String get subscriptionsFromMonthLabel =>
      _t('月卡起 · 单次购买', 'From monthly · one-time');

  String get viewPlansLabel => _t('查看套餐', 'View plans');

  String get singlePurchaseLabel => _t('单次购买', 'One-time purchase');

  String get scheduleRecommendationTitle => _t('排期推荐', 'Queue suggestion');

  String get effectiveAfterCurrentPlanLabel =>
      _t('前序套餐结束后生效', 'Starts after your current plan ends');

  String schedulePurchaseLabel(String planName) =>
      _t('排期开通$planName', 'Queue $planName');

  String get upgradeAfterCurrentCopy => _t(
    '提前购买更高等级套餐，系统会按支付顺序依次生效。',
    'Buy a higher tier early — plans start in the order you pay.',
  );

  String currentPlanTag(String planName) =>
      _t('当前 · $planName', 'Now · $planName');

  String scheduledPlanTag(String planName) =>
      _t('排期后 · $planName', 'After · $planName');

  String cycleScheduleLabel(String cycle) =>
      _t('$cycle · 排期开通', '$cycle · queued');

  String get effectiveAfterPlanEndLabel =>
      _t('当前套餐到期后生效', 'Starts when your plan ends');

  String get effectiveAfterQueuedPlanLabel =>
      _t('上一排期套餐到期后生效', 'Starts after the previous queued plan');

  String positionLabel(int position) => _t('第 $position 位', '#$position');

  String get tierTaglineGold => _t('轻松开启毛球的日常照护', 'Everyday care, made easy');

  String get tierTaglinePlatinum =>
      _t('更完整的设备照护能力', 'More complete device care');

  String get tierTaglineDiamond =>
      _t('为毛球留住更多陪伴片段', 'Keep more moments together');

  String get tierTaglineDefault => _t('给毛球更长期的安心陪伴', 'Long-term peace of mind');

  String get furballsPerMonthEmpty => _t('-- 毛球/月', '-- Furballs/mo');

  String get activeNowLabel => _t('当前生效', 'Active now');

  String get activateCloudPlaybackLabel =>
      _t('激活云回看能力', 'Activate cloud playback');

  String get activateDeviceAiLabel => _t('激活设备 AI 能力', 'Activate device AI');

  String get benefitColumnLabel => _t('权益', 'Benefit');

  String get monthlyFurballsLabel => _t('每月毛球', 'Monthly Furballs');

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

  String get membershipUnavailableToast => _t(
    '会员套餐暂不可用，请稍后重试',
    'Membership plans are unavailable — try again later',
  );

  /// 会员目录已拿到、但当前档位一条在售套餐都没有（该档位未开售）。
  ///
  /// 与 [membershipUnavailableToast] 分开：那一句是「目录都没拉下来」时的兜底，
  /// 让用户「稍后重试」是合理的；这里重试多少次都买不到，能给的出路只有换档位
  /// （用户口径 2026-11-23：点「立即开通」只看到「会员套餐暂不可用」）。
  String get membershipTierUnavailableToast =>
      _t('该档位暂未开售，请选择其他档位', 'This tier is not on sale — choose another tier');

  String get planAppStoreUnsupportedToast =>
      _t('该套餐暂不支持 App Store 支付', 'This plan cannot be paid via the App Store');

  String get tierAppStoreUnsupportedToast =>
      _t('该档位暂不支持 App Store 支付', 'This tier cannot be paid via the App Store');

  String get restoringPurchasesToast => _t('正在恢复购买记录…', 'Restoring purchases…');

  String get restorePurchasesDoneToast => _t('恢复购买完成', 'Purchases restored');

  String petProfileCreatedToast(String name) =>
      _t('已创建$name的宠物档案', 'Created a profile for $name');

  String get petProfileSavedToast => _t('宠物档案已保存', 'Pet profile saved');

  String get gotItLabel => _t('知道了', 'Got it');

  String membershipQueuedToast(String planName) =>
      _t('$planName已加入套餐排期', '$planName added to your plan queue');

  String membershipActivatedToast(String planName) =>
      _t('$planName权益已生效', '$planName is now active');

  // ---------- 权益说明（会员中心弹层） ----------

  String get benefitDetailYarnTitle => _t('毛球补给', 'Furball allowance');

  String get benefitDetailYarnCopy => _t(
    '开通后每月按档位发放毛球，可用于设备能力、云回看和 App 增值服务。',
    'Monthly Furballs by tier, usable for device features, cloud playback and in-app services.',
  );

  String get benefitDetailCloudTitle => _t('云回看折扣', 'Cloud playback discount');

  String get benefitDetailCloudCopy => _t(
    '开通后可按会员档位保存设备录像，并享受对应的云回看权益折扣。',
    'Save device recordings by tier and get the matching cloud playback discount.',
  );

  String get benefitDetailAiTitle => _t('设备AI折扣', 'Device AI discount');

  String get benefitDetailAiCopy => _t(
    '开通后可使用对应档位的智能识别、健康提醒和设备联动能力，并享受权益折扣。',
    'Unlock the smart detection, health alerts and device automation of your tier — with a discount.',
  );

  String get benefitDetailMallTitle => _t('权益折扣', 'Benefit discount');

  String get benefitDetailMallCopy => _t(
    '开通后可在福利中心商城按对应会员档位享受权益折扣。',
    'Get your tier discount in the benefits store.',
  );

  String get benefitDetailDefaultTitle => _t('权益说明', 'Benefit info');

  String get benefitDetailDefaultCopy => _t(
    '该权益随会员档位提升逐步升级，档位越高权益越多。',
    'This benefit grows with your tier — the higher the tier, the more you get.',
  );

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
      _t('遇到问题？毛小球和照护团队都在这里。', 'Stuck? Maoqiu and the care team are here.');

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

  String get privacyPolicyTitle => _t('隐私协议', 'Privacy Policy');

  String get reloadLabel => _t('重新加载', 'Reload');

  String get membershipCenterTitle => _t('铲屎官中心', 'Membership center');

  String get selectTopUpPlanTitle => _t('选择增购套餐', 'Choose a top-up plan');

  String get plansLoadingLabel => _t('套餐加载中…', 'Loading plans…');

  // ---------- 毛球数量 ----------

  /// 账本 / 订单里「毛球」的单位名。
  String get furballUnit => _t('毛球', 'Furballs');
}
