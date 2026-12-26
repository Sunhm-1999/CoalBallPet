import '../config/app_config.dart';
import 'pet_care_models.dart';

final class PetCareMessageCatalog {
  const PetCareMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get sectionTitle => _english ? 'Daily care plan' : '专属护理方案';
  String sectionHint(String petName, String breed) {
    if (_english) {
      return 'A practical plan for ${petName.isEmpty ? 'your pet' : petName}';
    }
    final owner = petName.isEmpty ? '这只宠物' : petName;
    final breedPrefix = breed == '宠物' || breed == petName ? '' : breed;
    return '$owner的$breedPrefix护理重点';
  }

  String get detailTitle => _english ? 'Care details' : '护理详情';

  /// 护理详情页顶栏返回键的无障碍语义（返回任务中心的「日常护理」分组，
  /// 目标分组名沿用 `OrdersMessageCatalog.taskCenterCareCategory` 的英文 `Daily care`）。
  String get detailBackSemantic => _english ? 'Back to Daily care' : '返回日常护理';
  String get bathRecordsTitle => _english ? 'Bath history' : '洗澡记录';
  String get bathRecordCountLabel => _english ? 'Total baths' : '累计洗澡次数';
  String bathRecordCount(int count) => _english ? '$count baths' : '$count 次';
  String get bathHistoryTitle => _english ? 'Recorded baths' : '历史洗澡记录';
  String get latestBathRecord => _english ? 'Latest bath' : '最近一次';
  String get goBathAction => _english ? 'Start bathing' : '去洗澡';
  String get bathRecordEmpty => _english ? 'No bath records yet' : '还没有洗澡记录';
  String get bathRecordsUnavailable =>
      _english ? 'Bath history is unavailable' : '洗澡记录暂时打不开';
  String bathRating(int rating) => _english ? '$rating / 5' : '$rating 星';

  /// 洗澡记录里「评价这次服务」的入口。
  String get bathRateAction => _english ? 'Rate this visit' : '评价这次服务';

  /// 评价弹层标题与说明。
  String get bathRateTitle => _english ? 'How was this bath?' : '这次洗护怎么样？';

  String get bathRateHint => _english
      ? 'Tap a star — it helps us care for your pet better.'
      : '点星星打分，帮我们把它照顾得更好。';

  String bathRateStarSemantic(int rating) =>
      _english ? '$rating stars' : '$rating 星';

  String get bathRateDone => _english ? 'Thanks — rating saved' : '评价已记录，谢谢';

  String get bathRateCancel => _english ? 'Not now' : '先不评价';
  String get lastCareLabel => _english ? 'Last done' : '上次护理';
  String get noCareRecord => _english ? 'No record yet' : '还没有记录';
  String lastCareDate(DateTime time) => _english
      ? '${time.year}/${time.month}/${time.day}'
      : '${time.year}年${time.month}月${time.day}日';

  String get manualRecord => _english ? 'Add record' : '手动记录';

  /// 手动记录的**护理项选择层**标题：通用入口（「日常护理」分签宠物卡上的
  /// 「已经做过了？手动记一次」）没有具体护理项时先问这一句。
  String get manualRecordKindTitle =>
      _english ? 'Which care did you just do?' : '记哪一项护理？';

  /// 手动记录日历的标题（用户口径 2026-10-12，附截图红框）：标题下方那句
  /// 「请选择毛孩子上一次……的时间，记不清时选大致日期即可」提示文案已去掉，
  /// 六类护理共用同一口径。
  String recordDateTitle(PetCareKind kind) => _english
      ? 'Last ${_recordActionLabel(kind)} date'
      : '选择上次${_recordActionLabel(kind)}时间';

  /// 手动记录日历底部那颗确认按钮（用户口径 2026-10-14）：点日期只改选中态，
  /// 按它才写入记录。
  String get recordDateConfirm => _english ? 'Confirm' : '确认记录';

