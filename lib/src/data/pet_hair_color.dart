import '../config/app_config.dart';

// 宠物毛色机器码（`photo_recognition` 响应的 `hairColorCode`）→ 展示文案。
//
// 口径（后端 `docs/宠物毛色code映射表.md`，客户端只消费、不维护）：
// · 单色 2 位：`01` 黑色 … `17` 陨石色；
// · 特殊 2 位：`90` 三色 / `91` 玳瑁色 / `92` 杂色 / `98` 无毛 / `99` 无法判断；
// · 双色 4 位：两个单色码拼接、**主色在前**（`0102` 黑白色 / `0902` 棕白色 / `1502` 丁香白色）。
//
// **本表只收录 2 位码，4 位双色码一律走「回退服务端 `hairColor` 文案」**：双色的中文
// 拼装规则由后端维护（`hairColor` 就是拼好的文案），App 再拼一遍必然与别的端不一致，
// 也不允许重排颜色顺序。表里查不到的新颜色同样回退服务端文案 —— 不崩、不断言。
//
// ⚠ 机器码是**字符串**、**前导零有含义**：`02` / `0102` 必须原样保留，任何
// `int.parse` / `num` 转换都会把 `02` 变成 `2`、`0102` 变成 `102`（解析事故）。

/// 「无法判断」毛色码：**不是一种颜色**，表示这次没识别出毛色。
///
/// 表单按「没识别出毛色」处理：留空让用户自己选，**不能当成一个颜色选项**。
const String petHairColorUnspecifiedCode = '99';

/// 后端给 [petHairColorUnspecifiedCode] 解析出的中文文案（兜底识别用）。
const String petHairColorUnspecifiedText = '无法判断';

/// 「无毛」毛色码：与 [petHairColorUnspecifiedCode] 不同，这是一个**有效结论**，
/// 正常当成一种毛色展示。
const String petHairColorHairlessCode = '98';

/// 机器码是否表示「这次没识别出毛色」（`99`）。
bool petHairColorCodeIsUnspecified(String? code) =>
    code?.trim() == petHairColorUnspecifiedCode;

/// 这次识别是否**没给出毛色结论**：机器码 `99`，或后端文案就是「无法判断」。
///
/// 两个条件是同一条契约的机器可读面与展示面，只认一个都会漏（老响应可能只带文案）。
bool petHairColorIsUnspecified({String? code, String? text}) =>
    petHairColorCodeIsUnspecified(code) ||
    (text?.trim() ?? '') == petHairColorUnspecifiedText;

/// 用毛色机器码查本地化展示文案；**查不到就返回 `null`**（含 4 位双色码、未来新增码、
/// 缺失），由调用方回退服务端下发的 `hairColor` 文案。
String? petHairColorLabelForCode(String? code, AppLanguage language) {
  final label = _hairColorLabels[code?.trim() ?? ''];
  if (label == null) return null;
  return language == AppLanguage.english ? label.english : label.chinese;
}

final class _HairColorLabel {
  const _HairColorLabel(this.chinese, this.english);

  final String chinese;
  final String english;
}

/// 2 位毛色码 → 展示文案（中文口径与后端映射表逐字一致，英文为本地化补名）。
const Map<String, _HairColorLabel> _hairColorLabels = <String, _HairColorLabel>{
  '01': _HairColorLabel('黑色', 'Black'),
  '02': _HairColorLabel('白色', 'White'),
  '03': _HairColorLabel('灰色', 'Gray'),
  '04': _HairColorLabel('银色', 'Silver'),
  '05': _HairColorLabel('金色', 'Golden'),
  '06': _HairColorLabel('黄色', 'Yellow'),
  '07': _HairColorLabel('橘色', 'Orange'),
  '08': _HairColorLabel('红色', 'Red'),
  '09': _HairColorLabel('棕色', 'Brown'),
  '10': _HairColorLabel('巧克力色', 'Chocolate'),
  '11': _HairColorLabel('奶油色', 'Cream'),
  '12': _HairColorLabel('杏色', 'Apricot'),
  '13': _HairColorLabel('米色', 'Beige'),
  '14': _HairColorLabel('蓝色', 'Blue'),
  '15': _HairColorLabel('丁香色', 'Lilac'),
  '16': _HairColorLabel('肉桂色', 'Cinnamon'),
  '17': _HairColorLabel('陨石色', 'Merle'),
  '90': _HairColorLabel('三色', 'Tricolor'),
  '91': _HairColorLabel('玳瑁色', 'Tortoiseshell'),
  '92': _HairColorLabel('杂色', 'Parti-color'),
  '98': _HairColorLabel('无毛', 'Hairless'),
};
