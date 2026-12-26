import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../data/pet_sex.dart';
import '../theme/pet_tokens.dart';
import 'pet_avatar_frame.dart';
import 'pet_avatar_image.dart';
import 'pet_gender.dart';

/// **毛球小屋左上角那枚宠物头像**（56dp 抛光环 + 性别底色 + 性别徽章）。
///
/// 收敛背景（AGENTS §56–§59）：这枚头像原先只写在 `home_header.dart` 里；2026-10-20
/// 用户口径「能不能吃页面的宠物的头像需要跟毛球小屋的左上角的一样」之后出现第二处，
/// 于是在写入第二处**之前**先收成这一份——两处几何、材质、边光、徽章位置逐像素同一份
/// 实现，调用方只换图源、性别与 key。
///
/// **几何固定、不开放给调用方**：要让两处「看起来一模一样」，就不能让调用方各传一套
/// 尺寸。外框 56 / 圆角 19 / 内衬 4 / 图裁切圆角 15 / 解码宽度 192 / 徽章 18dp
/// （边宽 2、离左下角 5）——全部是原顶栏那枚的取值。
class PetHeaderAvatar extends StatelessWidget {
  const PetHeaderAvatar({
    required this.imageKey,
    this.asset = PetAssets.petSamoyed,
    this.networkUrl,
    this.sex = PetSex.unknown,
    this.icon,
    this.badgeKey,
    this.language = AppLanguage.chinese,
    super.key,
  });

  /// 外框边长（= 毛球小屋顶栏那枚的 56dp）。
  static const double size = 56;

  /// 外框圆角 / 内衬 / 图裁切圆角（原顶栏取值）。
  static const double radius = 19;
  static const double inset = 4;
  static const double imageRadius = 15;

  /// 解码宽度：头顶那枚头像按 192 宽解码（与改造前逐值相同）。
  static const int decodeWidth = 192;

  /// 性别徽章：18dp、边宽 2、离框左下角各 5dp。
  static const double badgeSize = 18;
  static const double badgeBorderWidth = 2;
  static const double badgeInset = 5;

  /// 爪印图标占头像图位的比例（物种通用档没有具体头像图时用）。
  static const double iconScale = 0.5;

  /// 头像未就绪 / 无服务端头像时的本地素材。
  final String asset;

  /// 服务端头像地址；空 / 纯空白时直接用 [asset]。
  final String? networkUrl;

  /// 宠物性别：决定头像底色与左下角徽章（未知性别不画徽章，底色走暖杏兜底）。
  final PetSex sex;

  /// 传了图标就**不画照片**，改在同一个图位里画这枚图标（「能不能吃」的物种通用档
  /// 用它画爪印：不假装成某只具体的宠物）。
  final IconData? icon;

  /// 照片那张 `Image` 的 key（无 URL 时挂在兜底素材上，位置与改造前一致）。
  final Key imageKey;

  /// 性别徽章的 key（可选）。
  final Key? badgeKey;

  /// 徽章读屏文案的展示语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final paw = icon;
    return SizedBox(
      width: size,
      height: size,
      child: PetAvatarFrame(
        style: PetAvatarFrameStyle.polished,
        size: size,
        radius: radius,
        inset: inset,
        imageRadius: imageRadius,
        // 性别徽章压在最上层、盖过边光（未知性别不画）。
        badge: sex.isKnown
            ? Positioned(
                left: badgeInset,
                bottom: badgeInset,
                child: PetSexBadge(
                  key: badgeKey,
                  sex: sex,
                  size: badgeSize,
                  borderWidth: badgeBorderWidth,
                  language: language,
                ),
              )
            : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PetSexBackdrop(sex: sex),
            if (paw != null)
              Center(
                child: Icon(
                  paw,
                  size: size * iconScale,
                  color: PetColors.coralDeep,
                ),
              )
            else
              PetAvatarImage(
                asset: asset,
                networkUrl: networkUrl,
                imageKey: imageKey,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                decodeWidth: decodeWidth,
              ),
          ],
        ),
      ),
    );
  }
}
