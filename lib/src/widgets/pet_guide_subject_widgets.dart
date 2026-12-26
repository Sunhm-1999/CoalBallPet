/// 新手指南里「这是谁 + 品种重点 + 换宠物」这三块的共享组件（2026-10-20 重构）。
///
/// 为什么独立成文件：入口页要「当前宠物卡 + 品种速览」，换宠物弹层又要复用同一枚
/// 头像与同一套「宠物名 + 品种」文案；放在页面里会让页面再长一截，也不方便章节页将来
/// 复用（AGENTS §56–§58：同构结构只写一份）。
///
/// 边界：
/// * 本文件只做**展示**，不读 Provider、不发请求；账号宠物清单由调用方传进来。
/// * 弹层骨架走全 App 共享的 [PetInfoSheet]（§57），不另写手柄 / 标题 / 关闭键。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../data/pet_breed_catalog.dart';
import '../home/home_models.dart';
import '../pet_guide/pet_guide_messages.dart';
import '../pet_guide/pet_guide_models.dart';
import '../theme/pet_tokens.dart';
import 'common_messages.dart';
import 'pet_action_button.dart';
import 'pet_avatar_image.dart';
import 'pet_row_avatar.dart';
import 'pet_header_avatar.dart';
import 'pet_info_sheet.dart';
import 'shared_pet_owner_tag.dart';

import '../theme/pet_typography.dart';

/// 头像 / 列表行里的小尺寸。
/// 新手指南的**视觉比例**：图标 / 插画 / 头像跟着页面宽度走，不再写死某一档。
///
/// 用户口径 2026-10-28（逐字）：「新手指南页面，除了返回按钮，其他图片图标的大小根据
/// 页面适配一下，要好看、舒适」——以 375dp 宽为设计基准：窄屏（320）收到 0.92，
/// 宽屏（430+）放到 1.18，中间线性。返回键不在这一套里（它是全 App 统一的 44dp 触控）。
double guideVisualScaleOf(BuildContext context) =>
    (MediaQuery.sizeOf(context).width / 375).clamp(0.92, 1.18);

/// 宠物卡行内头像的**基准**边长（实际再乘页面比例，见 [guideVisualScaleOf]）。
const double _rowAvatarSize = 48;
const double _rowAvatarRadius = 18;

/// 品种的展示名：目录里认得出就用目录的本地化名，认不出（自由文案）原样展示。
///
/// 与「能不能吃」的 `petFoodAudienceName` 同一口径，但这边只处理品种一段文字。
String petGuideBreedLabel(String? breed, AppLanguage language) {
  final trimmed = breed?.trim() ?? '';
  if (trimmed.isEmpty) return '';
  return petBreedDisplayName(trimmed, language);
}

/// 宠物头像：服务端签名头像优先；没有时按**品种头像**兜底，认不出品种才落物种素材。
///
/// 复用全 App 唯一的宠物头像出口 [PetAvatarImage]（§57），不在这里另写一份
/// 「网络图 + 兜底 + 解码宽度」的口径。
class PetGuideSubjectAvatar extends StatelessWidget {
  const PetGuideSubjectAvatar({
    required this.subject,
    required this.size,
    required this.radius,
    super.key,
  });

  final PetGuideSubject subject;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // 2026-11-24：视觉与「切换宠物」弹窗同款（`PetRowAvatar`），尺寸仍走调用方；
    // 账号宠物缺头像时回落物种素材（与「能不能吃」的 `_audienceAvatarArtwork` 同口径）。
    final fallbackAsset = subject.species.isCat
        ? PetAssets.petCat
        : PetAssets.petSamoyed;
    return PetRowAvatar(
      size: size,
      asset: fallbackAsset,
      networkUrl: subject.avatarUrl,
      imageKey: ValueKey<String>(
        'pet-guide-avatar-${subject.petId ?? 'generic'}',
      ),
      paw: subject.isGeneric,
    );
  }
}

