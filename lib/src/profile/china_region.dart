import '../config/app_config.dart';
import 'china_region_data.dart';

/// 行政区划节点：省、市、区县共用同一结构，[children] 为空表示没有下级。
///
/// 只读数据，实例在首次访问 [chinaProvinces] 时一次性解析并缓存；页面不得
/// 直接读生成的数据表（`china_region_data.dart`），统一走本文件的口径，
/// 免得「名字怎么拼、占位市名怎么跳过」在多处各写一遍（AGENTS §56/§57）。
///
/// 国际化口径（与 `data/pet_breed_catalog.dart` 同构）：[name] 是**值不是文案**
/// ——服务端地址簿按它拼 `region_text` 落库，任何语言下都不翻译；英文展示走
/// [englishName] / [displayName]。数据源只带中文名，因此只有省级有英文名，
/// 市/区县级 [englishName] 为空、展示回落中文名。
final class ChinaRegion {
  const ChinaRegion({
    required this.code,
    required this.name,
    required this.children,
  });

  /// 行政区划编码：省 2 位、市 4 位、区县 6 位（个别兵团区划为 9 位）。
  /// 与商城地址簿 `province_code/city_code/district_code` 列同源。
  final String code;

  /// 区划名称，如「上海市」「徐汇区」。
  ///
  /// **值不是文案**：不随语言改变（服务端 `region_text` 与编码列都按它对齐）。
  /// 英文展示名见 [englishName]，展示请用 [displayName]。
  final String name;

  /// 下级区划；区县级为空。
  final List<ChinaRegion> children;

  /// 该区划的英文展示名；数据源没有英文名（市 / 区县级）时为空串。
  String get englishName => _provinceEnglishNames[code] ?? '';

  /// 展示名：英文界面优先取 [englishName]，缺失时回落 [name]（**落库值不变**）。
  String displayName(AppLanguage language) =>
      language == AppLanguage.english && englishName.isNotEmpty
      ? englishName
      : name;

  @override
  String toString() => 'ChinaRegion($code $name)';
}

/// 省级行政区（31 个）的英文展示名，key 为省级区划编码（2 位）。
///
/// 只覆盖数据源里的省级：市 / 区县级没有权威英文名，英文界面按 [ChinaRegion.name]
/// 回落中文，避免自造译名。这份表**不落库**，只服务展示。
const _provinceEnglishNames = <String, String>{
  '11': 'Beijing',
  '12': 'Tianjin',
  '13': 'Hebei',
  '14': 'Shanxi',
  '15': 'Inner Mongolia',
  '21': 'Liaoning',
  '22': 'Jilin',
  '23': 'Heilongjiang',
  '31': 'Shanghai',
  '32': 'Jiangsu',
  '33': 'Zhejiang',
  '34': 'Anhui',
  '35': 'Fujian',
  '36': 'Jiangxi',
  '37': 'Shandong',
  '41': 'Henan',
  '42': 'Hubei',
  '43': 'Hunan',
  '44': 'Guangdong',
  '45': 'Guangxi',
  '46': 'Hainan',
  '50': 'Chongqing',
  '51': 'Sichuan',
  '52': 'Guizhou',
  '53': 'Yunnan',
  '54': 'Tibet',
  '61': 'Shaanxi',
  '62': 'Gansu',
  '63': 'Qinghai',
  '64': 'Ningxia',
  '65': 'Xinjiang',
};

/// 全部省级行政区（按国家统计局顺序：华北 → 东北 → 华东 → …）。
List<ChinaRegion> get chinaProvinces => _chinaProvinces;

/// 懒解析的一次性结果；`late final` 保证首次访问才解析，且只解析一次。
final List<ChinaRegion> _chinaProvinces = _parseChinaRegions();

/// 拼接「省 + 市 + 区」的地区文本，与商城地址簿的 `region_text` 同口径。
///
/// 直辖市与省直辖县级行政区在数据里的市名是「市辖区」「县」
/// 「省直辖县级行政区划」「自治区直辖县级行政区划」这类占位值，直接拼会把
/// 「北京市市辖区东城区」这种读不通的文本写进收货地址，因此跳过占位市名。
///
/// **落库口径**：传进来的三个名字必须是 [ChinaRegion.name]（值），英文展示请用
/// [ChinaRegionSelection.displayRegionText]。
String composeChinaRegionText({
  required String provinceName,
  required String cityName,
  required String districtName,
}) {
  final parts = <String>[
    provinceName,
    if (!_placeholderCityNames.contains(cityName)) cityName,
    districtName,
  ];
  return parts.where((part) => part.isNotEmpty).join();
}

/// 数据里表示「这一级没有独立市名」的占位名称。
const _placeholderCityNames = <String>{'市辖区', '县', '省直辖县级行政区划', '自治区直辖县级行政区划'};

