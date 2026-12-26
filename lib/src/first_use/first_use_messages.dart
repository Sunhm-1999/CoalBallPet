import '../config/app_config.dart';
import '../data/pet_hair_color.dart';
import 'first_use_repository.dart';

final class FirstUseMessageCatalog {
  const FirstUseMessageCatalog(this.language);

  const FirstUseMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get savingPet => _english ? 'Saving…' : '正在保存…';

  /// 保存成功后在**保存按钮原地**亮一下的确认文案（用户口径 2026-12-03：
  /// 不要「保存完立刻跳到一个半成品首页」的过渡界面）。
  ///
  /// 与 [savingPet] 同一枚按钮、同一档字号：`正在保存… → 已保存` 是一次原地
  /// 状态切换，不新增弹层、不跨页；原来的「宠物档案已保存，欢迎来到毛球小屋」
  /// 跨页 toast 已下线（它会盖在首页宠物卡与「小屋」按钮上）。
  String get petSavedShort => _english ? 'Saved' : '已保存';
  String get petCreated => _english
      ? 'Pet profile created. You can add a device now'
      : '宠物档案已创建，现在可以添加设备了';
  String get sharedPetAdded =>
      _english ? 'The shared pet was added' : '分享宠物已添加';
  String get photoSelectionFailed => _english
      ? 'Unable to read the selected photo. Try another one'
      : '无法读取所选照片，请重新选择';

  // ---------------- 新用户建档 / 设备配网引导（first_use 工作包） ----------------
  //
  // 边界见 SPEC 第 1 节：`petType` / `petBreed`（`'狗狗' / '猫咪' / '萨摩耶'`…）
  // 是**落库值 + 接口入参 + 关键帧动画关键词**，任何语言下都不翻译；它们在界面上的
  // 展示名走 `data/pet_breed_catalog.dart` 的 `displayLabel(language)` /
  // `displayName(language)` / `petBreedDisplayName()`。这里只放**文案**。

  /// 默认宠物昵称：新建档时输入框的预填值（用户可改，不是落库值）。
  String get defaultPetName => _english ? 'Furball' : '毛球';

  /// 默认设备名：设备命名页输入框的预填值（用户可改）。
  String get defaultDeviceName => _english ? 'Furball Smart Feeder' : '毛球智能喂食器';

  /// 宠物年龄：`new_user_picker_widgets.petAgeText`。
  String petAge(int years, int months) =>
      _english ? '${years}y ${months}m' : '$years岁$months个月';

  /// 出生年月 + 年龄：建档页「出生日期」那一格的值。
  String petBirthMonth(int year, int month, String age) =>
      _english ? '${monthAbbr(month)} $year · $age' : '$year年$month月 · $age';

  /// 月份缩写（英文月份轮盘与出生年月用；越界原样返回）。
  String monthAbbr(int month) {
    const names = <String>[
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
    if (month < 1 || month > 12) return '$month';
    return names[month - 1];
  }

  // —— 建档流程：标题、字段与相机 ——
  String get createPetProfileTitle =>
      _english ? 'Create pet profile' : '创建宠物档案';
  String get petProfileTitle => _english ? 'Pet profile' : '宠物档案';

  // —— 添加宠物向导：类型 / 品种 / 庆祝页 ——
  String get petTypeSelectTitle => _english ? 'Choose pet type' : '选择您的宠物类型';
  String get petTypeSelectRequired =>
      _english ? 'Choose a pet type first' : '请先选择宠物类型';
  String get petTypeCatOptionLabel => _english ? 'Cat' : '猫猫';
  String get petTypeDogOptionLabel => _english ? 'Dog' : '狗狗';
  String get petBreedSelectRequired =>
      _english ? 'Choose a breed first' : '请先选择品种';
  String get nextStepAction => _english ? 'Next' : '下一步';
  String get photoRecognitionAction =>
      _english ? 'Identify with a photo' : '拍照识别';

  String get backToPetTypeSemantic =>
      _english ? 'Back to pet type selection' : '返回选择宠物类型';
  String get backToBreedSelectionSemantic =>
      _english ? 'Back to breed selection' : '返回选择品种';
  String get exitPetCreationSemantic =>
      _english ? 'Exit pet creation' : '退出创建宠物';

  String get petAvatarAction => _english ? 'Take / change photo' : '拍照 / 换头像';
  String get petAvatarUploadingHint =>
      _english ? 'Photo is uploading. Please wait' : '头像上传中，请稍候';
  String get petAvatarPhotoHint =>
      _english ? 'Take a pet avatar photo' : '请拍摄宠物头像';
  String get petAvatarPhotoSemantic => _english ? 'Pet avatar' : '宠物头像';

  String get petCelebrationGreeting =>
      _english ? "Hello owner, we've been waiting for you!" : '你好主人，终于等到你啦！';
  String petCelebrationWelcome(String name) =>
      _english ? '$name, welcome to CoalBall Pet' : '$name，欢迎来到煤球宠物';
  String get petCelebrationStart => _english ? 'Get started' : '开始体验';
  String get petCelebrationCreating => _english ? 'Creating…' : '正在创建…';
  String get petCelebrationCreated => _english ? 'All set!' : '创建好啦！';
  String get petCelebrationTakeHome => _english ? 'Take it home' : '带它回家';
  String get petCelebrationRetry => _english ? 'Try again' : '再试一次';

  /// 页脚那颗主按钮的文案。
  ///
  /// 用户口径 2026-11-05（附创建宠物档案页截图）：「底部按钮文字改成 保存就行了」——
  /// 由「保存宠物档案」收成「保存」（页面标题已经写着「创建宠物档案」，按钮再说一遍
  /// 那四个字是重复信息）。两个语言各取自己的短词。
  String get savePetProfile => _english ? 'Save' : '保存';
  String get basicInfoSection => _english ? 'Basic info' : '基础资料';
  String get petNameField => _english ? 'Pet name' : '宠物昵称';
  String get petGenderField => _english ? 'Gender' : '性别';
  String get petBirthDateField => _english ? 'Birth date' : '出生日期';

  // —— 体重（用户口径 2026-10-23）——
  //
  // 用户口径：「需要在创建宠物档案页面增加一个体重的选项，点击体重底部弹出弹窗里面是
  // 上下滑动选择体重」。2026-10-27 起体重是服务端字段：建档请求 `POST /furball_home/users/pets`
  // 新增可选 `weightKg`，选了就随建档一次提交（服务端落 `pet.weight_kg`），
  // 不再只做页面展示。
  String get petWeightField => _english ? 'Weight' : '体重';

  /// 还没选过体重时那一格的值（不是落库值，只用于展示）。
  String get petWeightUnset => _english ? 'Not set' : '未填写';

  /// 体重选择弹层的标题。
  String get petWeightPickerTitle => _english ? 'Select weight' : '选择体重';

  // —— 识别建议：年龄阶段 / 毛色（`photo_recognition` 响应字段）——
  //
  // 年龄阶段下发**中文文案**（`年幼` / `成年` / `无法判断`）；毛色是「机器码
  // `hairColorCode` + 后端解析好的中文文案 `hairColor`」两个字段。展示口径：
  // · 年龄阶段：用中文原文当 key 查本地化映射，**查不到就原样显示中文**；缺失
  //   （老版本服务端 / `null` / 空串）显示「未知」；
  // · 毛色：优先用 `hairColorCode` 查本地化表（`data/pet_hair_color.dart`），
  //   **查不到就回退服务端 `hairColor`**——服务端未来加颜色时不崩、不断言、不空白；
  //   缺失 / `99`（无法判断）时**没有毛色**：建档页「毛色」整行不显示（用户口径
  //   2026-10-19，毛色是不可手改的固定值，留空行没有意义），不再用「未知」占位。
  String get petAgeStageField => _english ? 'Age stage' : '年龄阶段';
  String get petHairColorField => _english ? 'Coat color' : '毛色';
  String get petAgeStagePickerTitle => _english ? 'Select age stage' : '选择年龄阶段';

  /// 识别建议缺失时的占位文案（不是落库值，只用于展示）。
  String get petSuggestionUnknown => _english ? 'Unknown' : '未知';

  /// 年龄阶段的档位**落点**：服务端下发的中文原文，跨语言都不翻译。
  static const String petAgeStageYoungWire = '年幼';
  static const String petAgeStageAdultWire = '成年';

  /// 「无法判断」：这次**没判断出**年龄，**不是一个档位**（表单留空让用户自己选）。
  static const String petAgeStageUnknownWire = '无法判断';

  static const List<String> _petAgeStageWireValues = <String>[
    petAgeStageYoungWire,
    petAgeStageAdultWire,
  ];

  /// 年龄阶段可选项（picker 用）：`年幼` / `成年`，值就是服务端下发的原文。
  ///
  /// **不含 `无法判断`**：它表示「没有建议」，不是一个可选档位。
  List<String> get petAgeStageOptions => _petAgeStageWireValues;

  /// 表单预填口径的年龄阶段：`无法判断` / 缺失 / 空串一律 `null`（表单留空，不显示成档位），
  /// 其余取值原样保留（服务端未来新增档位不丢值、不崩）。
  String? petAgeStageSuggestion(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty || raw == petAgeStageUnknownWire) return null;
    return raw;
  }

