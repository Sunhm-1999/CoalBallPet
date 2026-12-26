import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../profile/china_region.dart';
import '../profile/profile_messages.dart';
import 'pet_action_button.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'profile_birth_picker_widgets.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

/// 省市区三级选择弹层（通用）：选中返回 [ChinaRegionSelection]，取消返回 null。
///
/// 为什么要有它：收货地址表要求存行政区划编码（省/市/区各一级），而工程
/// 原有的地址表单只收「所在地区」自由文本——文本没法反查编码，也没有校验
/// 能力（用户写「上海徐汇」也能提交）。三级选择器把编码一次收齐，展示文本
/// 由三级名称拼出，两端不会再出现「同一地址两种写法」。
///
/// 复用[PetBirthMonthSheet]家族的弹层骨架与滚轮列（[PetBirthWheel]）
/// （`AGENTS.md` §56/§57/§59）：面板底色、标题行、关闭按钮、确定按钮、
/// 滚轮选中样式完全同构，差别只在列数与数据来源，因此只参数化、不复制。
///
/// [provinceCode]/[cityCode]/[districtCode] 传已有地址的编码时，滚轮会滚到
/// 已保存的位置；编码缺失或无效（老数据只有地区文本）时从第一项开始。
///
/// [language] 决定标题 / 确定按钮与**省级**滚轮名：省级走
/// `ChinaRegion.displayName(language)`；市 / 区县级数据源没有权威英文名，
/// 英文界面回落中文名（已知取舍：会出现「Jiangsu南京市玄武区」式中英混排）。
/// 返回的 [ChinaRegionSelection] 仍是**落库口径**（`regionText` 用中文值拼），
/// 展示请用 `displayRegionText(language)`。
Future<ChinaRegionSelection?> showPetRegionPicker(
  BuildContext context, {
  String? title,
  String provinceCode = '',
  String cityCode = '',
  String districtCode = '',
  AppLanguage language = AppLanguage.chinese,
}) {
  return showModalBottomSheet<ChinaRegionSelection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x3B0F172A),
    builder: (sheetContext) => _PetRegionPickerSheet(
      title: title ?? ProfileMessageCatalog(language).regionPickSemantic,
      language: language,
      initial: findChinaRegionSelection(
        provinceCode: provinceCode,
        cityCode: cityCode,
        districtCode: districtCode,
      ),
      safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
    ),
  );
}

class _PetRegionPickerSheet extends StatefulWidget {
  const _PetRegionPickerSheet({
    required this.title,
    required this.language,
    required this.initial,
    required this.safeBottom,
  });

  final String title;
  final AppLanguage language;
  final ChinaRegionSelection? initial;
  final double safeBottom;

  @override
  State<_PetRegionPickerSheet> createState() => _PetRegionPickerSheetState();
}

class _PetRegionPickerSheetState extends State<_PetRegionPickerSheet> {
  late int _provinceIndex;
  late int _cityIndex;
  late int _districtIndex;
  late final FixedExtentScrollController _provinceController;
  late final FixedExtentScrollController _cityController;
  late final FixedExtentScrollController _districtController;

  List<ChinaRegion> get _allProvinces => chinaProvinces;

  List<ChinaRegion> get _cities {
    final provinces = _allProvinces;
    if (_provinceIndex < 0 || _provinceIndex >= provinces.length) {
      return const <ChinaRegion>[];
    }
    return provinces[_provinceIndex].children;
  }

  List<ChinaRegion> get _districts {
    final cities = _cities;
    if (_cityIndex < 0 || _cityIndex >= cities.length) {
      return const <ChinaRegion>[];
    }
    return cities[_cityIndex].children;
  }

  @override
  void initState() {
    super.initState();
    final provinces = _allProvinces;
    final initial = widget.initial;
    _provinceIndex = initial == null
        ? 0
        : provinces
              .indexWhere((province) => province.code == initial.provinceCode)
              .clamp(0, provinces.isEmpty ? 0 : provinces.length - 1);
    final cities = _cities;
    _cityIndex = initial == null
        ? 0
        : cities
              .indexWhere((city) => city.code == initial.cityCode)
              .clamp(0, cities.isEmpty ? 0 : cities.length - 1);
    final districts = _districts;
    _districtIndex = initial == null
        ? 0
        : districts
              .indexWhere((district) => district.code == initial.districtCode)
              .clamp(0, districts.isEmpty ? 0 : districts.length - 1);
    _provinceController = FixedExtentScrollController(
      initialItem: _provinceIndex,
    );
    _cityController = FixedExtentScrollController(initialItem: _cityIndex);
    _districtController = FixedExtentScrollController(
      initialItem: _districtIndex,
    );
  }

