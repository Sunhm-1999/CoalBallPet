import 'package:flutter/foundation.dart';

/// 「养宠政策」页的四档内容。
///
/// 顺序即参考图里页签的顺序（管理条例 / 狗证办理 / 办理地点 / 禁养品种）。
enum PetPolicySection {
  regulation,
  license,
  offices,
  banned;

  /// 页面切换页签时用来定位的稳定 key（出图 / 测试 / 调试都按它找）。
  String get key => 'pet-policy-tab-$name';
}

/// 一条法规条款：条号 + 原文摘录。
@immutable
final class PetPolicyClause {
  const PetPolicyClause({required this.no, required this.text});

  /// 条号（如「第七条」「第十一条（第三项）」）。
  final String no;

  /// 条款原文摘录；长句保留原文标点，不在数据层改写。
  final String text;
}

/// 一个线下办理点（公安机关 / 政务服务中心 / 犬只免疫点）。
@immutable
final class PetPolicyOffice {
  const PetPolicyOffice({
    required this.name,
    required this.area,
    required this.address,
    required this.phone,
  });

  final String name;

  /// 区县或「市级」等归属标签；为空时页面不渲染标签。
  final String area;

  final String address;

  /// 咨询电话；查不到时为空字符串（页面不渲染电话行，不伪造号码）。
  final String phone;
}

/// 一条政策来源。
@immutable
final class PetPolicySource {
  const PetPolicySource({required this.title, required this.url});

  final String title;
  final String url;
}

/// 一个城市（或「全国通用」兜底）的养犬政策数据。
///
/// 数据是**随包离线目录**（服务端没有对应接口）：进页即有内容，没有网络失败态；
/// 只有「定位城市」这一步是异步的。目录见 `pet_policy_catalog.dart`，每条都带
/// 来源链接与更新时间，页尾统一展示，避免把政策做成无法追溯的二手转述。
@immutable
final class PetPolicyCity {
  const PetPolicyCity({
    required this.id,
    required this.name,
    required this.aliases,
    required this.lawTitle,
    required this.lawSummary,
    required this.clauses,
    required this.conditions,
    required this.materials,
    required this.steps,
    required this.fee,
    required this.timeline,
    required this.onlineChannels,
    required this.notes,
    required this.offices,
    required this.bannedBreeds,
    required this.bannedNote,
    required this.sources,
    required this.updatedAt,
  });

  /// 稳定 id（拼音，如 `hangzhou`）；「全国通用」档为 [nationalId]。
  final String id;

  /// 城市简称（如「杭州」），不带「市」。
  final String name;

  /// 逆地理编码可能返回的写法（如「杭州市」），用于城市匹配。
  final List<String> aliases;

  /// 现行条例全名（如《杭州市限制养犬规定》）。
  final String lawTitle;

  /// 一句话说明适用范围与核心制度。
  final String lawSummary;

  final List<PetPolicyClause> clauses;

  final List<String> conditions;
  final List<String> materials;
  final List<String> steps;

  /// 费用说明（含重点/一般管理区差异）。
  final String fee;

  /// 办理时限说明。
  final String timeline;

  /// 线上办理渠道（App / 小程序名）。
  final List<String> onlineChannels;

  final List<String> notes;

  final List<PetPolicyOffice> offices;

  /// 禁养 / 危险犬品种名单。
  final List<String> bannedBreeds;

  /// 名单适用范围说明（重点管理区 / 体型标准等）。
  final String bannedNote;

  final List<PetPolicySource> sources;

  /// 信息日期（`YYYY-MM` 或 `YYYY-MM-DD`）。
  final String updatedAt;

  /// 是否是「全国通用」兜底档（没有收录用户所在城市时展示）。
  bool get isNational => id == nationalId;

  /// 展示用全名（「杭州」→「杭州市」；已有「市」时原样）。
  String get displayName => name.endsWith('市') ? name : '$name市';

  /// 来源的更新时间展示（「2026-10」→「2026 年 10 月」）。
  String get updatedLabel {
    final parts = updatedAt.split('-');
    if (parts.length < 2) return updatedAt;
    final month = int.tryParse(parts[1]);
    if (month == null) return updatedAt;
    return '${parts[0]} 年 $month 月';
  }

  /// 全国通用兜底档的 id。
  static const String nationalId = 'national';
}
