import '../config/app_config.dart';
import 'nearby_store_models.dart';
import 'store_task_models.dart';

/// 门店任务（线下到店扫码核销）用户可见文案（中英双语）。
///
/// 门店名/分店/地址/服务名属于服务端下发内容，不进本目录；本目录只放
/// 客户端拼接模板与状态/流程文案（AGENTS §27）。
final class StoreTaskMessageCatalog {
  const StoreTaskMessageCatalog(this.language);

  const StoreTaskMessageCatalog.chinese() : language = AppLanguage.chinese;

  const StoreTaskMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ---------- 任务中心「到店陪它做一次」分组 ----------
  //
  // 口径（2026-09-16：任务中心改「陪它成长」后的到店分组）：这一组不是一张
  // 「线下任务清单」，而是「有哪些门店可以带它去、去了能领到什么」。分组名、
  // 卡片大标题（[taskCardTitle] 的陪伴场景）、奖励说明（[rewardNotes]）都按这个语气写；
  // 门店名/分店/地址/服务名仍是服务端下发内容，客户端只拼接。

  String get sectionTitle => _english ? 'Take it to a store' : '带它去店里';

  String get sectionHint => _english
      ? 'Any store below works: choose something it needs, finish the service, then scan the store code.'
      : '下面这些门店都可以去：选一件它需要的事，带它到店完成，结束后扫一下门店码。';

  String get sectionGrowthNote =>
      _english ? 'Each store activity can be completed once.' : '每个门店项目限一次。';

  String get sectionLoading =>
      _english ? 'Looking for stores nearby…' : '正在找可以带它去的门店…';

  String get sectionUnavailable =>
      _english ? 'Store info is not reachable right now' : '门店信息暂时打不开';

  String get retryLabel => _english ? 'Retry' : '重试';

  /// 任务卡标题（详情页 hero 与「爱心档案」任务行用）：`「极宠家」洗澡一次`。
  String taskTitle(StoreTask task) => _english
      ? 'One ${task.serviceName} at ${task.storeName}'
      : '「${task.storeName}」${task.serviceName}一次';

  /// 门店卡以陪伴场景和具体服务为标题，避免连续提问带来催促感。
  /// 已完成 / 已过期仍使用门店与服务的事实口径。
  String taskCardTitle(StoreTask task) =>
      task.isActionable ? _careTitle(task) : taskTitle(task);

  /// 按稳定机器码本地化；新服务回退到服务名，不推断医疗需求或周期。
  String _careTitle(StoreTask task) => switch (task.taskCode) {
    'store_bath_jichongjia' =>
      _english ? 'A bath for your fluffy little friend' : '洗个澡，做回香香小毛球',
    'store_consume_jichongjia' =>
      _english ? 'Pick a little surprise it will love' : '挑一份它喜欢的小惊喜',
    'store_grooming_jichongjia' =>
      _english ? 'A fresh look for today' : '今天，换个精神新造型',
    'store_deworm_jichongjia' =>
      _english ? 'Make time for parasite care' : '把驱虫护理安排好',
    'store_therapy_zhenai' =>
      _english ? 'Support its recovery, step by step' : '陪它慢慢做好康复理疗',
    'store_checkup_zhenai' =>
      _english ? 'A check-up for a little peace of mind' : '做次体检，多一份安心',
    'store_vaccine_zhenai' =>
      _english ? 'Vaccination with a vet’s guidance' : '按医生建议，做好疫苗接种',
    'store_dental_zhenai' =>
      _english ? 'A little care for those little teeth' : '小小牙齿，也要认真护理',
    _ =>
      _english
          ? 'Let’s do a ${task.serviceName} together'
          : '今天陪它去做一次${task.serviceName}吧',
  };

  /// 任务中心门店卡的「门店行」：品牌 · 分店 · 地址（缺字段逐级省略）。
  ///
  /// 卡片大标题用于陪伴场景，门店品牌必须在这一行补回来——[taskLocation]
  /// 只到分店，回答不了用户「有哪些门店可以去」。
  String taskStoreLine(StoreTask task) {
    final parts = <String>[
      if (task.storeName.isNotEmpty) task.storeName,
      if (task.storeBranchName.isNotEmpty) task.storeBranchName,
      if (task.storeAddress.isNotEmpty) task.storeAddress,
    ];
    return parts.join(' · ');
  }

