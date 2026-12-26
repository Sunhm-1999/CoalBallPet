import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../pet_policy/pet_policy_messages.dart';
import '../profile/china_region.dart';
import '../theme/pet_tokens.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

/// 城市选择结果：省 + 市（展示名已处理直辖市占位市名）。
final class PetPolicyRegionPick {
  const PetPolicyRegionPick({
    required this.provinceName,
    required this.cityName,
    required this.cityCode,
  });

  final String provinceName;

  /// 展示用市名；直辖市 / 省直辖县为省名（如「北京市」而不是「市辖区」）。
  final String cityName;

  final String cityCode;
}

/// 养宠政策页的城市选择弹层：**左右两列可滑动列表**（省 / 市）。
///
/// 用户口径（附参考图）：「养宠政策右上角点击切换城市参考这个，就是一个左右滑动列表」。
/// 左列省、右列市；点省切换右列数据，**点市直接选中并关闭弹层**。
///
/// 用户口径 2026-10-19：「弹窗里面，不需要横线和竖线……是不是点击右边的直接选」——据此
/// 去掉顶栏那条横线、两列之间的竖线，以及原来的「确认」按钮：右列点哪座城市就直接返回
/// 那一座，不用再点一次确认。
///
/// 同日复核（「地点应该左右居中呀，就是整个两列模块，然后你的叉号按钮位置不对，参考其他
/// 弹窗，然后你少了标题文案居中」）：弹窗左右补上与其它弹层同一档的留白，**两列模块整体
/// 左右居中**；顶栏照其它弹层那一套「左侧占位 + 居中标题（选择城市）+ 右上角叉号」，
/// 叉号落在右留白之内。
///
/// 数据复用商城地址簿的 [chinaProvinces]（31 个省级行政区、342 个市级），
/// 不另维护一份省市表。直辖市在数据里的市名是「市辖区」占位值，展示时用省名代替。
Future<PetPolicyRegionPick?> showPetPolicyRegionPicker({
  required BuildContext context,
  required PetPolicyMessageCatalog messages,
  String? selectedCityName,
  String? fallbackCityName,
}) {
  return showModalBottomSheet<PetPolicyRegionPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) => _PetPolicyRegionSheet(
      messages: messages,
      initialCityName: selectedCityName ?? fallbackCityName,
    ),
  );
}

class _PetPolicyRegionSheet extends StatefulWidget {
  const _PetPolicyRegionSheet({
    required this.messages,
    required this.initialCityName,
  });

  final PetPolicyMessageCatalog messages;
  final String? initialCityName;

  @override
  State<_PetPolicyRegionSheet> createState() => _PetPolicyRegionSheetState();
}

class _PetPolicyRegionSheetState extends State<_PetPolicyRegionSheet> {
  /// 单行高度：与参考图的大字行高接近，也保证 44dp 以上热区。
  static const double _rowExtent = 46;

  late int _provinceIndex;
  late int _cityIndex;
  late final ScrollController _provinceScroll;
  late final ScrollController _cityScroll;

  List<ChinaRegion> get _provinces => chinaProvinces;

  ChinaRegion get _province => _provinces[_provinceIndex];

  List<ChinaRegion> get _cities => _province.children;

  @override
  void initState() {
    super.initState();
    final initial = _locate(widget.initialCityName);
    _provinceIndex = initial?.provinceIndex ?? 0;
    // `-1`＝右列没有预选项：用户点哪座城市就直接选中并关闭（见 [_selectCity]）。
    _cityIndex = initial?.cityIndex ?? -1;
    _provinceScroll = ScrollController(
      initialScrollOffset: _provinceIndex * _rowExtent,
    );
    _cityScroll = ScrollController(
      initialScrollOffset: math.max(0, _cityIndex) * _rowExtent,
    );
  }

  @override
  void dispose() {
    _provinceScroll.dispose();
    _cityScroll.dispose();
    super.dispose();
  }

  /// 在省市表里按名字找初始位置（「杭州市」/「杭州」/「北京市」都能对上）。
  ({int provinceIndex, int cityIndex})? _locate(String? raw) {
    final name = raw?.trim() ?? '';
    if (name.isEmpty) return null;
    final target = _normalize(name);
    for (var p = 0; p < _provinces.length; p++) {
      final province = _provinces[p];
      // 直辖市：省名本身就是要选的「市」。
      if (_normalize(province.name) == target) {
        return (provinceIndex: p, cityIndex: 0);
      }
      for (var c = 0; c < province.children.length; c++) {
        if (_normalize(province.children[c].name) == target) {
          return (provinceIndex: p, cityIndex: c);
        }
      }
    }
    return null;
  }