  /// 年龄阶段展示名：命中本地化映射按当前语言给名，**没命中原样返回中文**。
  String petAgeStageLabel(String? value) {
    final raw = value?.trim() ?? '';
    return switch (raw) {
      '' => petSuggestionUnknown,
      petAgeStageYoungWire => _english ? 'Young' : petAgeStageYoungWire,
      petAgeStageAdultWire => _english ? 'Adult' : petAgeStageAdultWire,
      _ => raw,
    };
  }

  /// 毛色的展示文案（**只读**）：优先用机器码 `hairColorCode` 查本地化表，**命中不到就回退**
  /// 服务端下发的 `hairColor`（4 位双色码、未来新增颜色都走这条路，不自己拼中文）。
  ///
  /// `99`（无法判断）与缺失一律返回**空串** = 没有毛色：建档页据此**整行不显示**，
  /// 也不把「无法判断」当成一个颜色。
  String petHairColorSuggestion({String? code, String? serverText}) {
    if (petHairColorIsUnspecified(code: code, text: serverText)) return '';
    return petHairColorLabelForCode(code, language) ??
        (serverText?.trim() ?? '');
  }

  /// 性别选择器的读屏分组标签（`widgets/pet_gender.dart`）；中文逐字保留
  /// 「宠物性别」（与 [petGenderField] 的「性别」不是同一句）。
  String get petGenderSelectorSemantic => _english ? 'Pet gender' : '宠物性别';
  String get petIdentityEditAction => _english ? 'Edit' : '修改';

  /// 身份块（「物种与品种」那一格）下方的**品种选择引导**（用户口径 2026-1x）：
  /// 识别不一定准、毛色也不一定与自家宠物一致，所以提醒用户**点这行去品种库**
  /// 挑一支更贴合的品种（点哪一行都走同一颗「修改」的回调，见
  /// `widgets/pet_create_hero.dart` 的 `identityGuide`）。
  ///
  /// 文案长度按**最窄 320dp 屏**控过：身份块内部可用宽 ≈ 220dp，这行前面还有一枚
  /// 11dp 提示图标 + 4dp 间距，10dp 字号（固定缩放 1.04）下一行约放得下 19 个汉字，
  /// 所以中英文都压在 17 个汉字 / 35 个西文字符以内，不靠省略号收尾。
  String get petIdentityBreedGuide =>
      _english ? 'Not quite right? Pick another breed' : '识别不准或毛色不符？去品种库挑挑看';
  String get petIdentityPhotoSemantic =>
      _english ? 'Recognized pet photo' : '已识别的宠物头像';
  String get backToPetProfileSemantic =>
      _english ? 'Back to pet profile' : '返回宠物档案';
  String get backToSetupSemantic => _english ? 'Back to setup' : '返回创建引导';
  String get cameraFullBodyHint =>
      _english ? 'Take a full-body photo of your pet' : '请拍摄宠物完整身体';
  String get retakePhoto => _english ? 'Retake' : '重新拍摄';
  String get chooseAnotherPhoto => _english ? 'Choose again' : '重新选择';
  String get useThisPhoto => _english ? 'Use this photo' : '使用这张照片';
  String get captureLabel => _english ? 'Capture' : '拍摄';
  String get chooseFromAlbum => _english ? 'Choose from album' : '从相册选择';
  String get choosePetPhotoSemantic =>
      _english ? 'Choose a pet photo from album' : '从相册选择宠物照片';
  String get recognizingPetTitle => _english ? 'Maoqiu is scanning' : '毛小球正在识别';
  String get recognizingPetSubtitle =>
      _english ? 'Reading your pet details' : '正在识别宠物信息';

  // —— 头像来源弹层 ——
  String get setPetAvatarTitle => _english ? 'Set pet photo' : '设置宠物头像';
  String get takePhotoAction => _english ? 'Take a photo' : '拍摄照片';
  String get cancelAction => _english ? 'Cancel' : '取消';
  String get confirmAction => _english ? 'OK' : '确定';
  String get closeSemantic => _english ? 'Close' : '关闭';

