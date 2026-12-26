/// UGC 文本客户端预检的共用口径：文本归一化 + 关键词命中 + **短展示名词库**。
///
/// 职责边界：客户端只在**提交 / 上传前**做一次预检，拦住明显违规的内容并给用户
/// 即时反馈，避免白跑一次请求；真正的判定仍由服务端执行（词库 + 语义审核）。
/// 因此「未命中」不代表内容合规，本文件不是安全边界。
///
/// 为什么归一化要收敛到一处：宠物昵称、参赛配文等场景各自带一份词库，但匹配前
/// 的文本处理必须完全一致，否则「微 信」「傻 逼」这类插空写法、全角数字这类
/// 绕过手段会在某个场景漏掉。
///
/// 为什么「短展示名词库」也在这一处（2026-11-16 起）：宠物昵称（建档 / 编辑 / 我的页）
/// 与**专属形象的名字**（`PetLookNameField` 的两处入口）是同一类 8~12 字的短名，
/// 服务端也用同一份词表（`furball_home_server/common/contentsafety`）。词库分两份
/// 迟早漂移，漂移的表现是「宠物能叫咪咪、形象不能叫咪咪」。
library;

/// 匹配前的文本归一化：去掉全部空白（含全角空格）、全角 ASCII 转半角、转小写。
///
/// 为什么必须去空白：`微 信`、`傻 逼` 这类插空写法是最常见的绕过手段；
/// 为什么必须转半角：中文输入法下的全角数字（`１３８…`）同样是在绕词库。
String normalizeContentSafetyText(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    // 半角空格 / 制表 / 换行 / 全角空格一律丢弃。
    if (rune == 0x20 ||
        rune == 0x09 ||
        rune == 0x0A ||
        rune == 0x0D ||
        rune == 0x3000) {
      continue;
    }
    // 全角 ASCII（！到～）整体左移 0xFEE0 得到对应半角字符。
    buffer.writeCharCode(
      rune >= 0xFF01 && rune <= 0xFF5E ? rune - 0xFEE0 : rune,
    );
  }
  return buffer.toString().toLowerCase();
}

/// [normalizedText]（必须已经过 [normalizeContentSafetyText]）是否包含
/// [words] 中任意一个关键词。
///
/// 词库里的词同样必须是**归一化后的字面量**（去空白、全角转半角、小写），
/// 否则大小写或全角写法会漏匹配。
bool contentSafetyContainsAny(String normalizedText, Iterable<String> words) {
  for (final word in words) {
    if (word.isNotEmpty && normalizedText.contains(word)) return true;
  }
  return false;
}

/// 短展示名（宠物昵称、专属形象名字）是否命中内容安全规则。
///
/// 背景：OPPO 应用市场以「宠物昵称可直接填国家领导人姓名」判定内容安全违规，
/// 对应用做驳回处理。宠物昵称与专属形象名字都会出现在首页、分享卡片、形象库等
/// 公开展示位，因此共用同一套预检：命中即由调用方提示并**中止提交 / 保存**。
///
/// 词库只收「明显违规」的词：宠物昵称最长 12 字、形象名字最长 8 个码点，正常名字
/// （布丁、可乐、小苹果、咪咪……）不应被误拦。服务端用**同一份词表**做权威判定
/// （`furball_home_server/common/contentsafety`），两侧必须同批维护，否则会出现
/// 一端放行、一端拒绝的漂移。匹配前统一走 [normalizeContentSafetyText]，
/// `习 近 平`、全角写法同样命中。
///
/// 注意：客户端预检不是安全边界——服务端会独立审核；词库是静态子集，
/// 未命中不代表内容合规。
bool shortNameContainsSensitive(String value) {
  final normalized = normalizeContentSafetyText(value);
  if (normalized.isEmpty) return false;
  return contentSafetyContainsAny(normalized, shortNameBlockedWords) ||
      _shortNameMobilePattern.hasMatch(normalized) ||
      _shortNameLandlinePattern.hasMatch(normalized) ||
      _shortNameSocialPattern.hasMatch(normalized) ||
      _shortNameUrlPattern.hasMatch(normalized);
}

/// 短展示名词库：涉政、违法、色情、暴力、辱骂、广告导流（全部为归一化后的小写字面量）。
const List<String> shortNameBlockedWords = <String>[
  // —— 涉政敏感（审核实测项：昵称直接填国家领导人姓名）——
  '习近平',
  '习主席',
  '习总书记',
  '习大大',
  '国家主席',
  '国家领导人',
  '总书记',
  '毛泽东',
  '毛主席',
  '邓小平',
  '江泽民',
  '胡锦涛',
  '李克强',
  '温家宝',
  '朱镕基',
  '李鹏',
  '华国锋',
  '赵紫阳',
  '胡耀邦',
  '彭丽媛',
  '彭麻麻',
  '薄熙来',
  '周永康',
  '令计划',
  '郭伯雄',
  '徐才厚',
  '蔡英文',
  '赖清德',
  '达赖',
  '李洪志',
  '法轮功',
  '法轮',
  '六四',
  '天安门',
  '台独',
  '港独',
  '藏独',
  '疆独',
  '西藏独立',
  '新疆独立',
  '台湾独立',
  '反华',
  '辱华',
  '支那',
  '共匪',
  '颠覆国家',
  '分裂国家',
  '光复香港',
  '时代革命',
  // —— 违法 ——
  '毒品',
  '冰毒',
  '海洛因',
  '大麻',
  '摇头丸',
  'k粉',
  '枪支',
  '弹药',
  '炸弹',
  '炸药',
  '雷管',
  '赌博',
  '博彩',
  '赌场',
  '诈骗',
  '洗钱',
  '传销',
  '假证',
  '办证',
  '迷药',
  '春药',
  '窃听',
  '偷拍',
  // —— 色情 ——
  '色情',
  '裸聊',
  '裸照',
  '嫖娼',
  '卖淫',
  '约炮',
  '一夜情',
  '性交',
  '做爱',
  '口交',
  '肛交',
  '黄片',
  '成人片',
  '三级片',
  '淫秽',
  '强奸',
  '轮奸',
  // —— 暴力 ——
  '杀人',
  '杀死',
  '虐杀',
  '虐待动物',
  '自杀',
  '自残',
  '割腕',
  '砍死',
  '血洗',
  '灭门',
  '死全家',
  '屠杀',
  // —— 辱骂 ——
  '傻逼',
  '傻b',
  '煞笔',
  '智障',
  '弱智',
  '狗杂种',
  '草泥马',
  '你妈死了',
  '操你',
  '日你妈',
  '婊子',
  '贱人',
  // —— 广告 / 导流 ——
  '微信',
  '加v',
  '代购',
  '刷单',
  '兼职日结',
  '私聊我',
];

/// 手机号：`1` 开头的 11 位号码，前后不能再接数字。
final RegExp _shortNameMobilePattern = RegExp(r'(?<!\d)1[3-9]\d{9}(?!\d)');

/// 座机号（区号 + 7~8 位号码）。
final RegExp _shortNameLandlinePattern = RegExp(
  r'(?<!\d)0\d{2,3}-?\d{7,8}(?!\d)',
);

/// 社交软件号：`微信 / weixin / wechat / qq / 扣扣` + 账号（≥5 位字母数字）。
final RegExp _shortNameSocialPattern = RegExp(
  r'(微信|weixin|wechat|qq|扣扣)\s*[:：]?\s*[a-z0-9_-]{5,}',
);

/// 站外链接：`http(s)://` 或 `www.` 开头的地址。
final RegExp _shortNameUrlPattern = RegExp(r'(https?://|www\.)[a-z0-9.-]+');
