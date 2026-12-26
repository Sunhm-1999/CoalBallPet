// 卡回看时间轴游标「走姿素材」注册表。
//
// 每支素材由 `tool/walk_progress_assets.py` 从
// `~/moren/assest/<dog|cat>/<品种>/walk_progress_mini480.mp4` 批量生成：
// 120×120、48 帧 × 83ms、`loop=0` 无限循环，另配一张同尺寸静止帧（拖动时间轴时换它，
// 因为 Flutter 侧的动画 WebP 贴上就自动播、没有暂停入口）。
//
// **狗默认一个品种一支**：边牧的陨石 / 三色 / 咖啡 / 黄白都取「边境牧羊犬」那支。
// **猫的毛色档与幼猫档已逐支出素材**（2026-11-16）：英短 7 色、美短 2 色、缅因 5 色、
// 狸花 3 色、起司 2 色、德文黑白，以及所有单品种 / 各毛色档的 `-幼猫`，都按**完整品种名**
// 命中自己那支；以后新增、还没出素材的毛色档会回退到同猫种的主档（英短 → 蓝猫）。
//
// 查表顺序：**完整名优先**（`英国短毛猫-蓝猫-幼猫`），查不到再逐段去掉末尾的
// `-<毛色>` / `-幼猫` 回退（`缅因猫-巧克力色-幼猫` → `缅因猫-巧克力色` →
// `缅因猫`），所以毛色再细分也不会漏。
// 表里没有的（含还没出素材的品种）落 `generic_dog` / `cat_generic`；
// 幼猫再查不到落 `cat_generic_kitten`。
const Map<String, String> petWalkProgressIds = <String, String>{
  // ---------------- 狗（45） ----------------
  '中亚牧羊犬': 'central_asian_shepherd',
  '中华田园犬': 'tugou',
  '中国细犬': 'chinese_xigou',
  '北京犬': 'pekingese', // 源目录叫「京巴」
  '伯恩山犬': 'bernese_mountain_dog',
  '博美犬': 'pomeranian',
  '古代英国牧羊犬': 'old_english_sheepdog',
  '吉娃娃': 'chihuahua',
  '哈士奇': 'hashiqi', // 注册表里哈士奇的 id 是 `hashiqi`，不是 husky
  '巴哥犬': 'pug', // 源目录叫「哈巴狗」
  '喜乐蒂牧羊犬': 'shetland_sheepdog',
  '圣伯纳犬': 'saint_bernard',
  '大麦町犬': 'dalmatian',
  '巨型贵宾': 'giant_poodle',
  '德国牧羊犬': 'german_shepherd',
  '拉布拉多寻回犬': 'labrador',
  '昆明犬': 'kunming_dog',
  '杜宾犬': 'doberman',
  '松狮犬': 'chow_chow',
  '柯基犬': 'corgi',
  '柴犬': 'shiba',
  '比格犬': 'beagle',
  '比熊犬': 'bichon',
  '比特犬': 'pit_bull',
  '沙皮犬': 'shar_pei',
  '法国斗牛犬': 'french_bulldog',
  '泰迪犬': 'teddy',
  '牛头梗': 'bull_terrier',
  '罗威纳犬': 'rottweiler',
  '美国恶霸犬': 'american_bully',
  '腊肠犬': 'dachshund',
  '萨摩耶': 'samoyed',
  '藏獒': 'tibetan_mastiff',
  '蝴蝶犬': 'papillon',
  '西施犬': 'shih_tzu',
  '西高地白梗': 'westie',
  '边境牧羊犬': 'border_collie',
  '金毛巡回犬': 'golden_retriever',
  '银狐犬': 'japanese_spitz',
  '阿拉斯加雪橇犬': 'alaskan_malamute',
  '雪纳瑞犬': 'schnauzer',
  '马尔济斯犬': 'maltese',
  '马犬': 'malinois',
  '高加索犬': 'caucasian_shepherd',
  // 物种兜底（不在品种目录里）
  '通用犬': 'generic_dog',

  // ---------------- 猫（70 组：各品种的毛色 / 幼猫档都各一支） ----------------
  // 单品种：成年 + 幼猫
  '加菲猫': 'exotic_shorthair',
  '加菲猫-幼猫': 'exotic_shorthair_kitten',
  '奶牛猫': 'cow_cat',
  '奶牛猫-幼猫': 'cow_cat_kitten',
  '孟加拉豹猫': 'bengal',
  '孟加拉豹猫-幼猫': 'bengal_kitten',
  '布偶猫': 'ragdoll',
  '布偶猫-幼猫': 'ragdoll_kitten',
  '无毛猫': 'sphynx',
  '无毛猫-幼猫': 'sphynx_kitten',
  '暹罗猫': 'siamese',
  '暹罗猫-幼猫': 'siamese_kitten',
  '曼基康猫': 'munchkin',
  '曼基康猫-幼猫': 'munchkin_kitten',
  '橘猫': 'orange_cat',
  '橘猫-幼猫': 'orange_cat_kitten',
  '波斯猫': 'persian',
  '波斯猫-幼猫': 'persian_kitten',
  '玳瑁猫': 'tortoiseshell',
  '玳瑁猫-幼猫': 'tortoiseshell_kitten',
  '白猫': 'white_cat',
  '白猫-幼猫': 'white_cat_kitten',
  '黑猫': 'black_cat',
  '黑猫-幼猫': 'black_cat_kitten',
  '简州猫': 'jianzhou_cat',
  '简州猫-幼猫': 'jianzhou_cat_kitten',
  // 德文猫：裸名 + 黑白
  '德文猫': 'devon_rex',
  '德文猫-幼猫': 'devon_rex_kitten',
  '德文猫-黑白': 'devon_rex_black_white',
  '德文猫-黑白-幼猫': 'devon_rex_black_white_kitten',
  // 英短 7 色：毛色档各自一支；裸名主档兜底（目前没有未收录的英短毛色）。
  '英国短毛猫': 'british_shorthair_blue',
  '英国短毛猫-蓝猫': 'british_shorthair_blue',
  '英国短毛猫-蓝猫-幼猫': 'british_shorthair_blue_kitten',
  '英国短毛猫-蓝白': 'british_shorthair_blue_white',
  '英国短毛猫-蓝白-幼猫': 'british_shorthair_blue_white_kitten',
  '英国短毛猫-蓝金渐层': 'british_shorthair_blue_golden',
  '英国短毛猫-蓝金渐层-幼猫': 'british_shorthair_blue_golden_kitten',
  '英国短毛猫-金渐层': 'british_shorthair_golden',
  '英国短毛猫-金渐层-幼猫': 'british_shorthair_golden_kitten',
  '英国短毛猫-银渐层': 'british_shorthair_silver',
  '英国短毛猫-银渐层-幼猫': 'british_shorthair_silver_kitten',
  '英国短毛猫-紫金渐层': 'british_shorthair_purple_golden',
  '英国短毛猫-紫金渐层-幼猫': 'british_shorthair_purple_golden_kitten',
  '英国短毛猫-银点': 'british_shorthair_silver_point',
  '英国短毛猫-银点-幼猫': 'british_shorthair_silver_point_kitten',
  // 美短：虎斑 / 金虎斑
  '美国短毛猫': 'american_shorthair_tabby',
  '美国短毛猫-虎斑猫': 'american_shorthair_tabby',
  '美国短毛猫-虎斑猫-幼猫': 'american_shorthair_tabby_kitten',
  '美国短毛猫-金虎斑': 'american_shorthair_golden_tabby',
  '美国短毛猫-金虎斑-幼猫': 'american_shorthair_golden_tabby_kitten',
  // 缅因猫 5 色
  '缅因猫': 'maine_coon_tricolor',
  '缅因猫-三花': 'maine_coon_tricolor',
  '缅因猫-三花-幼猫': 'maine_coon_tricolor_kitten',
  '缅因猫-橘色': 'maine_coon_orange',
  '缅因猫-橘色-幼猫': 'maine_coon_orange_kitten',
  '缅因猫-白色': 'maine_coon_white',
  '缅因猫-白色-幼猫': 'maine_coon_white_kitten',
  '缅因猫-银白': 'maine_coon_silver_white',
  '缅因猫-银白-幼猫': 'maine_coon_silver_white_kitten',
  '缅因猫-黑色': 'maine_coon_black',
  '缅因猫-黑色-幼猫': 'maine_coon_black_kitten',
  // 狸花猫 3 色
  '狸花猫': 'dragon_li_tricolor',
  '狸花猫-三花': 'dragon_li_tricolor',
  '狸花猫-三花-幼猫': 'dragon_li_tricolor_kitten',
  '狸花猫-橘白': 'dragon_li_orange_white',
  '狸花猫-橘白-幼猫': 'dragon_li_orange_white_kitten',
  '狸花猫-白脚': 'dragon_li_white_paws',
  '狸花猫-白脚-幼猫': 'dragon_li_white_paws_kitten',
  // 起司猫 2 色
  '起司猫': 'cheese_cat_gray_white',
  '起司猫-灰白': 'cheese_cat_gray_white',
  '起司猫-灰白-幼猫': 'cheese_cat_gray_white_kitten',
  '起司猫-黑白': 'cheese_cat_black_white',
  '起司猫-黑白-幼猫': 'cheese_cat_black_white_kitten',
  // 物种兜底（通用猫 / 通用猫幼猫）
  '通用猫': 'cat_generic',
  '通用猫-幼猫': 'cat_generic_kitten',
};