  // —— 出生年月轮盘 ——
  String get birthMonthPickerTitle =>
      _english ? 'Select birth month' : '选择出生年月';
  String get closeBirthMonthPickerSemantic =>
      _english ? 'Close birth month picker' : '关闭出生年月选择';
  String get yearWheelLabel => _english ? 'Year' : '年';
  String get monthWheelLabel => _english ? 'Month' : '月';
  String yearOption(int year) => _english ? '$year' : '$year年';
  String monthOption(int month) => _english ? monthAbbr(month) : '$month月';
  String currentAgeLabel(String age) => _english ? 'Age: $age' : '当前年龄：$age';

  // —— 品种选择页 ——
  String get chooseBreedTitle => _english ? 'Choose a breed' : '选择品种';
  String get breedSearchHint => _english
      ? 'Search breeds, e.g. Husky / British Shorthair'
      : '搜索品种，如 哈士奇 / 英短';
  String get breedSearchEmpty =>
      _english ? 'No breeds found. Try another keyword' : '没有找到相关品种，换个关键词试试';

  /// 搜索命中不到时给出的**近似品种**建议（本句 + 品种名），点一下就能选中它——
  /// 空态不留死路（用户口径 2026-11-01 改版：空态给最接近的一支品种，而不是只让用户换词）。
  String get breedSuggestionPrefix => _english ? 'Did you mean' : '是不是要找';

  /// 搜索框清空按钮的无障碍标签。
  String get breedSearchClearSemantic => _english ? 'Clear search' : '清空搜索';

  // —— 建档表单校验（Notifier 里的缺项提示） ——
  String get requiredPetAvatar => _english ? 'pet photo' : '宠物头像';
  String get requiredPetName => _english ? 'pet name' : '宠物昵称';

  /// 昵称超过上限（`PetNameField.maxLength`，12 字）时的提示：四处宠物昵称
  /// 输入框同一句（建档 / 「我的-宠物详情」/「宠物设置」）。
  String get petNameTooLong =>
      _english ? 'That pet name is too long. Enter a new one' : '宠物名称过长，请重新填写';

  /// 昵称命中内容安全词库时的提示：与 `ProfileMessageCatalog.petNameSensitive`
  /// 同一句，四处宠物昵称输入框口径一致。命中即拦住创建，不落库。
  String get petNameSensitive => _english
      ? 'That pet name contains blocked words. Enter a new one'
      : '宠物昵称包含敏感词，请重新填写';
  String get requiredPetType => _english ? 'pet type' : '宠物类型';
  String get requiredPetBreed => _english ? 'pet breed' : '宠物品种';
  String get requiredPetGender => _english ? 'gender' : '性别';
  String get selectGenderPrompt => _english ? 'Select a gender' : '请选择性别';
  String completeFieldsPrompt(List<String> fields) => _english
      ? 'Please complete: ${fields.join(', ')}'
      : '请完善：${fields.join('、')}';

  /// 右上角余额胶囊的读屏语义。
  ///
  /// 2026-11-23 起这枚胶囊（无宠物首页 / 注册引导高亮同一枚）点开的是「我的毛球」
  /// （毛球明细），不再是铲屎官中心，语义随之对齐。
  String pointsEntrySemantic(String balance) => _english
      ? 'Open My Furballs, Furball balance $balance'
      : '进入我的毛球，毛球余额 $balance';

  // —— 毛球小屋（还没有宠物的首页） ——
  String get welcomeHomeToast => _english
      ? 'Your pet and device are ready. Welcome to Furball House!'
      : '宠物和设备都准备好了，欢迎来到毛球小屋！';
  String get ageYoungLabel => _english ? 'Young (0–1 yr)' : '幼年（0–1 岁）';
  String get ageSixPlusLabel => _english ? '6 yr and up' : '6 岁及以上';
  String ageYearsLabel(int years) => _english ? '$years yr' : '$years 岁';
  String get ageUnknownLabel => _english ? 'Age unknown' : '年龄未知';
  String get zeroWaterTotal => _english ? '~0 ml' : '约 0ml';
  String get zeroMealTotal => _english ? '0 g' : '共 0g';
  String selectedNetworkToast(String name) =>
      _english ? 'Selected $name' : '已选择 $name';

  // —— 注册引导浮层（新账号首次进入） ——
  String get mascotGreeting => _english ? "Hi, I'm Maoqiu" : '你好，我是毛小球';
  String get registrationIntro => _english
      ? "Add your pet first — I'll help you care for them."
      : '先添加宠物，我来帮你更好地照顾它。';
  String get onboardingIntro => _english
      ? "Two quick steps and I'll help you care for them."
      : '先完成两件小事，我来帮你更好地照顾它。';
  String get createPetAction => _english ? 'Create a pet' : '创建宠物';
  String get createPetActionSubtitle =>
      _english ? 'Snap a photo to build a new pet profile' : '拍照识别并建立新的宠物档案';
  String get addSharedPetAction => _english ? 'Add a shared pet' : '添加分享宠物';
  String get addSharedPetActionSubtitle =>
      _english ? 'Scan a share QR code to join a pet' : '扫描分享二维码加入宠物';
  String get inviteCodeFilledAction =>
      _english ? 'Invite code added' : '已填写邀请码';
  String get inviteCodeAction => _english ? 'Enter invite code' : '填写邀请码';
  String get inviteCodeFilledSubtitle =>
      _english ? 'Thanks for the invite — the reward is in' : '感谢好友邀请，奖励已发放';
  String get inviteCodeActionSubtitle => _english
      ? 'Enter a friend code and they earn Furballs'
      : '填入好友邀请码，TA 将获得毛球奖励';
  // 注册礼弹窗的正文（用户口径 2026-10-14：「恭喜获得注册礼那一段成了三行，文案
  // 太长，需要简化」）。原句 37 字 + 一处手动换行，在 326dp 卡片（内容宽 288）里
  // 折成三行；而「可用于激活设备能力 / 解锁更多功能」这件事**卡片下面三行能力项
  // 已经逐条列出**（云回看 / 设备 AI / 增值功能），正文再复述一遍纯属重复。现收成
  // 一句、只留「恭喜 + 毛球能干什么」，手动换行一并去掉（宽度够就自然排一行）。
  String get registrationGiftBody => _english
      ? 'Congrats on your sign-up gift! Use Furballs to unlock the perks below.'
      : '恭喜获得注册礼！毛球可用于解锁以下能力。';
  String get gotItAction => _english ? 'Got it' : '我知道了';
  String get continueAction => _english ? 'Continue' : '继续';
  String get understoodAction => _english ? 'Got it' : '知道了';
  String get closeFurballIntroSemantic =>
      _english ? 'Close the Furballs intro' : '取消毛球积分介绍';
  String get activateCloudPlayback =>
      _english ? 'Activate cloud playback' : '激活设备云回看能力';
  String get activateDeviceAi => _english ? 'Activate device AI' : '激活设备 AI 能力';
  String get usePremiumFeatures =>
      _english ? 'Use premium app features' : '使用 App 增值功能';
  String get pointsCoachMessage =>
      _english ? 'All your Furballs live here' : '毛球都存在这里哟～';
  // 2026-11-19 用户口径（逐字）：「介绍应该是可以创建新的宠物，没有档案两个字」
  // ——注册引导宠物阶段的气泡正文去掉「档案」：这一步指向的是下面那排「创建宠物」
  // 入口本身，不是"建一份档案"的动作说明。英文同步去掉 profile。
  String get petCoachMessage => _english
      ? 'Create a new pet, or scan a QR code your family shared to add a pet.'
      : '可以创建新的宠物，或扫描家人分享的二维码添加宠物。';
  String get stepPetCreatedTitle =>
      _english ? 'Pet profile created' : '宠物档案已创建';
  String get stepCreatePetTitle => _english ? 'Create a pet profile' : '创建宠物档案';
  String stepPetWaitingSubtitle(String name) =>
      _english ? '$name is waiting for you in the house' : '$name已经在小屋里等你';
  String get stepCreatePetSubtitle => _english
      ? 'AI detects the breed — just add a name and age'
      : 'AI 自动识别品种，填写昵称、年龄等';
  String get stepDeviceBoundTitle => _english ? 'Device connected' : '设备已绑定';
  String get stepAddDeviceTitle => _english ? 'Add a device' : '添加设备';
  String get stepDeviceConnectedSubtitle =>
      _english ? 'Furball Smart Feeder connected' : '毛球智能喂食器已连接';
  String get stepDeviceConnectHint =>
      _english ? 'Connect a device for smart care' : '连接设备，开启智能守护';

