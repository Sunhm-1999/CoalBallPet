import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_config.dart';

/// 地址标签**值**：落库、匹配都按它走，任何语言下都不翻译。
///
/// 英文展示名见 `ProfileMessageCatalog.addressTagDisplayName`（`家` → `Home`）。
const addressTagOptions = <String>['家', '公司', '学校'];

class AddressBookEntry {
  const AddressBookEntry({
    required this.id,
    required this.name,
    required this.phone,
    required this.region,
    required this.detail,
    this.tag,
    this.isDefault = false,
    this.provinceCode = '',
    this.cityCode = '',
    this.districtCode = '',
  });

  final String id;
  final String name;
  final String phone;
  final String region;
  final String detail;
  final String? tag;
  final bool isDefault;

  /// 行政区划编码（省 / 市 / 区各一级），与服务端地址簿同源。
  ///
  /// 服务端保存地址要求三级齐全，因此表单必须由三级选择器采集；本地预览数据
  /// 与历史假数据没有编码时为空串，页面据此回落到「按 [region] 文本展示」。
  final String provinceCode;
  final String cityCode;
  final String districtCode;

  String get fullAddress => '$region$detail';

  /// 是否已经采集到完整的三级行政区划编码。
  bool get hasRegionCodes =>
      provinceCode.isNotEmpty && cityCode.isNotEmpty && districtCode.isNotEmpty;

  AddressBookEntry copyWith({
    String? name,
    String? phone,
    String? region,
    String? detail,
    Object? tag = _unset,
    bool? isDefault,
    String? provinceCode,
    String? cityCode,
    String? districtCode,
  }) {
    return AddressBookEntry(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      region: region ?? this.region,
      detail: detail ?? this.detail,
      tag: tag == _unset ? this.tag : tag as String?,
      isDefault: isDefault ?? this.isDefault,
      provinceCode: provinceCode ?? this.provinceCode,
      cityCode: cityCode ?? this.cityCode,
      districtCode: districtCode ?? this.districtCode,
    );
  }
}

const _unset = Object();

class AddressBookDraft {
  const AddressBookDraft({
    required this.name,
    required this.phone,
    required this.region,
    required this.detail,
    this.tag,
    this.isDefault = false,
    this.provinceCode = '',
    this.cityCode = '',
    this.districtCode = '',
  });

  final String name;
  final String phone;
  final String region;
  final String detail;
  final String? tag;
  final bool isDefault;

  /// 三级行政区划编码，由 `showPetRegionPicker` 采集；不选地区时为空串。
  final String provinceCode;
  final String cityCode;
  final String districtCode;

  /// 是否已经采集到完整的三级行政区划编码。
  bool get hasRegionCodes =>
      provinceCode.isNotEmpty && cityCode.isNotEmpty && districtCode.isNotEmpty;
}

const previewAddressBookEntries = <AddressBookEntry>[
  AddressBookEntry(
    id: 'address-home',
    name: '毛球的家长',
    phone: '138****8888',
    region: '上海市徐汇区',
    detail: '毛球路 88 号 2 栋 1203',
    tag: '家',
    isDefault: true,
  ),
  AddressBookEntry(
    id: 'address-cloud',
    name: '林知夏',
    phone: '139****5678',
    region: '上海市浦东新区',
    detail: '云朵路 16 号 5 栋 702',
    tag: '公司',
  ),
];

/// [previewAddressBookEntries] 的英文并列表：**id / 电话 / 标签值必须与中文表一致**
/// （标签是落库值，`家` / `公司` 不翻译），只有展示用的姓名 / 地区 / 门牌走英文。
const previewAddressBookEntriesEn = <AddressBookEntry>[
  AddressBookEntry(
    id: 'address-home',
    name: "Furball's Parent",
    phone: '138****8888',
    region: 'Xuhui, Shanghai',
    detail: '88 Furball Rd, Bldg 2, Apt 1203',
    tag: '家',
    isDefault: true,
  ),
  AddressBookEntry(
    id: 'address-cloud',
    name: 'Lin Zhixia',
    phone: '139****5678',
    region: 'Pudong, Shanghai',
    detail: '16 Cloud Rd, Bldg 5, Apt 702',
    tag: '公司',
  ),
];