  /// 「附近门店」列表行的语义标签：门店名 · 地址（缺字段逐级省略）。
  ///
  /// 门店任务行与高德商家行共用；门店名/地址都是门店数据，不做本地化。
  String nearbyStoreLine(NearbyStore store) {
    final parts = <String>[
      if (store.name.isNotEmpty) store.name,
      if (store.address.isNotEmpty) store.address,
    ];
    return parts.join(' · ');
  }

  /// 到店奖励的状态说明仅供详情页使用；列表卡只突出奖励金额。
  List<String> rewardNotes(StoreTask task) {
    if (task.isCompleted) {
      return _english
          ? const <String>[
              'Already in your account',
              'Check this entry under Furball details',
            ]
          : const <String>['奖励已经到你的账户了', '可以到「毛球明细」里看这一笔'];
    }
    if (task.isExpired) {
      return _english
          ? const <String>[
              'Missed this one',
              'An expired task can no longer be checked in',
            ]
          : const <String>['这次没来得及，下次再带它去', '过了有效期就没法核销了'];
    }
    return _english
        ? const <String>[
            'Credited right after check-in — no review needed',
            'In-store only · Furballs can be traded for benefits',
          ]
        : const <String>['核销后立刻到账，不用等审核', '到店专属奖励 · 攒下的毛球能在毛球兑换里换权益'];
  }

  /// 任务卡副标题：`天元西路店 · 南京市江宁区天元西路 88 号`（缺字段时逐级省略）。
  String taskLocation(StoreTask task) {
    final parts = <String>[
      if (task.storeBranchName.isNotEmpty) task.storeBranchName,
      if (task.storeAddress.isNotEmpty) task.storeAddress,
    ];
    return parts.join(' · ');
  }

  /// 任务卡奖励行（随状态变化）。
  String taskRewardLine(StoreTask task) {
    if (task.isCompleted) {
      return _english
          ? '+${task.grantedPoints} Furballs credited'
          : '+${task.grantedPoints} 毛球已到账';
    }
    if (task.isExpired) {
      return _english ? 'Task expired' : '任务已过期';
    }
    return _english
        ? 'Earn ${task.rewardPoints} Furballs'
        : '完成可得 ${task.rewardPoints} 毛球';
  }

  /// 任务卡右侧动作：线下任务没有「领取」，统一是「去看看」。
  String get chipAvailable => _english ? 'Take a look' : '去看看';
  String get chipAccepted => _english ? 'Take a look' : '去看看';
  String get chipCompleted => _english ? 'Completed' : '已完成';
  String get chipExpired => _english ? 'Expired' : '已过期';
  String get chipUnknown => _english ? 'Unavailable' : '不可参与';

  String chipLabel(StoreTask task) => switch (task.status) {
    StoreTaskStatus.available => chipAvailable,
    StoreTaskStatus.accepted => chipAccepted,
    StoreTaskStatus.completed => chipCompleted,
    StoreTaskStatus.expired => chipExpired,
    StoreTaskStatus.unknown => chipUnknown,
  };

  // ---------- 门店详情页（陪它去店里） ----------

  String get detailPageTitle => _english ? 'Visiting the store' : '陪它去店里';

  /// 详情页顶栏返回键的无障碍语义（中文「返回任务列表」，英文按 `Back to` 语序）。
  String get detailBackSemantic =>
      _english ? 'Back to the task list' : '返回任务列表';

  // 详情页状态胶囊：描述「任务当前处于哪一步」，与卡片上的动作文案分开。
  String get statusAvailable => _english ? 'Available' : '可参与';
  String get statusAccepted => _english ? 'In progress' : '进行中';
  String get statusCompleted => _english ? 'Completed' : '已完成';
  String get statusExpired => _english ? 'Expired' : '已过期';
  String get statusUnknown => _english ? 'Unavailable' : '不可参与';

  String statusLabel(StoreTask task) => switch (task.status) {
    StoreTaskStatus.available => statusAvailable,
    StoreTaskStatus.accepted => statusAccepted,
    StoreTaskStatus.completed => statusCompleted,
    StoreTaskStatus.expired => statusExpired,
    StoreTaskStatus.unknown => statusUnknown,
  };