  @override
  void dispose() {
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    super.dispose();
  }

  /// 换省：市与区都回到第一项，并把两个滚轮滚回顶部。
  ///
  /// 与出生年月选择器同一套做法（`PetBirthMonthSheet._selectYear`）：先 setState
  /// 换数据，再在下一帧把控制器归零——列表长度这时已经变了，帧内直接跳会撞上
  /// 旧的范围。
  void _selectProvince(int index) {
    if (index == _provinceIndex) return;
    setState(() {
      _provinceIndex = index;
      _cityIndex = 0;
      _districtIndex = 0;
    });
    _resetWheelAfterFrame(_cityController);
    _resetWheelAfterFrame(_districtController);
  }

  /// 换市：区回到第一项。
  void _selectCity(int index) {
    if (index == _cityIndex) return;
    setState(() {
      _cityIndex = index;
      _districtIndex = 0;
    });
    _resetWheelAfterFrame(_districtController);
  }

  void _resetWheelAfterFrame(FixedExtentScrollController controller) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !controller.hasClients) return;
      controller.jumpToItem(0);
    });
  }

  /// 当前三级选择；数据缺失（理论上不会发生）时返回 null，确定按钮置灰。
  ChinaRegionSelection? get _selection {
    final provinces = _allProvinces;
    final cities = _cities;
    final districts = _districts;
    if (provinces.isEmpty || cities.isEmpty || districts.isEmpty) return null;
    return ChinaRegionSelection(
      province: provinces[_provinceIndex],
      city: cities[_cityIndex],
      district: districts[_districtIndex],
    );
  }

  @override
  Widget build(BuildContext context) {
    final selection = _selection;
    return PetBottomSheetSurface(
      key: const ValueKey('pet-region-picker-sheet'),
      constraints: BoxConstraints.tightFor(height: 382 + widget.safeBottom),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 18 + widget.safeBottom),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 42),
              Expanded(
                child: Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    // 底部弹窗居中标题统一档（用户口径 2026-10-30）。
                    fontSize: PetTextSize.pageTitle,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                key: const ValueKey('pet-region-picker-close'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: PetBirthWheel(
                    key: const ValueKey('pet-region-wheel-province'),
                    controller: _provinceController,
                    itemCount: _allProvinces.length,
                    selectedIndex: _provinceIndex,
                    // 省级有英文展示名；市 / 区县级没有权威英文名，回落中文。
                    labelFor: (index) =>
                        _allProvinces[index].displayName(widget.language),
                    onSelected: _selectProvince,
                    shrinkToFit: true,
                  ),
                ),
                Expanded(
                  child: PetBirthWheel(
                    key: const ValueKey('pet-region-wheel-city'),
                    controller: _cityController,
                    itemCount: _cities.length,
                    selectedIndex: _cityIndex,
                    labelFor: (index) => _cities[index].name,
                    onSelected: _selectCity,
                    shrinkToFit: true,
                  ),
                ),
                Expanded(
                  child: PetBirthWheel(
                    key: const ValueKey('pet-region-wheel-district'),
                    controller: _districtController,
                    itemCount: _districts.length,
                    selectedIndex: _districtIndex,
                    labelFor: (index) => _districts[index].name,
                    onSelected: (index) =>
                        setState(() => _districtIndex = index),
                    shrinkToFit: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: PetPrimaryActionButton(
              key: const ValueKey('pet-region-picker-confirm'),
              label: ProfileMessageCatalog(widget.language).confirmLabel,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
              // 2026-10-15「所有这样的按钮都按新按钮规范做」）：几何沿用原值——铺满整
              // 宽、可见高 48、字 14 / w800，圆角并入规范的 PetRadius.control(16)；
              // key / 文案 / 回调一行未动。原实现是 M3 `FilledButton`（默认 labelLarge
              // 字号 14），没有按压缩放，反馈沿用 [PetPressFeedback.none]。
              // 区划数据缺失（`selection == null`，理论上不会发生）时原来是 M3 置灰
              // 不可点，换成共享按钮的禁用口径（米白平底 + 次要字色，见 §38）。
              onTap: selection == null
                  ? null
                  : () => Navigator.pop(context, selection),
              height: 48,
              fontSize: PetTextSize.button,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}