/// 按语言取预览地址簿（本地预览数据，用户可见，因此随语言切换）。
List<AddressBookEntry> previewAddressBookEntriesFor(AppLanguage language) =>
    language == AppLanguage.english
    ? previewAddressBookEntriesEn
    : previewAddressBookEntries;

final class AddressBookState {
  const AddressBookState({
    this.entries = previewAddressBookEntries,
    this.sequence = 0,
  });

  static const initial = AddressBookState();

  final List<AddressBookEntry> entries;
  final int sequence;

  AddressBookEntry? get defaultEntry {
    for (final entry in entries) {
      if (entry.isDefault) return entry;
    }
    return entries.isEmpty ? null : entries.first;
  }

  AddressBookState copyWith({List<AddressBookEntry>? entries, int? sequence}) {
    return AddressBookState(
      entries: entries == null
          ? this.entries
          : List<AddressBookEntry>.unmodifiable(entries),
      sequence: sequence ?? this.sequence,
    );
  }
}

class AddressBookControllerNotifier extends Notifier<AddressBookState> {
  @override
  AddressBookState build() => AddressBookState(
    // 预览地址簿是用户可见的本地假数据，按当前语言取（`ref.read`：语言在启动期固定，
    // 不因为切语言重建整个地址簿状态、丢用户已保存的地址）。
    entries: previewAddressBookEntriesFor(ref.read(appConfigProvider).language),
  );

  AddressBookEntry addAddress(AddressBookDraft draft) {
    final entries = draft.isDefault
        ? _clearDefault(state.entries)
        : List<AddressBookEntry>.of(state.entries);
    final entry = AddressBookEntry(
      id: 'address-${state.sequence + 1}',
      name: draft.name.trim(),
      phone: draft.phone.trim(),
      region: draft.region.trim(),
      detail: draft.detail.trim(),
      tag: draft.tag,
      isDefault: draft.isDefault || entries.isEmpty,
      provinceCode: draft.provinceCode,
      cityCode: draft.cityCode,
      districtCode: draft.districtCode,
    );
    entries.add(entry);
    state = state.copyWith(
      entries: List<AddressBookEntry>.unmodifiable(entries),
      sequence: state.sequence + 1,
    );
    return entry;
  }

  AddressBookEntry updateAddress({
    required String id,
    required AddressBookDraft draft,
  }) {
    final entries = draft.isDefault
        ? _clearDefault(state.entries)
        : List<AddressBookEntry>.of(state.entries);
    final index = entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return addAddress(draft);
    final entry = AddressBookEntry(
      id: id,
      name: draft.name.trim(),
      phone: draft.phone.trim(),
      region: draft.region.trim(),
      detail: draft.detail.trim(),
      tag: draft.tag,
      isDefault: draft.isDefault || entries.length == 1,
      provinceCode: draft.provinceCode,
      cityCode: draft.cityCode,
      districtCode: draft.districtCode,
    );
    entries[index] = entry;
    state = state.copyWith(
      entries: List<AddressBookEntry>.unmodifiable(entries),
    );
    return entry;
  }

  void deleteAddress(String id) {
    var entries = state.entries
        .where((entry) => entry.id != id)
        .toList(growable: true);
    if (entries.isNotEmpty && !entries.any((entry) => entry.isDefault)) {
      entries[0] = entries[0].copyWith(isDefault: true);
    }
    state = state.copyWith(
      entries: List<AddressBookEntry>.unmodifiable(entries),
    );
  }

  void setDefaultAddress(String id) {
    state = state.copyWith(
      entries: List<AddressBookEntry>.unmodifiable([
        for (final entry in state.entries)
          entry.copyWith(isDefault: entry.id == id),
      ]),
    );
  }

  List<AddressBookEntry> _clearDefault(List<AddressBookEntry> entries) => [
    for (final entry in entries) entry.copyWith(isDefault: false),
  ];
}
