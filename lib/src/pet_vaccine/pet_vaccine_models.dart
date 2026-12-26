/// 「疫苗清单 / 疫苗本」的领域模型。
///
/// 疫苗这一项在护理记录里没有对应项目（`PetCareKind` 只有洗澡 / 梳毛 / 耳部 / 口腔 /
/// 指甲 / 驱虫六项），服务端护理记录契约也只认这六个枚举值。因此「它该打哪些针、
/// 哪几针已经打过」走本目录自己的清单 + 本机记录本：
///
/// - [PetVaccineEntry]：清单里的一条（学名、预防什么、接种程序、必打 / 建议 / 可选、
///   品种提示），文案由 `pet_vaccine_catalog.dart` 按物种 + 品种 + 语言生成；
/// - [PetVaccinePlan]：一只宠物当前的清单，页面只消费它；
/// - [PetVaccineRecord]：用户填过的一次接种（疫苗 key + 日期），一支疫苗可多次记录，
///   最新一条就是「上一次接种」。
///
/// 模型只描述事实，不带用户可见文案（AGENTS §27/§51）。
library;

/// 一支疫苗在清单里的接种建议档。
///
/// - [core]：核心疫苗，在家的猫狗都建议打（狂犬还受当地法规约束）；
/// - [recommended]：按风险建议打（常寄养 / 常去狗公园 / 常接触户外水域等）；
/// - [optional]：风险较低时可与医生评估后再决定。
enum PetVaccineRequirement { core, recommended, optional }

/// 疫苗清单里的一条。
final class PetVaccineEntry {
  const PetVaccineEntry({
    required this.key,
    required this.name,
    required this.prevents,
    required this.schedule,
    required this.requirement,
    this.shortName = '',
    this.breedNote = '',
  });

  /// 稳定机器码（如 `cat_core` / `rabies` / `felv`），接种记录按它归档。
  ///
  /// **一旦有用户记录就不能改**：改了等于把这只宠物的既往接种全部作废。
  final String key;

  /// 展示名（`猫三联` / `狂犬疫苗` / `犬窝咳疫苗`）。
  final String name;

  /// 钩子 / 摘要里用的短名（`猫三联` / `DHPP` / `狂犬`）；为空时回落到 [name]。
  ///
  /// 它只服务「一句话里并排说出几支核心疫苗」的位置（护理笔记的养宠笔记标题），
  /// 卡片与弹层仍用 [name]，不因为短名丢掉品牌或剂型说明。
  final String shortName;

  String get displayShortName => shortName.isEmpty ? name : shortName;

  /// 预防哪些病（`猫瘟 · 猫鼻气管炎（疱疹）· 杯状病毒`）。
  final String prevents;

  /// 接种程序（幼年基础免疫 + 成年加强），已按当前语言给好。
  final String schedule;

  final PetVaccineRequirement requirement;

  /// 按**品种**给的一句提示；品种没有额外注意点时为空串。
  final String breedNote;

  bool get hasBreedNote => breedNote.isNotEmpty;
}

/// 一只宠物当前的疫苗清单。
final class PetVaccinePlan {
  const PetVaccinePlan({
    required this.entries,
    required this.subject,
    required this.speciesKnown,
    required this.isCat,
    required this.ageMonths,
  });

  static const empty = PetVaccinePlan(
    entries: <PetVaccineEntry>[],
    subject: '',
    speciesKnown: false,
    isCat: false,
    ageMonths: null,
  );

  /// 按「必打 → 建议 → 可选」排好的清单。
  final List<PetVaccineEntry> entries;

  /// 清单所依据的对象（`布偶猫` / 猫咪 / 狗狗），卡头那句「按 X 列了 N 针」用它。
  final String subject;

  /// 档案里物种是否明确（`unknown` 时清单只有狂犬，并提示先补齐档案）。
  final bool speciesKnown;

  final bool isCat;

  /// 档案里的年龄（月）；没填生日为 null。幼年档用来强调基础免疫期。
  final int? ageMonths;

  bool get isEmpty => entries.isEmpty;

  bool get isNotEmpty => entries.isNotEmpty;

  /// 按 key 取清单里的一条；本品种没有这一针时返回 null。
  PetVaccineEntry? entryOf(String key) {
    for (final entry in entries) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  /// 清单里全部疫苗 key（统计「已记录几针」时用它，记录里多出来的历史 key 不算）。
  List<String> get keys => <String>[for (final entry in entries) entry.key];
}

/// 用户填过的一次接种。
final class PetVaccineRecord {
  const PetVaccineRecord({
    required this.petId,
    required this.vaccineKey,
    required this.givenAtUtc,
  });

  final String petId;

  /// 对应 [PetVaccineEntry.key]。
  final String vaccineKey;

  /// 接种发生的时刻（UTC，按本地日历日选好后再转存）。
  final DateTime givenAtUtc;

  DateTime get givenAtLocal => givenAtUtc.toLocal();

  /// 同一次接种的判据：同一支疫苗、同一时刻（重复提交不会写出两条）。
  bool isSameDose(PetVaccineRecord other) =>
      vaccineKey == other.vaccineKey &&
      givenAtUtc.isAtSameMomentAs(other.givenAtUtc);

  Map<String, Object?> toJson() => <String, Object?>{
    'key': vaccineKey,
    'at': givenAtUtc.millisecondsSinceEpoch,
  };

  /// 解析一条持久化记录；字段不合法时返回 null，由仓库整体跳过该条。
  static PetVaccineRecord? fromJson(String petId, Map<String, Object?> json) {
    final vaccineKey = json['key']?.toString().trim() ?? '';
    final milliseconds = (json['at'] as num?)?.toInt();
    if (petId.isEmpty || vaccineKey.isEmpty || milliseconds == null) {
      return null;
    }
    return PetVaccineRecord(
      petId: petId,
      vaccineKey: vaccineKey,
      givenAtUtc: DateTime.fromMillisecondsSinceEpoch(
        milliseconds,
        isUtc: true,
      ),
    );
  }
}