/// 入口页顶部那张**当前宠物卡**：告诉用户「这份指南是给谁看的」，并给出换宠物入口。
///
/// 与「能不能吃」的 `PetFoodAudienceCard` **同一套版式**（用户口径 2026-10-20：
/// 「怎么宠物切换模块跟能不能吃里面的不一样」）：
/// * 头像＝毛球小屋左上角那枚 [PetHeaderAvatar]（56dp 抛光环 + 性别底色 + 左下角徽章）；
/// * 名字下一行只放「品种」，分享来的宠物在同一行追一句「由 XX 分享」；
/// * 换宠物走同一枚珊瑚主行动胶囊。
///
/// 改前这里是本页自己的 52dp 圆角小图，副标题把「品种 · 类型档」拼成两行，被换宠物
/// 按钮一挤就截断成「大…」。类型档是**指南内容**的划分，不是这张卡要回答的问题——
/// 它已经由下面的「品种重点速览」体现，卡里不再重复。
class PetGuideSubjectCard extends StatelessWidget {
  const PetGuideSubjectCard({
    required this.subject,
    required this.breedLabel,
    required this.messages,
    this.onSwitch,
    super.key,
  });

  final PetGuideSubject subject;

  /// 本地化品种名；没填品种时为空串。
  final String breedLabel;

  final PetGuideMessageCatalog messages;