  /// 任务介绍：按稳定机器码给出到店内容说明；服务端新增任务未命中时
  /// 回退到「门店 + 服务」通用模板，不展示空白介绍。
  String taskIntro(StoreTask task) => switch (task.taskCode) {
    'store_bath_jichongjia' =>
      _english
          ? 'Book a bath at Jichongjia and bring your pet in. Staff will finish the wash, blow-dry and basic care, then show you the store check-in code.'
          : '带毛球到「极宠家」天元西路店洗一次澡：前台登记后由店员完成洗浴、吹干与基础护理，服务结束后出示门店核销码。',
    'store_consume_jichongjia' =>
      _english
          ? 'Spend once at Jichongjia (any product or service counts) and complete the check-in at the counter.'
          : '在「极宠家」任意消费一次（宠物用品、零食或到店服务均可），结账后在收银台完成核销。',
    'store_grooming_jichongjia' =>
      _english
          ? 'Let the groomer style your pet at Jichongjia: trim, coat care and finishing touches.'
          : '在「极宠家」做一次美容造型：修剪、洗护造型与细节打理，适合换季或拍照前整理毛发。',
    'store_deworm_jichongjia' =>
      _english
          ? 'Get in-store deworming care at Jichongjia: the staff records the pet weight and applies the right dose.'
          : '在「极宠家」做一次驱虫护理：店员按体重选择剂量并现场完成体外/体内驱虫，登记后可预约下次时间。',
    'store_therapy_zhenai' =>
      _english
          ? 'Take your pet to Zhenai Pet Hospital for one therapy session (laser or rehabilitation) arranged by the vet.'
          : '带毛球到「珍爱宠物医院」做一次理疗：由医生评估后安排激光或康复理疗，适合术后恢复与关节养护。',
    'store_checkup_zhenai' =>
      _english
          ? 'One annual health check-up at Zhenai Pet Hospital: physical exam, blood routine and basic imaging.'
          : '在「珍爱宠物医院」做一次年度体检：基础体格检查、血常规与常规影像，医生会给出日常照护建议。',
    'store_vaccine_zhenai' =>
      _english
          ? 'One vaccination at Zhenai Pet Hospital, with the vet confirming the schedule before the shot.'
          : '在「珍爱宠物医院」接种一次疫苗：医生核对免疫记录后完成接种，并登记下一针时间。',
    'store_dental_zhenai' =>
      _english
          ? 'One dental cleaning at Zhenai Pet Hospital to remove tartar and check oral health.'
          : '在「珍爱宠物医院」做一次洗牙护理：清除牙结石、检查口腔状况，并给出日常刷牙建议。',
    _ =>
      _english
          ? 'Finish the ${task.serviceName} service at ${task.storeName}, then scan the store check-in code.'
          : '带毛球到「${task.storeName}」完成${task.serviceName}服务，服务结束后扫描门店核销码即可领取奖励。',
  };

  String get detailIntroTitle => _english ? 'How to do it' : '陪它这样做';
  String get detailAddressLabel => _english ? 'Address' : '地址';
  String get detailLocationTitle => _english ? 'Store location' : '门店位置';
  String get detailServiceLabel => _english ? 'Service' : '服务';

  /// 奖励标签：详情页奖励行与门店弹层三列指标共用。
  ///
  /// 英文必须短：320 宽屏上详情页奖励行还要摆下数值与 [pointsUnit]，门店弹层的
  /// 三列指标每列只剩约 90dp——「Reward in store」正好卡在省略号边缘。
  String get detailRewardLabel => _english ? 'Reward' : '到店能领';
  String get detailValidityLabel => _english ? 'Valid until' : '有效期';
  String get detailValidityUnlimited => _english ? 'No deadline' : '长期有效';
  String get detailStoreValueFallback => _english ? 'In-store service' : '到店服务';

  String detailRewardValue(StoreTask task) =>
      _english ? '+${task.rewardPoints} Furballs' : '+${task.rewardPoints} 毛球';

  /// 毛球单位：详情页奖励行把数值与单位拆成两个 `Text`（数字走圆体大字），
  /// 单位单独取值，不在页面里硬编码。
  String get pointsUnit => _english ? 'Furballs' : '毛球';