  static String _normalize(String value) {
    var result = value.trim();
    for (final suffix in const <String>['特别行政区', '自治区', '省', '市']) {
      if (result.endsWith(suffix) && result.length > suffix.length) {
        result = result.substring(0, result.length - suffix.length);
        break;
      }
    }
    return result;
  }

  void _selectProvince(int index) {
    if (index == _provinceIndex) return;
    setState(() {
      _provinceIndex = index;
      // 换省后右列不预选任何市：预选第一项会让用户误以为已经选好了（用户口径 2026-10-19：
      // 「选择一个左边的一个，右边自动选择了一个」）。点哪座城市就直接返回哪一座。
      _cityIndex = -1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _cityScroll.hasClients) {
        _cityScroll.jumpTo(0);
      }
    });
  }

  /// 点右列城市＝**直接选中并关闭弹层**（不再需要「确认」按钮）。
  void _selectCity(int index) {
    Navigator.of(context).pop(_pickCity(index));
  }

  String _provinceLabel(ChinaRegion province) =>
      province.displayName(widget.messages.language);

  /// 右列一项的展示名：占位市名（市辖区）用省名，普通市用市名。
  String _cityLabel(ChinaRegion city) => isChinaPlaceholderCityName(city.name)
      ? _provinceLabel(_province)
      : city.name;

  PetPolicyRegionPick _pickCity(int index) {
    final city = _cities[index];
    return PetPolicyRegionPick(
      provinceName: _province.name,
      cityName: isChinaPlaceholderCityName(city.name)
          ? _province.name
          : city.name,
      cityCode: city.code,
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final sheetHeight = math.min(
      440 + safeBottom,
      MediaQuery.sizeOf(context).height * 0.68,
    );
    return PetBottomSheetSurface(
      key: const ValueKey('pet-policy-region-sheet'),
      constraints: BoxConstraints.tightFor(height: sheetHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          // 与其它弹层同一档左右留白：两列模块整体在弹窗里左右居中，叉号也落在这条留白内。
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s5),
          child: Column(
            children: [
              SizedBox(
                height: 52,
                child: Row(
                  children: [
                    // 左侧给与叉号同宽的占位，居中标题才会落在整条弹窗的中线上
                    // （与其它弹层同一套顶栏：占位 + 居中标题 + 右上角叉号）。
                    const SizedBox(width: 40),
                    Expanded(
                      child: Text(
                        widget.messages.citySheetTitle,
                        textAlign: TextAlign.center,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    PrototypeDialogCloseButton(
                      key: const ValueKey('pet-policy-region-close'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _RegionColumn(
                        key: const ValueKey('pet-policy-region-provinces'),
                        controller: _provinceScroll,
                        itemCount: _provinces.length,
                        selectedIndex: _provinceIndex,
                        labelFor: (index) => _provinceLabel(_provinces[index]),
                        onSelected: _selectProvince,
                      ),
                    ),
                    Expanded(
                      child: _RegionColumn(
                        key: const ValueKey('pet-policy-region-cities'),
                        controller: _cityScroll,
                        itemCount: _cities.length,
                        selectedIndex: _cityIndex,
                        labelFor: (index) => _cityLabel(_cities[index]),
                        onSelected: _selectCity,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一列可滑动选项：每行 46dp，选中行极淡暖粉底 + 1.5dp 珊瑚实边，文字不变。
class _RegionColumn extends StatelessWidget {
  const _RegionColumn({
    required this.controller,
    required this.itemCount,
    required this.selectedIndex,
    required this.labelFor,
    required this.onSelected,
    super.key,
  });

  final ScrollController controller;
  final int itemCount;
  final int selectedIndex;
  final String Function(int index) labelFor;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      itemExtent: _PetPolicyRegionSheetState._rowExtent,
      itemCount: itemCount,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemBuilder: (context, index) {
        final selected = index == selectedIndex;
        return PetPressable(
          onTap: () => onSelected(index),
          borderRadius: PetRadius.sm,
          semanticLabel: labelFor(index),
          feedback: PetPressFeedback.none,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
              // 文案字号 / 字色 / 字重保持未选中态，不再随选中加粗换色。
              color: selected ? PetListSelectStyle.face : Colors.transparent,
              border: selected ? PetListSelectStyle.border : null,
              borderRadius: BorderRadius.circular(PetRadius.sm),
            ),
            child: Text(
              labelFor(index),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetType.body,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        );
      },
    );
  }
}