/// 走姿素材的**仓库内备份目录**（已上云并从包里下线）。
///
/// ⚠ **这一套已上云并从包里下线**（2026-11-17 从 `assets/pet_app/walk_progress/`
/// 移到 `assets/pet_cloud_only/` 下）：该目录在 `pubspec.yaml` 里**有意不声明**，
/// 230 个 WebP 不进包、运行时只认云端（`walk_progress/pet_walk_progress_cache.dart`
/// 下载并校验后的本地文件）。文件仍保留在仓库里——云端清单
/// `docs/卡回看时间轴-品种走姿云端清单.json` 的 `localPath` 与重出素材脚本
/// `tool/walk_progress_assets.py` 都按这个路径读盘，不走 asset bundle。
const String petWalkProgressDir = 'assets/pet_cloud_only/walk_progress';

/// 品种（或 `navPetProvider` 的 `meta`：`品种 · N 岁`）→ 走姿 `breedId`
/// （云端清单的键，与 [petWalkProgressIds] 一一对应）。
///
/// [young] 为 true 时优先试同品种的 `-幼猫` 档；没有幼猫素材或不是猫时自动落回成年档，
/// 连品种都查不到的幼猫落 [catGenericKittenId]。
/// 查表先按**完整品种名**（含毛色 / `-幼猫`）命中，再逐段缩短回退到猫种 / 物种；
/// 都查不到就按物种落兜底：meta 里带「猫」用 [genericCatId]，否则用 [genericDogId]。
String petWalkProgressBreedId(String petMeta, {bool young = false}) {
  final head = petMeta.split('·').first.trim();
  return _resolveWalkProgressId(
        young && head.contains('猫') && !head.endsWith('-幼猫')
            ? '$head-幼猫'
            : head,
      ) ??
      _resolveWalkProgressId(head) ??
      (head.contains('猫')
          ? (young ? catGenericKittenId : genericCatId)
          : genericDogId);
}