  /// 有效期展示：仅到日，避免用户误读为「当天 00:00 失效」。
  String detailValidityValue(StoreTask task) {
    final expires = task.expiresAtUtc;
    if (expires == null) return detailValidityUnlimited;
    final local = expires.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    final date = '${local.year}-${two(local.month)}-${two(local.day)}';
    return _english ? 'Before $date' : '$date 前有效';
  }

  String get detailFlowTitle => _english ? 'At the store' : '到店怎么做';

  String get detailStepVisitTitle => _english ? 'Finish the service' : '到店做完服务';
  String get detailStepVisitBody => _english
      ? 'Bring it in and get the service done properly.'
      : '带它到店，把服务好好做完。';

  /// 流程卡第 2 步名称：与底部主按钮「扫码核销」区分，避免同屏重复。
  String get detailStepScanTitle => _english ? 'Scan the store code' : '扫门店的码';
  String get detailStepScanBody => _english
      ? 'Scan the store QR code and the reward lands automatically.'
      : '扫一下门店的二维码，奖励自动入账。';

  String get detailNote => _english
      ? 'The check-in code is provided by the store. Do not share the code with others.'
      : '核销码由门店提供，请勿转发他人，以免奖励被冒领。';

  // ---------- 「查看门店」底部弹层 ----------

  /// 详情页门店位置卡的动作：点开弹层看门店信息、导航与扫码核销。
  String get viewStoreAction => _english ? 'View store' : '查看门店';

  String get storeSheetCallAction => _english ? 'Call to book' : '电话预约';
  String get storeSheetNoPhoneHint =>
      _english ? 'No phone number provided' : '门店暂未提供电话';

  /// 门店电话行：多个号码用「 / 」连接（高德门店数据里常见主号 + 手机）。
  String storeSheetPhoneValue(List<String> phones) =>
      phones.isEmpty ? storeSheetNoPhoneHint : phones.join(' / ');

  /// 门店信息卡里「电话」那一行的标签。
  ///
  /// 用户口径 2026-10-22：「电话文案需要放在信息里面一起」——电话不再单独占一行，
  /// 作为门店资料的一条（与营业时间 / 分类 / 人均同款）。
  String get storeSheetPhoneLabel => _english ? 'Phone' : '电话';

  // ---------- 附近商家（高德周边检索）口径 ----------

  /// 门店任务弹层展示「服务 / 到店能领 / 有效期」；纯附近商家展示这三项。
  String get storeSheetDistanceLabel => _english ? 'Distance' : '距离';
  String get storeSheetRatingLabel => _english ? 'Rating' : '评分';
  String get storeSheetOpenTimeLabel => _english ? 'Hours' : '营业时间';

  /// 门店资料缺失时的占位（保留三列网格，避免状态切换时布局跳动，AGENTS §22）。
  ///
  /// 只用于营业时间这类**文本**资料；距离 / 评分等数值已改为「0 + 单位」。
  String get storeSheetMetricFallback => '—';

  String storeSheetDistanceValue(double meters) => meters < 1000
      ? (_english ? '${meters.round()} m' : '${meters.round()} 米')
      : (_english
            ? '${(meters / 1000).toStringAsFixed(1)} km'
            : '${(meters / 1000).toStringAsFixed(1)} 公里');

  /// 高德评分展示（保留一位小数）。
  String storeSheetRatingValue(double rating) => rating.toStringAsFixed(1);

  /// 门店补充资料：分类（含高德标签）/ 商圈 / 人均 / 优惠。
  String get storeSheetCategoryLabel => _english ? 'Category' : '分类';
  String get storeSheetBusinessAreaLabel => _english ? 'Area' : '商圈';
  String get storeSheetCostLabel => _english ? 'Average cost' : '人均';
  String get storeSheetDealsLabel => _english ? 'Deals' : '优惠';

  /// 分类行：分类叶子节点在前，高德标签跟在后（用「 · 」连接）。
  String storeSheetCategoryValue(String category, List<String> tags) {
    final parts = <String>[
      if (category.isNotEmpty) category,
      ...tags.where((tag) => tag != category),
    ];
    return parts.join(' · ');
  }

  /// 人均消费：整数不补小数位（高德常见 `"50.00"`）。
  String storeSheetCostValue(double cost) {
    final rounded = cost.roundToDouble();
    final value = cost == rounded ? '${cost.round()}' : cost.toStringAsFixed(1);
    return _english ? '¥$value per person' : '¥$value/人';
  }