  /// 日期格读屏文案里的护理项短名（「洗澡 / 梳毛 / 耳部 / 口腔 / 指甲 / 驱虫」）。
  ///
  /// 与 [careKindLabel] 的分工：那条是正文里的完整展示名（「梳毛去浮毛」「指甲与
  /// 脚垫护理」），日期格的读屏文案要在一句里并排放好几个项目，用短名才读得顺
  /// （见 AGENTS §30）。
  String careCalendarKindLabel(PetCareKind kind) => switch (kind) {
    PetCareKind.bath => _english ? 'Bath' : '洗澡',
    PetCareKind.brushing => _english ? 'Brush' : '梳毛',
    PetCareKind.ears => _english ? 'Ears' : '耳部',
    PetCareKind.dental => _english ? 'Teeth' : '口腔',
    PetCareKind.nails => _english ? 'Nails' : '指甲',
    PetCareKind.deworming => _english ? 'Deworm' : '驱虫',
  };

  /// 手动记录日历日期格的读屏文案：记过护理的日子补上是哪几项（「10月7日，已记录
  /// 洗澡、梳毛」），看不见圆点颜色的用户也能知道这天做过什么。
  String careCalendarDayLabel(DateTime date, List<PetCareKind> kinds) {
    final base = lastCareDate(date);
    if (kinds.isEmpty) return base;
    final names = kinds.map(careCalendarKindLabel).join(_english ? ', ' : '、');
    return _english ? '$base, recorded: $names' : '$base，已记录$names';
  }

  String calendarMonthTitle(int year, int month) =>
      _english ? '$year/$month' : '$year 年 $month 月';
  List<String> get weekdays => _english
      ? const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
      : const ['日', '一', '二', '三', '四', '五', '六'];

  /// 护理项标题行尾那枚「该护理了」提醒（用户口径 2026-10-13，附截图红框）：
  /// 距上次护理超过建议周期（见 `PetCareKindCadence.remindAfterDays`）时，用宠物
  /// 的第一人称提醒主人，比干巴巴的「已超期」更像这只毛孩子在说话。
  String get careDueBadge => _english ? 'I need care!' : '我需要被护理啦';

  String get recordFailed =>
      _english ? 'Could not save. Try again.' : '护理记录保存失败，请重试';

  /// 记录成功弹窗的标题：`记录成功`（2026-11-25 用户口径：记录成功统一中部弹窗）。
  String get recordSaved => _english ? 'Record saved' : '记录成功';

  /// 记录成功弹窗的正文：`已记录 10 月 29 日的洗澡`。
  String recordSavedMessage(PetCareKind kind, DateTime day) => _english
      ? 'Logged ${careKindLabel(kind)} on ${lastCareDate(day)}'
      : '已记录${lastCareDate(day)}的${careKindLabel(kind)}';

  /// 记录成功弹窗的主按钮：`好的`。
  String get recordSavedConfirm => _english ? 'OK' : '好的';
  String get knowledgeTitle => _english ? 'How to care' : '应该怎么做';
  String nearbyStores(PetCareKind kind) => _english
      ? 'Nearby ${careKindLabel(kind)} services'
      : '附近支持${careKindLabel(kind)}的门店';
  String get nearbyStoreHint => _english
      ? 'Select a store to call, navigate or scan.'
      : '查看门店，可电话预约、导航或到店扫码';
  String get locatingStores => _english ? 'Locating you…' : '正在获取位置…';
  String get locateStores => _english ? 'Find nearby' : '查询附近';
  String get locationUnavailable => _english
      ? 'Location unavailable. Tap "Find nearby" to retry.'
      : '未取得定位，点「查询附近」再试一次';
  String get locationSorted =>
      _english ? 'Stores sorted by distance' : '已按距离由近到远排列';
  String storeDistance(double meters) => _english
      ? 'About ${(meters / 1000).toStringAsFixed(1)} km away'
      : '距你约 ${(meters / 1000).toStringAsFixed(1)} 公里';
  String get nearbyStoreLoading => _english ? 'Loading stores…' : '正在查找附近门店…';
  String nearbyStoreEmpty(PetCareKind kind) => _english
      ? 'No nearby stores support ${careKindLabel(kind)}'
      : '附近暂无支持${careKindLabel(kind)}的门店';
  String get nearbyPartnerStoresTitle =>
      _english ? 'Selected partner stores' : '严选合作门店';
  String get nearbyPartnerStoreEmpty =>
      _english ? 'No partner stores yet' : '暂无合作门店';
  String get nearbyStoreUnavailable =>
      _english ? 'Stores are temporarily unavailable' : '门店信息暂时打不开';