/// 这个「市」名是不是占位值（直辖市 / 省直辖县用）。
///
/// 展示层遇到占位市名时用省名代替（「北京市市辖区」→「北京市」），
/// 地址拼接则直接跳过这一级。
bool isChinaPlaceholderCityName(String name) =>
    _placeholderCityNames.contains(name);

/// 一次「省 + 市 + 区」的选择结果。
final class ChinaRegionSelection {
  const ChinaRegionSelection({
    required this.province,
    required this.city,
    required this.district,
  });

  final ChinaRegion province;
  final ChinaRegion city;
  final ChinaRegion district;

  String get provinceCode => province.code;
  String get cityCode => city.code;
  String get districtCode => district.code;

  /// 展示与落库用的地区文本（如「上海市徐汇区」）。
  ///
  /// **这是落库值**（服务端地址簿 `region_text` 列），不随语言改变；
  /// 英文界面展示请用 [displayRegionText]。
  String get regionText => composeChinaRegionText(
    provinceName: province.name,
    cityName: city.name,
    districtName: district.name,
  );

  /// 按语言取的展示文本：英文界面把省级名换成英文（如「Jiangsu南京市玄武区」），
  /// 市 / 区县级数据源没有英文名，回落中文名。
  ///
  /// **不要用它落库**——落库一律用 [regionText]，否则 `region_text` 会随语言漂移。
  String displayRegionText(AppLanguage language) => composeChinaRegionText(
    provinceName: province.displayName(language),
    cityName: city.name,
    districtName: district.name,
  );
}

/// 按编码反查一次完整选择；任一编码无效或层级不匹配时返回 null。
///
/// 用于编辑已有地址时把选择器滚到已保存的位置；编码为空（老数据只存了
/// 地区文本）时同样返回 null，由调用方回落到「未选择」。
ChinaRegionSelection? findChinaRegionSelection({
  required String provinceCode,
  required String cityCode,
  required String districtCode,
}) {
  final province = findChinaProvince(provinceCode);
  if (province == null) return null;
  final city = findChinaCity(province, cityCode);
  if (city == null) return null;
  final district = findChinaDistrict(city, districtCode);
  if (district == null) return null;
  return ChinaRegionSelection(
    province: province,
    city: city,
    district: district,
  );
}

/// 按编码查省级行政区；编码为空或不存在时返回 null。
ChinaRegion? findChinaProvince(String code) {
  if (code.isEmpty) return null;
  for (final province in chinaProvinces) {
    if (province.code == code) return province;
  }
  return null;
}

/// 在指定省份下按编码查市级行政区。
ChinaRegion? findChinaCity(ChinaRegion province, String code) {
  if (code.isEmpty) return null;
  for (final city in province.children) {
    if (city.code == code) return city;
  }
  return null;
}

/// 在指定城市下按编码查区县级行政区。
ChinaRegion? findChinaDistrict(ChinaRegion city, String code) {
  if (code.isEmpty) return null;
  for (final district in city.children) {
    if (district.code == code) return district;
  }
  return null;
}

/// 把生成的数据表解析成三级结构。
///
/// 数据表按「省 → 市 → 区」顺序排列，因此一趟扫描即可建树：
/// 遇到 `P` 起一条新省、遇到 `C` 挂到当前省、遇到 `D` 挂到当前市。
/// 非法行（层级越级、缺分隔符）直接跳过，不让一条脏数据毁掉整棵树。
List<ChinaRegion> _parseChinaRegions() {
  final builders = <_ChinaRegionBuilder>[];
  _ChinaRegionBuilder? province;
  _ChinaRegionBuilder? city;
  for (final line in chinaRegionTable.split('\n')) {
    if (line.length < 2) continue;
    final separator = line.indexOf('|');
    if (separator < 2) continue;
    final code = line.substring(1, separator);
    final name = line.substring(separator + 1);
    switch (line[0]) {
      case 'P':
        province = _ChinaRegionBuilder(code, name);
        builders.add(province);
        city = null;
      case 'C':
        final currentProvince = province;
        if (currentProvince == null) continue;
        city = _ChinaRegionBuilder(code, name);
        currentProvince.children.add(city);
      case 'D':
        final currentCity = city;
        if (currentCity == null) continue;
        currentCity.children.add(_ChinaRegionBuilder(code, name));
    }
  }
  return List<ChinaRegion>.unmodifiable([
    for (final builder in builders) builder.build(),
  ]);
}

/// 解析期的可变节点：`ChinaRegion` 对外只暴露不可变集合，建树阶段需要一个
/// 能追加子节点的临时结构。
final class _ChinaRegionBuilder {
  _ChinaRegionBuilder(this.code, this.name);

  final String code;
  final String name;
  final List<_ChinaRegionBuilder> children = <_ChinaRegionBuilder>[];

  ChinaRegion build() {
    return ChinaRegion(
      code: code,
      name: name,
      children: List<ChinaRegion>.unmodifiable([
        for (final child in children) child.build(),
      ]),
    );
  }
}