/// 品种 → 走姿素材在**仓库备份目录**里的路径（`walk` 动画 + `idle` 静止帧）。
///
/// ⚠ 这套素材已不进包（见 [petWalkProgressDir]），**运行时不要再拿这个结果去
/// `Image.asset`**；游标素材一律走云端缓存
/// （`app/providers/pet_walk_progress_providers.dart` 的
/// `petWalkProgressCursorProvider`）。保留本函数只为「同一套命名口径」：云端清单里的
/// `breedId` 与备份文件名永远由 [petWalkProgressBreedId] 产出，两边不会漂。
({String walk, String idle}) petWalkProgressAssets(
  String petMeta, {
  bool young = false,
}) {
  final id = petWalkProgressBreedId(petMeta, young: young);
  return (
    walk: '$petWalkProgressDir/$id.webp',
    idle: '$petWalkProgressDir/$id-idle.webp',
  );
}

/// 完整名 → 从右往左逐段去掉 `-<毛色>` / `-幼猫` 的回退名。
///
/// 例：`缅因猫-巧克力色-幼猫`（目录里没有这一色）会依次试
/// `缅因猫-巧克力色-幼猫` → `缅因猫-巧克力色` → `缅因猫`，
/// 最后落到缅因主档（三花），不会掉到通用猫。
String? _resolveWalkProgressId(String breed) {
  final exact = petWalkProgressIds[breed];
  if (exact != null) return exact;
  final parts = breed.split('-');
  for (var end = parts.length - 1; end >= 1; end--) {
    final id = petWalkProgressIds[parts.sublist(0, end).join('-').trim()];
    if (id != null) return id;
  }
  return null;
}

/// 兜底 id（与批量脚本里的 breedId 对齐）。
const String genericDogId = 'generic_dog';
const String genericCatId = 'cat_generic';
const String catGenericKittenId = 'cat_generic_kitten';