  // —— 设备配网向导：步骤标题 / 副标题 ——
  String get deviceStageScanHomeTitle => _english ? 'Add a device' : '添加设备';
  String get deviceStageScanHomeSubtitle =>
      _english ? 'Fit the device QR code in the frame' : '将设备二维码放入取景框内';
  String get deviceStageBluetoothSearchingTitle =>
      _english ? 'Searching nearby' : '搜索附近设备';
  String get deviceStageBluetoothSearchingSubtitle => _english
      ? 'Looking for Furball devices in pairing mode'
      : '正在寻找已进入配网模式的毛球设备';
  String get deviceStageBluetoothFoundTitle =>
      _english ? 'Device found' : '发现附近设备';
  String get deviceStageBluetoothFoundSubtitle =>
      _english ? 'Pick the device to continue' : '选择设备后继续连接';
  String get deviceStageConnectionTypeTitle =>
      _english ? 'Choose connection' : '选择联网方式';
  String get deviceStageConnectionTypeSubtitle =>
      _english ? 'Confirm how the device goes online' : '确认设备使用的网络类型';
  String get deviceStageWifiConfigTitle =>
      _english ? 'Set up Wi-Fi' : '配置 Wi-Fi 信息';
  String get deviceStageWifiConfigSubtitle =>
      _english ? 'Enter the network the device joins' : '填写设备需要连接的网络';
  String get deviceStagePhoneQrTitle =>
      _english ? 'Device scans this phone' : '设备扫手机二维码';
  String get deviceStagePhoneQrSubtitle =>
      _english ? '4G devices read the setup code directly' : '4G 设备直接扫描配网信息';
  String get deviceStageConnectingTitle => _english ? 'Connecting' : '设备连接';
  String get deviceStageConnectingSubtitle =>
      _english ? 'Setting up a link to your Furball device' : '正在为毛球的设备建立连接';
  String get deviceStageNamingTitle => _english ? 'Name your device' : '命名设备';
  String get deviceStageNamingSubtitle =>
      _english ? 'Give it a name you will remember' : '为设备设置一个好记的名称';
  String get deviceStagePhoneQrButton => _english ? 'Device scanned' : '设备已扫码';
  String get wifiConfigDoneAction => _english ? 'Done' : '配置完成';

  // —— 设备配网向导：页面文案 ——
  String get backSemantic => _english ? 'Back' : '返回';
  String get backToPreviousPageSemantic =>
      _english ? 'Back to previous page' : '返回上一页';
  String get aimAtDeviceQr =>
      _english ? 'Point at the QR code to scan' : '请对准二维码扫描';

  /// 扫描页取景框下方那枚「相册」按钮（点击拉起系统相册选图后自动扫描）。
  /// 扫码页「相册」入口的文案。
  ///
  /// 用户口径 2026-11-20（逐字）：「相册文案改为：从相册选择」——原来只写「相册」，
  /// 单看这两字读不出是「从相册挑一张图来扫」。
  String get albumPickLabel => _english ? 'Choose from album' : '从相册选择';

  /// 相册里选中的那张图没有二维码时的提示。与 [photoSelectionFailed] 分开：
  /// 那条说的是「图读不出来」，这条说的是「读出来了但里面没有码」。
  String get albumScanNoCode => _english
      ? 'No QR code found in that photo. Try another one'
      : '没有识别到二维码，换一张图片试试';

  /// 扫码器还没起来（相机未授权 / 初始化失败）时点「相册」的提示：图片分析要求
  /// 相机侧那台扫码器已经在跑，此时只能请用户回到「对准二维码扫描」这条主路径。
  String get albumScanUnavailable => _english
      ? 'Scanning photos is unavailable right now. Point at the QR code instead'
      : '暂时无法识别图片中的二维码，请对准二维码扫描';

  String get otherAddMethods => _english ? 'Other ways to add' : '其他添加方式';

  /// 展开「其他添加方式」之后这条标题要换成它：此时下面已经是可选的方式卡片，
  /// 文案该从「还有别的入口」变成「在这些里选一个」（用户口径 2026-10-10）。
  String get selectAddMethod => _english ? 'Choose how to add' : '选择添加方式';
  String get addViaBluetooth => _english ? 'Add via Bluetooth' : '蓝牙添加';