  /// 优惠行：团购与优惠券分开报数，只在有数据时出现。
  String storeSheetDealsValue(int groupbuyCount, int discountCount) {
    final parts = <String>[
      if (groupbuyCount > 0)
        _english ? '$groupbuyCount group deals' : '团购 $groupbuyCount',
      if (discountCount > 0)
        _english ? '$discountCount coupons' : '优惠券 $discountCount',
    ];
    return parts.join(' · ');
  }

  /// 门店相册区标题。
  String get storeSheetPhotosLabel => _english ? 'Store photos' : '门店照片';

  String get callConfirmAction => _english ? 'Call' : '拨打';

  /// 号码行上的主号 / 副号标签（列表第一个是主号，其余是副号）。
  String get callPrimaryLabel => _english ? 'Primary' : '主号';
  String get callSecondaryLabel => _english ? 'Secondary' : '副号';

  String get storeCallFailed =>
      _english ? 'Unable to open the dialer. Try again.' : '暂时无法打开拨号，请稍后重试';
  String get storeSheetTitle => _english ? 'Store info' : '门店信息';
  String get storeSheetNavigateAction =>
      _english ? 'Choose navigation' : '选择导航';
  String get storeSheetScanAction => _english ? 'Scan & check in' : '扫码核销';

  /// 弹层里门店未下发坐标时的兜底提示（导航按钮转禁用态）。
  String get storeSheetNoLocationHint =>
      _english ? 'This store has no navigation coordinates yet' : '门店暂未提供导航坐标';

  // ---------- 电话预约之后的「记下到店时间」（用户口径 2026-09-22） ----------
  //
  // 拨号盘不返回任何结果（打没打通、约没约上都不知道），所以约好时间这件事只能
  // 请用户自己说一句：拨打之后弹层就地多出一行引导，用户填哪天几点，写进提醒，
  // 到日子在「陪他成长」的护理卡 / 动作学习备忘录上出现。

  /// 还没拨号时的常驻次级入口（用户可能已经到店谈好、或者门店没留电话）。
  String get storeSheetBookAction =>
      _english ? 'Note the appointment time' : '记下预约时间';

  /// 常驻入口下的一句话说明。
  String get storeSheetBookHint => _english
      ? 'Save the day and time you agreed on and we will remind you'
      : '写下哪天几点，到日子提醒你';

  /// 拨号之后的引导抬头（用户回到 App 时看到的就是这一句）。
  String get storeSheetBookPrompt =>
      _english ? 'Call finished? Save the time' : '电话打完了？把时间记下来';

  /// 拨打中/拨出后主按钮的短暂禁用说明。
  String get storeSheetBookingInProgress => _english ? 'Saving…' : '正在记录…';

  /// 写入成功后在弹层里留下的那一行：`已记下 10月1日 10:00 · 极宠家`。
  String storeSheetBooked(String line) =>
      _english ? 'Saved · $line' : '已记下 $line';

  /// 已记下之后还能改时间。
  String get storeSheetBookChange => _english ? 'Change time' : '改时间';

  /// 写入失败（回滚已在 Notifier 里做过，这里只提示）。
  String get storeSheetBookFailed =>
      _english ? 'Could not save that. Try again.' : '这条没记上，请重试';

  /// 「哪天 + 几点」弹层的标题。
  String get storeSheetBookTitle => _english ? 'Appointment time' : '预约到店时间';

  /// 弹层里那行「到日子去哪儿看」的说明，说明记录落到了哪里。
  String get storeSheetBookWhere =>
      _english ? 'It will show up on the care card on the day' : '到日子会出现在陪你成长里';

  // ---------- 门店位置导航 ----------

  String get navigateAction => _english ? 'Navigate' : '导航';
  String get navigateSheetTitle => _english ? 'Choose a map app' : '选择导航地图';
  String get navigateAppUnavailable =>
      _english ? 'No navigation app found on this device' : '未检测到可用的地图 App';
  String get navigateFailed =>
      _english ? 'Could not open the map app. Try again' : '打开地图失败，请稍后重试';

  // ---------- 扫码签到页 ----------

