import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/pet_tokens.dart';
import 'pet_sex.dart';

// 国际化口径（2026-10-08）：中文表**逐字不变**，英文展示数据并列成 `xxxEn` 表，
// 由 `xxxFor(language)` 选表（与 `pet_breed_catalog.dart` 同一口径）。
// `petId` / `image` / `time` / 单位（`ml` / `g` / `kg` / `min`）是值，任何语言下都不变；
// `name` 是**演示宠物名＝用户数据**，两表一致、不翻译。

class PetDemoProfile {
  const PetDemoProfile({
    this.petId,
    required this.name,
    required this.meta,
    required this.image,
    this.networkImageUrl,
    required this.companionDays,
    required this.weight,
    required this.waterCount,
    required this.waterTotal,
    required this.mealCount,
    required this.mealTotal,
    required this.activityMinutes,
    this.sex = PetSex.unknown,
    this.sharedByDisplayName,
  });

  final String? petId;
  final String name;
  final String meta;
  final String image;
  final String? networkImageUrl;
  final int companionDays;
  final double weight;
  final int waterCount;
  final String waterTotal;
  final int mealCount;
  final String mealTotal;
  final int activityMinutes;
  final PetSex sex;
  final String? sharedByDisplayName;
}

const demoPets = <PetDemoProfile>[
  PetDemoProfile(
    petId: 'pet-mq',
    name: '毛球',
    meta: '萨摩耶 · 2 岁',
    image: PetAssets.petSamoyed,
    companionDays: 936,
    weight: 8.2,
    waterCount: 4,
    waterTotal: '约 320ml',
    mealCount: 2,
    mealTotal: '共 85g',
    activityMinutes: 68,
    sex: PetSex.male,
  ),
  PetDemoProfile(
    petId: 'pet-ng',
    name: '年糕',
    meta: '英短 · 8个月',
    image: PetAssets.petCat,
    companionDays: 248,
    weight: 4.6,
    waterCount: 5,
    waterTotal: '约 210ml',
    mealCount: 3,
    mealTotal: '共 72g',
    activityMinutes: 46,
    sex: PetSex.female,
  ),
];

/// [demoPets] 的英文展示数据（`petId` / `name` / 图片与数值字段一一对应）。
///
/// `name` 是演示宠物名＝用户数据，与中文表一致不翻译。
const demoPetsEn = <PetDemoProfile>[
  PetDemoProfile(
    petId: 'pet-mq',
    name: '毛球',
    meta: 'Samoyed · 2 yrs',
    image: PetAssets.petSamoyed,
    companionDays: 936,
    weight: 8.2,
    waterCount: 4,
    waterTotal: '~320ml',
    mealCount: 2,
    mealTotal: '85g total',
    activityMinutes: 68,
    sex: PetSex.male,
  ),
  PetDemoProfile(
    petId: 'pet-ng',
    name: '年糕',
    meta: 'British Shorthair · 8 mo',
    image: PetAssets.petCat,
    companionDays: 248,
    weight: 4.6,
    waterCount: 5,
    waterTotal: '~210ml',
    mealCount: 3,
    mealTotal: '72g total',
    activityMinutes: 46,
    sex: PetSex.female,
  ),
];

/// 按语言选演示宠物档案表（英文缺失时回落中文表）。
List<PetDemoProfile> demoPetsFor(AppLanguage language) =>
    language == AppLanguage.english ? demoPetsEn : demoPets;

enum HomeRecordKind { water, meal, toilet, weight, walk, moment }

extension HomeRecordKindUi on HomeRecordKind {
  /// 中文标签（默认口径；既有调用点逐字不变）。多语言展示请用 [labelFor]。
  String get label => labelFor(AppLanguage.chinese);

  /// 按语言取标签。
  String labelFor(AppLanguage language) => switch (this) {
    HomeRecordKind.water => language == AppLanguage.english ? 'Water' : '喝水',
    HomeRecordKind.meal => language == AppLanguage.english ? 'Meal' : '进食',
    HomeRecordKind.toilet => language == AppLanguage.english ? 'Poop' : '便便',
    HomeRecordKind.weight => language == AppLanguage.english ? 'Weight' : '体重',
    HomeRecordKind.walk =>
      language == AppLanguage.english ? 'Walk / play' : '遛弯 / 互动',
    HomeRecordKind.moment =>
      language == AppLanguage.english ? 'Moments' : '生活瞬间',
  };

  /// 中文记录弹层标题（默认口径）。多语言展示请用 [sheetTitleFor]。
  String get sheetTitle => sheetTitleFor(AppLanguage.chinese);