  /// 「其他添加方式」里的第二种方式。
  ///
  /// 2026-10-27 用户口径：「设备扫描手机二维码名称就改为：设备扫手机添加」——
  /// 中文改成动作句「设备扫手机添加」（与同排「蓝牙添加」同一句式）；英文原句
  /// 已是同一个意思，保持不动。注意与上面 [deviceStagePhoneQrTitle]（流程内的
  /// 阶段标题「设备扫手机二维码」）分开：那条不是本入口的名字，不在本轮口径里。
  String get addViaPhoneQr => _english ? 'Device scans this phone' : '设备扫手机添加';
  String get connectingSoonTitle => _english ? 'Almost connected' : '立即就连好啦';
  String get searchingNearbyTitle =>
      _english ? 'Searching for nearby devices' : '正在搜索附近设备';
  String get foundNearbyTitle => _english ? 'Devices found' : '发现附近设备';
  String get keepDevicePoweredReset =>
      _english ? 'Keep the device powered on and reset it' : '请保持设备通电并重置设备';
  String deviceIdLine(String id) => _english ? 'Device ID: $id' : '设备 ID：$id';
  String get connectAction => _english ? 'Connect' : '连接';
  String get qrDistanceHint => _english
      ? 'Hold the screen in front of the device camera, about 15–20 cm away.'
      : '将手机屏幕正对设备摄像头，保持约 15–20 厘米距离。';
  String get qrExpiredShort => _english ? 'QR code expired' : '二维码已过期';
  String get qrGenerateFailedShort =>
      _english ? 'Could not create the QR code' : '二维码生成失败';
  String get refreshQrAction => _english ? 'Refresh QR code' : '刷新二维码';
  String get qrExpiredTapRefresh => _english
      ? 'QR code expired. Tap refresh to create a new one'
      : '二维码已过期，点击刷新重新生成';
  String qrRemaining(String clock) =>
      _english ? 'Expires in $clock' : '二维码剩余 $clock';
  String get connectionProgressLabel =>
      _english ? 'Connection progress' : '连接进度';
  String get connectionProgressSemantic =>
      _english ? 'Device connection progress' : '设备连接进度';
  String get deviceAddedTitle => _english ? 'Device added' : '设备已添加';
  String get giveDeviceNameHint =>
      _english ? 'Give your device an easy name' : '为设备设置一个好记的名称';
  String get deviceNameField => _english ? 'Device name' : '设备名称';
  String get doneAction => _english ? 'Done' : '完成';
  String get addingAction => _english ? 'Adding…' : '正在添加…';
  String get deviceAddSuccess => _english ? 'Device added' : '添加设备成功';
  String get selectBoundPetTitle => _english ? 'Choose a pet' : '选择绑定宠物';
  String get devicePetSecondaryName => _english ? 'Tuantuan' : '团团';
  String get resetThenChooseNetwork => _english
      ? 'Reset the device first, then choose its network type'
      : '需要先重置设备，然后选择设备网络类型';
  String get wifiDeviceTitle => _english ? 'Wi-Fi device' : 'Wi-Fi 设备';
  String get wifiDeviceSubtitle => _english
      ? 'Set up home Wi-Fi, then show the QR code'
      : '配置家庭 Wi-Fi 后展示二维码';
  String get fourGDeviceTitle => _english ? '4G device' : '4G 设备';
  String get fourGDeviceSubtitle => _english
      ? 'No network setup — show the QR code directly'
      : '无需配置网络，直接展示二维码';
  String get wifiNetworkHint => _english
      ? 'Enter your home Wi-Fi name and password; the device will use this network.'
      : '填写家里 Wi-Fi 的名称和密码，设备将使用该网络联网。';
  String get wifiNameField => _english ? 'Wi-Fi name' : 'Wi-Fi 名称';
  String get switchNetworkAction => _english ? 'Switch network' : '切换网络';
  String get wifiPasswordField => _english ? 'Wi-Fi password' : 'Wi-Fi 密码';

  /// 框内提示（用户口径 2026-10-10：名称 / 密码两个框里都要有提示文案；
  /// 与设备添加页 `device_messages.dart` 的同名两条保持同一口径）。
  String get wifiNameHint => _english ? 'Enter the Wi-Fi name' : '请输入 Wi-Fi 名称';
  String get wifiPasswordHint =>
      _english ? 'Enter the Wi-Fi password' : '请输入 Wi-Fi 密码';
  String get exitDeviceSetupTitle =>
      _english ? 'Leave device setup?' : '确认退出设备添加？';
  String get exitDeviceSetupBody => _english
      ? 'If you leave now, reset the device before adding it again.'
      : '此时返回，需要先重置设备后再重新添加。';
  String get keepAddingAction => _english ? 'Keep adding' : '继续添加';
  String get confirmBackAction => _english ? 'Leave' : '确认返回';
  String get chooseWifiNetworkTitle =>
      _english ? 'Choose a Wi-Fi network' : '选择 Wi-Fi 网络';
  String get wifiSignalConnectedStrong =>
      _english ? 'Connected · Strong' : '已连接 · 信号良好';
  String get wifiSignalStrong => _english ? 'Strong' : '信号良好';
  String get wifiSignalGood => _english ? 'Good' : '信号较强';
  String get wifiSignalFair => _english ? 'Fair' : '信号一般';

  // —— 设备配网向导：校验与失败提示（Notifier / 页面 toast） ——
  String get fillWifiInfo =>
      _english ? 'Enter your complete Wi-Fi details' : '请填写完整的 Wi-Fi 信息';
  String get scanLicenseFirst => _english
      ? 'Scan the device QR code to get its ID first'
      : '请先扫描设备二维码获取设备识别码';
  String get enterDeviceName =>
      _english ? 'Give the device a name first' : '请为设备填写名称';
  String get deviceNameLength =>
      _english ? 'Device name must be 1-10 characters' : '设备名称需为 1-10 个字符';

  /// 设备名称命中内容安全词表（2026-11-17 新增）。
  ///
  /// 与 `DeviceMessageCatalog.deviceNameSensitive` 是同一句：首次设备设置流程用的是
  /// 本目录，配网起名用的是设备目录。判定口径共用 `data/content_safety.dart` 的
  /// `shortNameContainsSensitive`，服务端 `device_rpc` 独立判定。
  String get deviceNameSensitive => _english
      ? 'That name contains blocked words. Please pick another one'
      : '设备名称包含敏感词，请重新填写';
  String get licenseCopied => _english ? 'Device ID copied' : '已复制设备识别码';
  String get deviceAlreadyInList =>
      _english ? 'This device is already in your device list' : '设备已在你的设备列表中';
  String get deviceBoundByOther =>
      _english ? 'This device is linked to another account' : '该设备已被其他账号绑定';