  String get scanPageTitle => _english ? 'Scan & check in' : '扫码核销';
  String scanSubtitle(StoreTask task) => _english
      ? '${task.serviceName} · ${task.storeName}'
      : '${task.storeName} · ${task.serviceName}';
  String get scanHint => _english
      ? 'Place the store check-in code inside the frame'
      : '将门店核销二维码放入框内';
  String get scanVerifying => _english ? 'Checking in…' : '核销中…';
  String get scanInvalidTitle =>
      _english ? 'Not a store check-in code' : '这不是门店核销码';
  String get scanInvalidHint => _english
      ? 'Scan the check-in code shown by the store.'
      : '请扫描门店收银台/前台展示的核销二维码。';
  String get scanRescan => _english ? 'Scan again' : '重新扫描';
  String get scanCloseSemantic => _english ? 'Close scanner' : '关闭扫码';

  // ---------- 核销完成反馈弹窗 ----------

  String get rewardDialogTitle => _english ? 'Done together' : '这次陪它做完了';

  String rewardDialogPoints(int points) =>
      _english ? '+$points Furballs' : '+$points 毛球';

  /// 幂等回放（此前已核销）时展示「已到账 N 毛球」而不是「+N 毛球」，
  /// 避免与「该任务此前已核销」的说明互相矛盾（让人以为刚又发了一次）。
  String rewardDialogPointsAlready(int points) =>
      _english ? '$points Furballs credited' : '已到账 $points 毛球';

  String get rewardDialogBody => _english
      ? 'Thanks for bringing it in. The reward is already in your account.'
      : '谢谢带它到店，毛球已经放进你的账户。';

  String get rewardDialogAlreadyVerified => _english
      ? 'This task was already checked in; the reward is in your account.'
      : '该任务此前已核销，奖励已到账。';

  String get rewardDialogStoreLabel => _english ? 'Store' : '去的门店';
  String get rewardDialogServiceLabel => _english ? 'Service' : '做的服务';
  String get rewardDialogBalanceLabel => _english ? 'Furball balance' : '毛球余额';
  String get rewardDialogDone => _english ? 'Great' : '收下奖励';

  // ---------- 失败文案 ----------

  /// 未登录/网络类失败统一文案；[StoreTaskFailureKind.cancelled] 不展示文案。
  String get failureNetwork =>
      _english ? 'Network is unstable. Try again later' : '网络开小差了，请稍后重试';
  String get failureNotFound =>
      _english ? 'This store task is no longer available' : '任务不存在或已下线';
  String get failureStateConflict => _english
      ? 'Task status changed, please refresh the task list'
      : '任务状态已变化，请返回任务列表刷新';
  String get failureExpired => _english ? 'Task expired' : '任务已过期';
  String get failureInvalidQr => _english
      ? 'Invalid check-in code. Make sure it belongs to this store.'
      : '核销码无效，请确认扫描的是该门店的核销二维码';
  String get failureIdempotencyConflict =>
      _english ? 'Duplicate request. Retry later' : '请求重复，请稍后重试';
  String get failureUnauthenticated =>
      _english ? 'Your session has expired. Sign in again' : '登录已过期，请重新登录';
  String get failureRateLimited =>
      _english ? 'Too many attempts. Try again later' : '操作太频繁，请稍后重试';
  String get failureContract => _english
      ? 'Unexpected server response. Try again later'
      : '服务返回数据异常，请稍后重试';

  /// 失败分类 → 用户可见文案；[StoreTaskFailureKind.cancelled] 无需提示返回 null
  /// （页面据此静默处理，不弹 toast）。
  String? failureMessage(StoreTaskFailureKind kind) => switch (kind) {
    StoreTaskFailureKind.cancelled => null,
    StoreTaskFailureKind.notFound => failureNotFound,
    StoreTaskFailureKind.stateConflict => failureStateConflict,
    StoreTaskFailureKind.expired => failureExpired,
    StoreTaskFailureKind.invalidQr => failureInvalidQr,
    StoreTaskFailureKind.idempotencyConflict => failureIdempotencyConflict,
    StoreTaskFailureKind.unauthenticated => failureUnauthenticated,
    StoreTaskFailureKind.rateLimited => failureRateLimited,
    StoreTaskFailureKind.contract => failureContract,
    StoreTaskFailureKind.serviceUnavailable ||
    StoreTaskFailureKind.timeout ||
    StoreTaskFailureKind.connection ||
    StoreTaskFailureKind.other => failureNetwork,
  };
}