  /// 「附近门店」底部悬浮条（用户口径 2026-10-27：这个小模块改成底部悬浮）的
  /// 读屏文案：模块名 + 第二行那句话（最近门店 / 加载中 / 空态），末尾补上
  /// 「点开看完整名单」的动作提示——条上那两行字对读屏合并成一句读。
  String nearbyStoresBarSemantic(String title, String detail) => _english
      ? '$title. $detail. Tap to see the full list.'
      : '$title，$detail，点开查看完整名单';

  /// 底部悬浮条上那行**短标题**（2026-10-27 字号整体 +2 之后另立）。
  ///
  /// 条上不再写 [nearbyStores] 那句完整的「附近支持指甲与脚垫护理的门店」：16dp 下
  /// 它在 360dp 宽的机型上会被省略号切掉，而这一页本来就是某一项护理的详情，条上只
  /// 需要说「这是附近门店」。完整标题留给点开的弹层表头与读屏（见 [nearbyStoresBarSemantic]）。
  String get nearbyStoresBarTitle => _english ? 'Nearby stores' : '附近门店';

  /// 「附近门店」弹层右上角关闭键的提示文案（与其它弹层的关闭图标同口径）。
  String get nearbyStoresClose => _english ? 'Close' : '关闭';

  /// 门店来源说明：高德只补展示资料，合作与服务口径均以平台门店为准。
  String get nearbyStoreSourceNote => _english
      ? 'Partner store info is curated by Meiqiu Pet; confirm services with the store.'
      : '门店信息来自煤球宠物合作门店，实际服务以门店为准';
  String get retry => _english ? 'Retry' : '重试';
  String get verifiedRecord => _english ? 'Store verified' : '门店核销记录';
  String get manualRecordSource => _english ? 'Manual record' : '手动记录';

  /// 护理项的展示名（护理详情、附近门店与宠物档案共用同一条口径）。
  String careKindLabel(PetCareKind kind) => switch (kind) {
    PetCareKind.bath => _english ? 'bathing' : '洗澡',
    PetCareKind.brushing => _english ? 'coat brushing' : '梳毛去浮毛',
    PetCareKind.ears => _english ? 'ear cleaning' : '耳部清洁',
    PetCareKind.dental => _english ? 'dental care' : '口腔护理',
    PetCareKind.nails => _english ? 'nail and paw care' : '指甲与脚垫护理',
    PetCareKind.deworming => _english ? 'parasite prevention' : '驱虫护理',
  };

  String _recordActionLabel(PetCareKind kind) => switch (kind) {
    PetCareKind.bath => _english ? 'bathing' : '洗澡',
    PetCareKind.brushing => _english ? 'coat brushing' : '梳毛',
    PetCareKind.ears => _english ? 'ear cleaning' : '耳部清洁',
    PetCareKind.dental => _english ? 'dental care' : '口腔护理',
    PetCareKind.nails => _english ? 'nail care' : '指甲修剪',
    PetCareKind.deworming => _english ? 'parasite prevention' : '驱虫',
  };

  String breedLabel(String? breed) {
    final value = breed?.trim() ?? '';
    if (value.isEmpty) return _english ? 'pet' : '宠物';
    return value;
  }