  /// 绑定提交失败时的冲突提示：与配网预检那句**不是同一句**（预检带「该」，
  /// 绑定失败不带），中文默认输出逐字保留。
  String get deviceBoundByOtherOnBind => _english
      ? 'This device is already linked to another account'
      : '设备已被其他账号绑定';
  String get deviceNotRegisteredPowerOn => _english
      ? 'Device not registered. Power it on and finish setup first'
      : '设备未注册，请先给设备通电并完成配网';
  String get deviceNotRegisteredFinishSetup =>
      _english ? 'Device not registered. Finish setup first' : '设备未注册，请先完成配网';
  String get deviceStatusQueryFailed => _english
      ? 'Could not check the device status. Try again later'
      : '设备状态查询失败，请稍后重试';
  String get deviceNotOnline => _english
      ? 'Device is offline. Power it on and connect it to Wi-Fi'
      : '设备未在线，请先通电并完成 Wi-Fi 配网';
  String get deviceProvisionFailed => _english
      ? 'Device setup failed. Make sure it is powered on and connected to Wi-Fi'
      : '设备配网失败，请确认设备已通电并完成 Wi-Fi 配网';
  String get qrExpiredRegenerate =>
      _english ? 'QR code expired. Create a new one' : '二维码已过期，请重新生成';
  String get deviceNotResponding => _english
      ? 'No response from the device. Move closer or check its power'
      : '设备未响应，请靠近设备重试或检查设备供电';
  String get qrGenerateFailed => _english
      ? 'Could not create the QR code. Try again later'
      : '二维码生成失败，请稍后重试';
  String get deviceNameInvalid => _english
      ? 'That device name is not valid. Enter a new one'
      : '设备名称不合法，请重新填写';
  String get deviceBindFailed =>
      _english ? 'Could not link the device. Try again later' : '设备绑定失败，请稍后重试';

  // —— 设备商品 / 虚拟体验（new_user_pet_device_product.dart） ——
  //
  // 键是设备 id（`feeder` / `litter` / `collar` / `water` / `camera`），与页面里
  // 私有的 `_PetGear` 枚举一一对应；未知 id 原样返回，不静默改写。

  String gearShortName(String gear) => switch (gear) {
    'feeder' => _english ? 'Smart Feeder' : '智能喂食器',
    'litter' => _english ? 'Smart Litter Box' : '智能猫砂盆',
    'collar' => _english ? 'Smart Collar' : '智能项圈',
    'water' => _english ? 'Smart Water Fountain' : '智能饮水机',
    'camera' => _english ? 'Smart Camera' : '智能摄像机',
    _ => gear,
  };

  String gearProductName(String gear) => switch (gear) {
    'feeder' => _english ? 'Furball Smart Feeder Pro' : '毛球智能喂食器 Pro',
    'litter' => _english ? 'Furball Smart Litter Box' : '毛球智能猫砂盆',
    'collar' => _english ? 'Furball Smart Collar' : '毛球智能项圈',
    'water' => _english ? 'Furball Smart Water Fountain' : '毛球智能循环饮水机',
    'camera' => _english ? 'Furball Smart Care Camera' : '毛球智能看护摄像机',
    _ => gear,
  };

  String gearCategoryLabel(String gear) => switch (gear) {
    'feeder' => _english ? 'Smart Feeding Gear' : '智能喂养装备',
    'litter' => _english ? 'Smart Cleaning Gear' : '智能清洁装备',
    'collar' => _english ? 'Outdoor Care Gear' : '户外守护装备',
    'water' => _english ? 'Smart Drinking Gear' : '智能饮水装备',
    'camera' => _english ? 'Smart Care Gear' : '智能看护装备',
    _ => gear,
  };

  String gearSummary(String gear) => switch (gear) {
    'feeder' =>
      _english
          ? 'Scheduled, portioned feeding you can trigger remotely, so meals stay on time even when you are out.'
          : '定时、定量、远程投喂，让它独自在家也能准时吃饭。',
    'litter' =>
      _english
          ? 'Auto cleaning with litter-habit tracking keeps the box spotless.'
          : '自动清理并识别如厕变化，让猫咪拥有始终干净的如厕空间。',
    'collar' =>
      _english
          ? 'Light on the neck, always logging activity, sleep and location while it explores.'
          : '轻量佩戴，持续记录活动、睡眠与位置，陪它安心探索。',
    'water' =>
      _english
          ? 'Circulating filtration plus a daily water log keep fresh water flowing.'
          : '循环净化并记录每日饮水，让新鲜活水随时陪在它身边。',
    'camera' =>
      _english
          ? 'Round-the-clock care for your home, so you can see, hear and answer your pet anytime.'
          : '全天候看护家中动态，随时看见、听见并回应毛球。',
    _ => '',
  };

  List<({String title, String description})> gearCapabilities(String gear) =>
      switch (gear) {
        'feeder' =>
          _english
              ? const [
                  (
                    title: 'Feed remotely',
                    description: 'Add a meal or control portions from the app',
                  ),
                  (
                    title: 'Smart feeding plan',
                    description: 'Portions set by age and weight',
                  ),
                  (
                    title: 'Meal history',
                    description: 'Meal times and intake trends logged for you',
                  ),
                ]
              : const [
                  (title: '远程投喂', description: '在 App 中随时加餐或控制出粮'),
                  (title: '智能喂食计划', description: '按年龄与体重安排每餐份量'),
                  (title: '进食记录', description: '自动记录用餐时间与摄入趋势'),
                ],
        'litter' =>
          _english
              ? const [
                  (
                    title: 'Auto cleaning',
                    description: 'Scoops after your cat leaves and stays clean',
                  ),
                  (
                    title: 'Visit detection',
                    description: 'Separate records for each cat',
                  ),
                  (
                    title: 'Health trends',
                    description: 'Visit counts and stay duration',
                  ),
                ]
              : const [
                  (title: '自动清理', description: '猫咪离开后自动铲砂并保持洁净'),
                  (title: '如厕识别', description: '识别不同猫咪的独立使用记录'),
                  (title: '健康趋势', description: '统计如厕次数与停留时长'),
                ],
        'collar' =>
          _english
              ? const [
                  (
                    title: 'Activity tracking',
                    description: 'Keeps recording movement, rest and sleep',
                  ),
                  (
                    title: 'Safe location',
                    description: 'See recent spots and the route taken',
                  ),
                  (
                    title: 'Safe zone',
                    description: 'Set a safe zone on the map',
                  ),
                ]
              : const [
                  (title: '活动监测', description: '持续记录运动、休息与睡眠'),
                  (title: '安全定位', description: '查看最近活动位置与轨迹'),
                  (title: '安全围栏', description: '在地图上设置宠物活动范围'),
                ],
        'water' =>
          _english
              ? const [
                  (
                    title: 'Circulating filter',
                    description: 'Keeps filtering hair, debris and odours',
                  ),
                  (
                    title: 'Drinking log',
                    description: 'Daily intake and frequency counted for you',
                  ),
                  (
                    title: 'Water quality',
                    description: 'See water temperature and quality',
                  ),
                ]
              : const [
                  (title: '循环净化', description: '持续过滤毛发、杂质与异味'),
                  (title: '饮水记录', description: '自动统计每日饮水量与频次'),
                  (title: '水质监测', description: '查看水质与水温变化'),
                ],
        'camera' =>
          _english
              ? const [
                  (
                    title: 'Live view',
                    description: 'See your pet at home in HD anytime',
                  ),
                  (
                    title: 'Two-way talk',
                    description: 'Hear and talk to your pet remotely',
                  ),
                  (
                    title: 'Video playback',
                    description: 'Browse motion and care clips by time',
                  ),
                ]
              : const [
                  (title: '实时查看', description: '随时查看宠物在家的高清画面'),
                  (title: '双向通话', description: '远程听见并和毛球说话互动'),
                  (title: '录像回看', description: '按时间查看移动侦测与看护录像'),
                ],
        _ => const [],
      };