  /// 换宠物；为 null 时（物种通用档 / 只有一只宠物）不显示按钮。
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    final name = subject.isGeneric
        ? messages.speciesGuideName(subject.species)
        : (subject.name ?? '').trim();
    final breedLine = subject.isGeneric
        ? messages.speciesName(subject.species)
        : (breedLabel.isNotEmpty
              ? breedLabel
              : messages.speciesName(subject.species));
    final owner = subject.sharedByDisplayName?.trim();
    final ownerTag = (owner == null || owner.isEmpty)
        ? null
        : messages.sharedByLabel(owner);
    return Container(
      key: const ValueKey('pet-guide-subject-card'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.sm,
      ),
      child: Row(
        children: [
          // 头像＝毛球小屋左上角那枚，与「能不能吃」逐像素同一份实现（`PetHeaderAvatar`
          // 的几何固定、不开放给调用方）。账号宠物缺图回落物种素材，物种通用档画爪印。
          PetHeaderAvatar(
            asset: subject.species.isCat
                ? PetAssets.petCat
                : PetAssets.petSamoyed,
            networkUrl: subject.avatarUrl,
            sex: subject.sex,
            icon: subject.isGeneric ? LucideIcons.pawPrint : null,
            language: messages.language,
            imageKey: ValueKey<String>(
              'pet-guide-header-avatar-${subject.petId ?? 'generic'}',
            ),
            badgeKey: ValueKey<String>(
              'pet-guide-header-avatar-sex-${subject.petId ?? 'generic'}',
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 名字 + 分享来源小标同行（与「能不能吃」/ 切换宠物弹窗同一处口径）：
                // 小标是青灰那支独立组件，不再拼进下面那行「品种」副标题。
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        textScaler: PetType.fixedTextScaler,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.body,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                          fontFamily: PetFonts.sans,
                        ),
                      ),
                    ),
                    if (ownerTag != null) ...[
                      const SizedBox(width: PetSpacing.s2),
                      Flexible(child: SharedPetOwnerTag(text: ownerTag)),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  breedLine,
                  textScaler: PetType.fixedTextScaler,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontFamily: PetFonts.sans,
                  ),
                ),
              ],
            ),
          ),
          if (onSwitch != null) ...[
            const SizedBox(width: PetSpacing.s2),
            // 与「能不能吃」的「换宠物」同一枚主行动胶囊（2026-12-03 统一口径）。
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PetPrimaryActionButton(
                  label: messages.switchPetLabel,
                  onTap: onSwitch,
                  semanticLabel: messages.switchPetSemantic,
                  height: PetSizes.controlSmall,
                  radius: PetRadius.glassControl,
                  fontSize: PetTextSize.label,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                  ),
                  leading: const Icon(
                    LucideIcons.arrowLeftRight,
                    size: 16,
                    color: PetColors.onCoral,
                  ),
                  leadingGap: PetSpacing.s1,
                  faceKey: const ValueKey('pet-guide-switch-pet'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 入口页的**三条重点**：这一只宠物最该先做的事。
///
/// 2026-10-20 重排（用户口径：「新手指南页面的排版、ui 很奇怪」）：这里不再是一张
/// 白卡——宠物卡、重点卡、四张章节卡三种白块叠在一起时，重点卡既没有宠物卡那种
/// 主视觉、又自带一条与模块标题同构的「竖条 + 粗体」，读起来像页面上第三个标题。
///
/// 2026-10-20 方案 A（用户选定：「白卡清单 + 勾选号」）：三条重点**重新收进一张白卡**，
/// 材质与章节卡同族（`surface` + `surfaceBorder` + `page cardRadius` + `xs` 影 + 16 内距），
/// 行首由 1/2/3 数字改成**珊瑚勾**——三条是「优先级清单」而不是「第几步」，勾与四章的
/// `01`~`04` 分别是两种语义，页面上因此只剩一套数字；分区也不再依赖小标签。
///
/// 2026-11-18 用户选定「方案 A 珊瑚印章」：行首徽章 20 → 22dp，浅珊瑚底换成
/// **品牌渐变实心圆 + 白勾 + 顶部内高光 + 珊瑚落影**；勾的字号 12 → 15.4dp
/// （墨迹约 8.4 → 10.8dp）。徽章与首行文字视觉居中，文案、卡片结构与间距不变。
///
/// 文案：2026-10-21 起优先用**品种级**文案（`pet_guide_breed_must_do.dart`），目录没
/// 覆盖的品种回落类型档 `quickWins`，没品种时回落物种通用的三条。
class PetGuideBreedSpotlight extends StatelessWidget {
  const PetGuideBreedSpotlight({required this.items, super.key});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('pet-guide-breed-spotlight'),
      padding: PetGuideStyle.quickWinsCardPadding,
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              const SizedBox(height: PetGuideStyle.quickWinsRowGap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 勾号徽章（方案 A · 珊瑚印章）：22dp 品牌渐变实心圆 + 白勾，
                // 顶部 30% 白内高光 / 底部 10% 内影 / 珊瑚 22% 落影，让它从白卡上立起来。
                const _GuideMustDoMark(),
                const SizedBox(width: PetSpacing.s2),
                // 22dp 徽章比 21.11dp 的首行行高多 0.89dp，start 对齐时两者中心只差
                // 0.44dp，已视觉居中；原先给 20dp 徽章补的 1dp 文案下移不再需要
                // （那会让徽章比首行高 1.5dp）。
                Expanded(
                  child: Text(
                    items[index],
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.body,
                      fontFamily: PetFonts.sans,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 「新手必做」行首的**勾号徽章**（2026-11-18 方案 A「珊瑚印章」）。
///
/// 22dp 品牌渐变实心圆 + 白勾：圆面取 [PetColors.referenceGradient]（与全 App 主行动
/// 按钮同一族），顶部 30% 白内高光、底部 10% #9A2E45 内影把平色拉出一点厚度，珊瑚 22%
/// 落影让它在纯白卡上浮起来。勾不承载语义（右侧文案才是），不加 `semanticLabel`，
/// [Icon] 自带的 `ExcludeSemantics` 会把它挡在语义树外。
class _GuideMustDoMark extends StatelessWidget {
  const _GuideMustDoMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetGuideStyle.quickWinsMarkSize,
      height: PetGuideStyle.quickWinsMarkSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: PetColors.referenceGradient,
        boxShadow: PetGuideStyle.quickWinsMarkShadow,
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 顶部内高光：白 30% 从顶边渐隐到 58%。
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    PetGuideStyle.quickWinsMarkHighlight,
                    const Color(0x00FFFFFF),
                  ],
                  stops: const <double>[
                    0,
                    PetGuideStyle.quickWinsMarkHighlightStop,
                  ],
                ),
              ),
            ),
            // 底部内影：#9A2E45 10% 从 55% 渐显到底边。
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    const Color(0x00125098),
                    PetGuideStyle.quickWinsMarkShade,
                  ],
                  stops: const <double>[
                    PetGuideStyle.quickWinsMarkShadeStop,
                    1,
                  ],
                ),
              ),
            ),
            const Center(
              child: Icon(
                LucideIcons.check,
                size: PetGuideStyle.quickWinsMarkIconSize,
                color: PetColors.onCoral,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 打开「换宠物」选择器；返回用户选中的宠物，取消时返回 null。
///
/// **骨架走全 App 共享的信息清单弹层** [PetInfoSheet]：账号里现有的宠物逐行列出，
/// 当前那行高亮、行尾一枚勾号。弹层只列账号里有宠物（用户口径 2026-10-16 的
/// 「看我家另一只」用法），没有搜索——换品种的探索用法不属于这一页。
Future<HomePet?> showPetGuidePetPicker(
  BuildContext context, {
  required List<HomePet> pets,
  required String? selectedPetId,
  required PetGuideMessageCatalog messages,
  required CommonMessageCatalog commonMessages,
}) {
  return showModalBottomSheet<HomePet>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => PetInfoSheet(
      keyPrefix: 'pet-guide-subject',
      // 宠物卡片走**白底无描边**（用户口径 2026-10-20：与毛球小屋「切换宠物」对齐，
      // 去掉灰色描边与浅红底，当前那行只留行尾勾号）。
      plainRows: true,
      title: messages.petPickerTitle,
      messages: commonMessages,
      centerTitle: true,
      rows: [
        if (pets.isEmpty)
          PetInfoSheetRow(
            icon: LucideIcons.pawPrint,
            iconColor: PetColors.textTertiary,
            title: messages.petPickerEmpty,
          )
        else
          for (final pet in pets)
            PetInfoSheetRow(
              icon: LucideIcons.pawPrint,
              iconColor: PetColors.coral,
              id: pet.petId,
              leading: _PickerAvatar(subject: PetGuideSubject.fromHomePet(pet)),
              title: pet.name,
              subtitle: _petSubtitle(pet, messages),
              titleBadge: _ownerTag(pet, messages),
              trailingCheck: pet.petId == selectedPetId,
              highlight: pet.petId == selectedPetId,
              onTap: () => Navigator.of(sheetContext).pop(pet),
            ),
      ],
    ),
  );
}

/// 弹层行的副标题：品种展示名，没填品种时回落物种名。
String _petSubtitle(HomePet pet, PetGuideMessageCatalog messages) {
  final breed = petGuideBreedLabel(pet.breed, messages.language);
  if (breed.isNotEmpty) return breed;
  return switch (pet.species) {
    HomePetSpecies.cat => messages.speciesName(PetGuideSpecies.cat),
    HomePetSpecies.dog => messages.speciesName(PetGuideSpecies.dog),
    HomePetSpecies.unknown => messages.speciesName(PetGuideSpecies.dog),
  };
}

/// 弹层行标题右侧的分享来源小标；账号自己的宠物返回 null。
String? _ownerTag(HomePet pet, PetGuideMessageCatalog messages) {
  final sharedBy = pet.sharedByDisplayName?.trim();
  if (sharedBy == null || sharedBy.isEmpty) return null;
  return messages.sharedByLabel(sharedBy);
}

/// 弹层行里的小头像：尺寸比宠物卡小一档，其余取图口径与 [PetGuideSubjectAvatar] 一致。
class _PickerAvatar extends StatelessWidget {
  const _PickerAvatar({required this.subject});

  final PetGuideSubject subject;

  @override
  Widget build(BuildContext context) {
    return PetGuideSubjectAvatar(
      subject: subject,
      size: _rowAvatarSize * guideVisualScaleOf(context),
      radius: _rowAvatarRadius,
    );
  }
}