  List<PetCarePlanItem> planFor(String? breed) {
    final normalized = breed?.trim().toLowerCase() ?? '';
    final husky = normalized.contains('哈士奇') || normalized.contains('husky');
    return husky ? _huskyPlan : _dogPlan;
  }

  List<PetCarePlanItem> get _huskyPlan => <PetCarePlanItem>[
    PetCarePlanItem(
      kind: PetCareKind.bath,
      title: _english ? 'Bathing' : '洗澡护理',
      summary: _english
          ? 'Protect the double coat and skin barrier'
          : '保护双层被毛和皮肤屏障',
      cadence: _english ? 'Every 4-6 weeks' : '建议每 4-6 周',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'Before the bath' : '洗前准备',
          body: _english
              ? 'Brush out loose undercoat and tangles first. Check the skin for redness, scabs, or hot spots.'
              : '先把浮毛和打结处彻底梳开，同时检查皮肤有没有发红、结痂或湿疹。哈士奇双层毛遇水后更难拆结，不能跳过这一步。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'During the bath' : '正确清洗',
          body: _english
              ? 'Use lukewarm water and dog shampoo. Work with the coat and rinse until the water runs completely clear.'
              : '使用温水和犬用温和香波，顺着毛发生长方向揉洗。避开眼耳，冲到水完全清澈，避免香波残留刺激皮肤。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Dry completely' : '彻底吹干',
          body: _english
              ? 'Press out water with a towel, then dry the undercoat with cool or warm air. Never leave the dense coat damp.'
              : '毛巾按压吸水后，用低温或暖风分层吹到绒毛根部完全干燥。双层毛长期潮湿容易产生异味和皮肤问题。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Avoid' : '需要避免',
          body: _english
              ? 'Do not shave the double coat or bathe too frequently unless advised by a veterinarian.'
              : '不要剃光双层被毛，也不要为了掉毛频繁洗澡。出现持续瘙痒、皮屑或异味时应先咨询兽医。',
        ),
      ],
    ),
    PetCarePlanItem(
      kind: PetCareKind.brushing,
      title: _english ? 'Coat brushing' : '梳毛去浮毛',
      summary: _english ? 'Manage heavy seasonal shedding' : '重点应对换毛季大量掉毛',
      cadence: _english
          ? '2-3 times weekly; daily when shedding'
          : '平时每周 2-3 次，换毛季每天',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'Layer by layer' : '分层梳理',
          body: _english
              ? 'Use a pin brush first, then an undercoat rake in the direction of coat growth.'
              : '先用针梳打开外层毛，再用底毛耙顺着毛发生长方向分区梳理，腋下、裤毛和尾根要轻柔。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Stop when sore' : '观察皮肤',
          body: _english
              ? 'Stop if the skin becomes red or your dog shows pain.'
              : '不要反复刮同一处；皮肤发红、疼痛或出现局部秃毛时立即停止，并排查皮肤问题。',
        ),
      ],
    ),
    PetCarePlanItem(
      kind: PetCareKind.ears,
      title: _english ? 'Ear care' : '耳部清洁',
      summary: _english ? 'Keep upright ears clean and dry' : '立耳也要保持干燥洁净',
      cadence: _english ? 'Check weekly; clean as needed' : '每周检查，按需清洁',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'How to clean' : '清洁方法',
          body: _english
              ? 'Use a pet ear cleanser on the visible ear canal, massage the base, and wipe away loosened debris.'
              : '使用宠物专用洗耳液，轻揉耳根后让它甩头，再擦掉外耳可见污物。棉签不要深入耳道。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Seek help' : '异常信号',
          body: _english
              ? 'Odor, dark discharge, frequent scratching, or head shaking needs veterinary advice.'
              : '明显异味、深色分泌物、频繁抓耳或甩头不是普通耳垢，应及时就医。',
        ),
      ],
    ),
    PetCarePlanItem(
      kind: PetCareKind.dental,
      title: _english ? 'Dental care' : '口腔护理',
      summary: _english ? 'Reduce plaque and bad breath' : '减少牙菌斑和口腔异味',
      cadence: _english
          ? 'Brush daily, at least 3 times weekly'
          : '尽量每天，至少每周 3 次',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'Build a habit' : '建立习惯',
          body: _english
              ? 'Introduce dog toothpaste gradually, then brush the outer tooth surfaces with a soft pet toothbrush.'
              : '先让它适应犬用牙膏味道，再用软毛宠物牙刷重点刷牙齿外侧与后槽牙。不可使用人用牙膏。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Professional checks' : '专业检查',
          body: _english
              ? 'Bleeding gums, loose teeth, or persistent odor requires a veterinary dental exam.'
              : '牙龈出血、牙齿松动或长期口臭时，需要兽医进行口腔检查，不能只靠洁牙零食处理。',
        ),
      ],
    ),
    PetCarePlanItem(
      kind: PetCareKind.nails,
      title: _english ? 'Nails and paws' : '指甲与脚垫',
      summary: _english
          ? 'Support active paws and joint posture'
          : '保护运动量大的脚掌与步态',
      cadence: _english ? 'Check every 2 weeks' : '每 2 周检查一次',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'Trim safely' : '安全修剪',
          body: _english
              ? 'Trim small amounts and avoid the quick. Keep paw hair level with the pads.'
              : '每次少量修剪，避开血线；脚底毛修到与脚垫齐平，减少打滑和藏污。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'After walks' : '外出后检查',
          body: _english
              ? 'Check for cracks, burns, ice, stones, and grass seeds after exercise.'
              : '运动后检查脚垫裂口、烫伤、小石子和草籽；夏季先用手背测试地面温度。',
        ),
      ],
    ),
    PetCarePlanItem(
      kind: PetCareKind.deworming,
      title: _english ? 'Parasite prevention' : '驱虫护理',
      summary: _english
          ? 'Match prevention to outdoor exposure'
          : '根据外出与环境风险安排',
      cadence: _english
          ? 'Follow product and veterinary guidance'
          : '按药品说明与兽医建议',
      sections: <PetCareKnowledgeSection>[
        PetCareKnowledgeSection(
          title: _english ? 'Stay on schedule' : '按计划使用',
          body: _english
              ? 'Choose weight-appropriate products with your veterinarian and record every dose.'
              : '根据体重、年龄和生活环境由兽医选择体内外驱虫方案，每次使用后记录日期，避免漏用或重复用药。',
        ),
        PetCareKnowledgeSection(
          title: _english ? 'Outdoor checks' : '户外风险',
          body: _english
              ? 'After grass or woodland walks, inspect the ears, neck, armpits, and toes for ticks.'
              : '哈士奇外出活动多，草地或林地回家后重点检查耳后、颈部、腋下和趾缝是否有蜱虫。',
        ),
      ],
    ),
  ];

  List<PetCarePlanItem> get _dogPlan => <PetCarePlanItem>[
    for (final item in _huskyPlan)
      PetCarePlanItem(
        kind: item.kind,
        title: item.title,
        summary: switch (item.kind) {
          PetCareKind.bath =>
            _english ? 'Keep skin and coat clean' : '维护皮肤和被毛清洁',
          PetCareKind.brushing =>
            _english ? 'Reduce loose hair and tangles' : '减少浮毛和打结',
          _ => item.summary,
        },
        cadence: item.cadence,
        sections: <PetCareKnowledgeSection>[
          for (final section in item.sections)
            PetCareKnowledgeSection(
              title: section.title,
              body: section.body
                  .replaceAll('哈士奇双层毛', '长毛或双层毛')
                  .replaceAll('双层毛长期潮湿', '被毛长期潮湿')
                  .replaceAll('不要剃光双层被毛', '不要随意剃光被毛')
                  .replaceAll('哈士奇外出活动多', '经常外出的宠物')
                  .replaceAll('the double coat', 'the coat')
                  .replaceAll('the dense coat', 'the coat'),
            ),
        ],
      ),
  ];
}