  String gearDetailTitle(String gear) => switch (gear) {
    'feeder' => _english ? 'Every meal, right on time' : '每一餐，都按时准备',
    'litter' => _english ? 'A clean box, always ready' : '干净猫砂，随时待命',
    'collar' =>
      _english ? 'From the sofa to the park, always watching' : '从客厅到草地，一直守护',
    'water' => _english ? 'Every sip, fresh and flowing' : '每一口，都是新鲜活水',
    'camera' => _english ? 'Be with your pet, even when away' : '不在家，也能陪着它',
    _ => '',
  };

  String gearDetailText(String gear) => switch (gear) {
    'feeder' =>
      _english
          ? 'An anti-jam chute and a sealed kibble bin keep food fresh and meals regular.'
          : '防卡粮结构配合密封储粮桶，守住食物的新鲜和规律。',
    'litter' =>
      _english
          ? 'Weight and infrared sensors sense each visit, balancing cleaning efficiency with cat safety.'
          : '通过重量与红外感应判断使用状态，兼顾清洁效率和猫咪安全。',
    'collar' =>
      _english
          ? 'Soft skin-friendly material and a light sensor that never interrupts a run or a nap.'
          : '柔软亲肤材质搭配轻量传感器，不打扰每一次奔跑和休息。',
    'water' =>
      _english
          ? 'Multi-stage filtering and a circulating water path keep every drink clean and tasty.'
          : '多重过滤配合循环水路，持续保持水质清洁与饮水口感。',
    'camera' =>
      _english
          ? 'An HD wide-angle lens with smart motion detection captures every key moment at home.'
          : '高清广角镜头配合智能移动侦测，及时记录宠物在家的每个重要瞬间。',
    _ => '',
  };

  List<String> gearFeatures(String gear) => switch (gear) {
    'feeder' =>
      _english
          ? const [
              'Feed remotely: add a meal from the app',
              'Smart plan: feeding set by age',
              'Meal log: meal times logged for you',
            ]
          : const ['远程投喂：随时通过 App 加餐', '智能计划：按年龄生成喂食方案', '进食记录：自动记录用餐时间'],
    'litter' =>
      _english
          ? const [
              'Auto clean: scoops after each visit',
              'Visit detection: tells your cats apart',
              'Health trends: counts and stay time',
            ]
          : const ['自动清理：离开后完成铲砂', '如厕识别：区分家庭中的猫咪', '健康趋势：记录次数与停留时间'],
    'collar' =>
      _english
          ? const [
              'Activity: movement and rest rhythm',
              'Location: see the latest spots',
              'Safe zone: set a boundary on the map',
            ]
          : const ['活动监测：记录运动和休息节奏', '安全定位：查看最近活动位置', '安全围栏：在地图上设置活动范围'],
    'water' =>
      _english
          ? const [
              'Filtration: keeps hair and debris out',
              'Water log: intake and frequency counts',
              'Water quality: check temperature and purity',
            ]
          : const ['循环净化：持续过滤毛发与杂质', '饮水记录：自动统计饮水量与频次', '水质监测：查看水质与水温变化'],
    'camera' =>
      _english
          ? const [
              'Live view: HD picture of your home',
              'Two-way talk: chat with your pet',
              'Playback: care clips by time',
            ]
          : const ['实时查看：随时查看家中高清画面', '双向通话：远程和毛球说话互动', '录像回看：按时间查看看护录像'],
    _ => const [],
  };

  String gearPreviewStatus(String gear) => switch (gear) {
    'feeder' =>
      _english ? 'Virtual demo · feeder not connected' : '虚拟体验中 · 尚未接入喂食器',
    'litter' =>
      _english ? 'Virtual demo · litter box not connected' : '虚拟体验中 · 尚未接入猫砂盆',
    'collar' =>
      _english ? 'Virtual demo · collar not connected' : '虚拟体验中 · 尚未接入项圈',
    'water' =>
      _english ? 'Virtual demo · fountain not connected' : '虚拟体验中 · 尚未接入饮水机',
    'camera' =>
      _english ? 'Virtual demo · camera not connected' : '虚拟体验中 · 尚未接入摄像机',
    _ => '',
  };

  String gearPreviewSectionTitle(String gear) => switch (gear) {
    'feeder' => _english ? 'Sample feeding data' : '模拟进食数据',
    'litter' => _english ? 'Sample toilet data' : '模拟如厕数据',
    'collar' => _english ? 'Sample activity data' : '模拟运动数据',
    'water' => _english ? 'Sample drinking data' : '模拟饮水数据',
    'camera' => _english ? 'Sample care data' : '模拟看护数据',
    _ => '',
  };