  /// 按语言取记录弹层标题。
  String sheetTitleFor(AppLanguage language) => switch (this) {
    HomeRecordKind.water =>
      language == AppLanguage.english ? 'Log water' : '记录饮水',
    HomeRecordKind.meal =>
      language == AppLanguage.english ? 'Log a meal' : '记录喂食',
    HomeRecordKind.toilet =>
      language == AppLanguage.english ? 'Log poop' : '记录便便',
    HomeRecordKind.weight =>
      language == AppLanguage.english ? 'Log weight' : '记录体重',
    HomeRecordKind.walk =>
      language == AppLanguage.english ? 'Log a walk / play' : '记录遛弯 / 互动',
    HomeRecordKind.moment =>
      language == AppLanguage.english ? 'Log a moment' : '记录生活瞬间',
  };

  String get symbol => switch (this) {
    HomeRecordKind.water => '≈',
    HomeRecordKind.meal => '●',
    HomeRecordKind.toilet => '♧',
    HomeRecordKind.weight => '↗',
    HomeRecordKind.walk => '⌂',
    HomeRecordKind.moment => '♥',
  };

  Color get background => switch (this) {
    HomeRecordKind.water => PetColors.sky,
    HomeRecordKind.meal => const Color(0xFFF9E4A5),
    HomeRecordKind.toilet => PetColors.peach,
    HomeRecordKind.weight => PetColors.sage,
    HomeRecordKind.walk => PetColors.sage,
    HomeRecordKind.moment => const Color(0xFFFFE5DF),
  };

  Color get foreground => switch (this) {
    HomeRecordKind.water => const Color(0xFF4D879D),
    HomeRecordKind.meal => const Color(0xFFA7751B),
    HomeRecordKind.toilet => const Color(0xFFB7664E),
    HomeRecordKind.weight => const Color(0xFF688166),
    HomeRecordKind.walk => const Color(0xFF688166),
    HomeRecordKind.moment => PetColors.coral,
  };

  /// 快捷选项（中文，默认口径）。多语言展示请用 [optionsFor]。
  List<String> get options => optionsFor(AppLanguage.chinese);

  /// 按语言取快捷选项；带单位的数值是数据，只译文字部分。
  List<String> optionsFor(AppLanguage language) => switch (this) {
    HomeRecordKind.water => const ['80ml', '120ml', '200ml'],
    HomeRecordKind.meal => const ['30g', '45g', '60g'],
    HomeRecordKind.toilet =>
      language == AppLanguage.english
          ? const ['Looks good', 'A bit soft', 'A bit hard']
          : const ['状态良好', '偏软', '偏硬'],
    HomeRecordKind.weight => const ['8.1kg', '8.2kg', '8.3kg'],
    HomeRecordKind.walk =>
      language == AppLanguage.english
          ? const ['Walk 30min', 'Play 20min', 'Train 15min']
          : const ['遛弯 30min', '玩耍 20min', '训练 15min'],
    HomeRecordKind.moment => const [],
  };
}

class HomeRecordData {
  const HomeRecordData({
    required this.time,
    required this.title,
    required this.detail,
    required this.kind,
    this.status = 'AI 已读取',
  });

  /// 记录时刻（`HH:mm`），数据值。
  final String time;
  final String title;
  final String detail;
  final HomeRecordKind kind;

  /// 记录来源标签（中文默认口径）；英文表在每项上显式给出英文来源。
  final String status;
}

const initialHomeRecords = <HomeRecordData>[
  HomeRecordData(
    time: '14:18',
    title: '喝水 120ml',
    detail: '手动记录 · 状态正常',
    kind: HomeRecordKind.water,
  ),
  HomeRecordData(
    time: '12:30',
    title: '便便状态良好',
    detail: '手动记录 · 软硬适中',
    kind: HomeRecordKind.toilet,
  ),
  HomeRecordData(
    time: '08:30',
    title: '早餐 45g',
    detail: '智能喂食器自动记录',
    kind: HomeRecordKind.meal,
    status: '设备',
  ),
  HomeRecordData(
    time: '07:40',
    title: '和家长遛弯 30min',
    detail: '手动记录 · 精神状态很好',
    kind: HomeRecordKind.walk,
  ),
];

/// [initialHomeRecords] 的英文展示数据（时刻 / 数值单位是数据，保持原样）。
const initialHomeRecordsEn = <HomeRecordData>[
  HomeRecordData(
    time: '14:18',
    title: 'Water 120ml',
    detail: 'Logged manually · looks normal',
    kind: HomeRecordKind.water,
    status: 'Read by AI',
  ),
  HomeRecordData(
    time: '12:30',
    title: 'Poop looks normal',
    detail: 'Logged manually · firmness is fine',
    kind: HomeRecordKind.toilet,
    status: 'Read by AI',
  ),
  HomeRecordData(
    time: '08:30',
    title: 'Breakfast 45g',
    detail: 'Recorded by the smart feeder',
    kind: HomeRecordKind.meal,
    status: 'Device',
  ),
  HomeRecordData(
    time: '07:40',
    title: 'Walked 30min with you',
    detail: 'Logged manually · great energy',
    kind: HomeRecordKind.walk,
    status: 'Read by AI',
  ),
];