  List<({String label, String value, String caption})> gearPreviewMetrics(
    String gear,
    String petName,
  ) => switch (gear) {
    'feeder' =>
      _english
          ? const [
              (label: 'Meals today', value: '2', caption: 'times · last 12:10'),
              (label: 'Food today', value: '85', caption: 'g · plan 90 g'),
              (
                label: 'Last dispense',
                value: '6',
                caption: 'portions · remote',
              ),
            ]
          : const [
              (label: '今日进食次数', value: '2', caption: '次 · 最近 12:10'),
              (label: '今日进食总量', value: '85', caption: 'g · 计划 90 g'),
              (label: '最近一次出粮', value: '6', caption: '份 · 远程加餐'),
            ],
    'litter' =>
      _english
          ? [
              (
                label: 'Cleanings today',
                value: '6',
                caption: 'times · last 10:24',
              ),
              (
                label: 'Visits today',
                value: '3',
                caption: 'times · $petName 2',
              ),
              (
                label: 'Average stay',
                value: '48',
                caption: 'sec · last 7 days',
              ),
            ]
          : [
              (label: '今日清理次数', value: '6', caption: '次 · 最近 10:24'),
              (label: '今日如厕次数', value: '3', caption: '次 · $petName 2 次'),
              (label: '平均停留时长', value: '48', caption: '秒 · 近 7 天'),
            ],
    'collar' =>
      _english
          ? const [
              (label: 'Active today', value: '68', caption: 'min · goal 90'),
              (
                label: 'Rest today',
                value: '5.4',
                caption: 'hr · mostly at night',
              ),
              (label: 'Recent route', value: '1.8', caption: 'km · 1 trip out'),
            ]
          : const [
              (label: '今日活动时长', value: '68', caption: '分钟 · 目标 90'),
              (label: '今日休息时长', value: '5.4', caption: '小时 · 夜间为主'),
              (label: '最近活动轨迹', value: '1.8', caption: 'km · 出门 1 次'),
            ],
    'water' =>
      _english
          ? const [
              (
                label: 'Drinks today',
                value: '4',
                caption: 'times · last 10:25',
              ),
              (label: 'Water today', value: '680', caption: 'ml · goal 700 ml'),
              (label: 'Last refill', value: '2', caption: 'hr ago · filter OK'),
            ]
          : const [
              (label: '今日饮水次数', value: '4', caption: '次 · 最近 10:25'),
              (label: '今日饮水量', value: '680', caption: 'ml · 目标 700 ml'),
              (label: '上次换水时间', value: '2', caption: '小时前 · 滤芯正常'),
            ],
    'camera' =>
      _english
          ? const [
              (
                label: 'Watch time today',
                value: '6.5',
                caption: 'hr · all day',
              ),
              (
                label: 'Motion events',
                value: '12',
                caption: 'events · all tagged',
              ),
              (label: 'Cloud clips', value: '3', caption: 'clips · last 15:06'),
            ]
          : const [
              (label: '今日看护时长', value: '6.5', caption: '小时 · 全天候'),
              (label: '今日移动侦测', value: '12', caption: '条 · 已全部标记'),
              (label: '云端录像', value: '3', caption: '段 · 最近 15:06'),
            ],
    _ => const [],
  };

  // —— 设备商品页 / 虚拟体验页：区块标题与动作 ——
  String get deviceDetailsTitle => _english ? 'Device details' : '设备详情';
  String get deviceCapabilitiesTitle =>
      _english ? 'Device capabilities' : '设备能力';
  String get virtualDemoFooterNote => _english
      ? 'Sample data stays the same every time and is replaced with real readings once a device is connected.'
      : '模拟数据每次展示一致，接入真实设备后自动替换为真实读数。';

  /// 「模拟体验」提示条默认文案（`widgets/device_demo_notice_banner.dart`，
  /// 设备虚拟体验页 / 运动健康模拟页共用一枚组件）。
  String get deviceDemoNoticeBanner =>
      _english ? 'Demo · sample data only' : '模拟体验 · 数据仅供演示';
  String get productDetailsTitle => _english ? 'Product details' : '商品详情';
  String gearMissingTitle(String gear) =>
      _english ? 'No ${gearShortName(gear)} yet' : '还没有${gearShortName(gear)}';
  String gearBuyTitle(String gear) =>
      _english ? 'Buy ${gearShortName(gear)}' : '购买${gearShortName(gear)}';
  String gearMissingSubtitle(String gear) => _english
      ? '${gearShortName(gear)} is not connected yet — take a look at what it does once it is.'
      : '${gearShortName(gear)}还没有接入，先看看它接入后的样子。';
  String get gearBuySubtitle => _english
      ? 'Add the device to unlock the capabilities below.'
      : '添加设备后，即可解锁以下专属能力。';
  String get notNowAction => _english ? 'Not now' : '再看看';
  String get tryDemoAction => _english ? 'Try a demo' : '虚拟体验';
  String get viewProductAction => _english ? 'View product' : '查看商品';

  /// 昵称命中服务端内容安全词表时的提示：与客户端预检、`ProfileMessageCatalog.petNameSensitive`
  /// 同一句。客户端词表只是即时反馈，服务端才是权威判定——服务端词表比本地预检更全时
  /// （或本地词表还没更新的旧版本）必须给出「改昵称」这句具体提示，而不是通用失败文案。
  String present(FirstUseFailure failure) {
    if (failure.serverCode == 'USER_PET_NAME_SENSITIVE') {
      return petNameSensitive;
    }
    return _presentKind(failure.kind);
  }

  String _presentKind(FirstUseFailureKind kind) => switch (kind) {
    FirstUseFailureKind.validation =>
      _english ? 'Check the pet information and try again' : '请检查宠物信息后重试',
    FirstUseFailureKind.unauthenticated =>
      _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
    FirstUseFailureKind.permissionDenied =>
      _english ? 'You do not have permission for this pet' : '当前账号无权操作该宠物',
    FirstUseFailureKind.invitationNotFound =>
      _english
          ? 'This pet-share invitation is invalid or expired'
          : '宠物分享邀请不存在或已失效',
    FirstUseFailureKind.shareSelf =>
      _english ? 'You cannot add a pet you shared yourself' : '不能添加自己分享的宠物',
    FirstUseFailureKind.alreadyMember =>
      _english ? 'You are already a member of this pet' : '你已经是这只宠物的成员',
    FirstUseFailureKind.petLimitReached =>
      _english ? 'You can add up to 10 pets' : '最多可添加 10 只宠物',
    FirstUseFailureKind.caregiverLimitReached =>
      _english ? 'This pet already has 10 caregivers' : '这只宠物已有 10 名分享成员',
    FirstUseFailureKind.idempotencyConflict =>
      _english ? 'The operation conflicted. Try again' : '操作冲突，请重试',
    FirstUseFailureKind.photoRecognitionInProgress =>
      _english
          ? 'Photo recognition is still in progress. Try again later'
          : '照片识别仍在进行，请稍后重试',
    FirstUseFailureKind.photoNotRecognized =>
      _english
          ? 'No pet was recognized. Try another photo or fill it in manually'
          : '未识别到宠物，请重新拍摄或手动填写',
    FirstUseFailureKind.rateLimited =>
      _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
    FirstUseFailureKind.timeout =>
      _english ? 'The request timed out. Try again' : '请求超时，请重试',
    FirstUseFailureKind.connection =>
      _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
    FirstUseFailureKind.serviceUnavailable =>
      _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
    FirstUseFailureKind.contract =>
      _english ? 'The service response could not be processed' : '服务响应异常，请稍后再试',
    FirstUseFailureKind.unsupportedPlatform =>
      _english
          ? 'This operation is unavailable on the current platform'
          : '当前平台暂不支持此操作',
    FirstUseFailureKind.sessionStorage =>
      _english
          ? 'The secure session could not be accessed'
          : '无法读取安全登录状态，请重新登录',
    FirstUseFailureKind.cancelled => '',
    FirstUseFailureKind.unknown =>
      _english ? 'Something went wrong. Try again' : '操作失败，请稍后再试',
  };
}
