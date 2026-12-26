import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 宠物**性别标识**：徽章（♂/♀）与头像里的性别底色。
///
/// 2026-10-26 用户口径（附 `icon-male.png` / `icon-female.png`：「性别男、性别女的
/// 图标也换一下」）：徽章原来是**自绘**的「渐变圆牌 + 白色 ♂/♀ 描边」（`_PetSexRimPainter`
/// / `_PetSexGlyphPainter` 两个 painter 已随本轮删除），现在直接显示成品贴纸
/// （[PetAssets.petSexMaleIcon] / [PetAssets.petSexFemaleIcon]）——贴纸自带蓝 / 粉色与
/// 立体感，因此不再套那层渐变圆底，避免「球上贴符号」的双层观感。
///
/// 尺寸 / 位置 / key / 读屏语义一律未动：`size` 仍是调用点给的徽章边长。
class PetSexBadge extends StatelessWidget {
  const PetSexBadge({
    required this.sex,
    this.size = 18,
    this.borderWidth = 2,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final PetSex sex;
  final double size;

  /// 旧版渐变圆牌的描边宽度：位图替换后不再参与绘制，保留参数是为了不改三个调用点。
  final double borderWidth;

  /// 展示语言（性别展示名与读屏文案）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    if (!sex.isKnown) return const SizedBox.shrink();
    return Semantics(
      label: sex.displayLabel(language),
      image: true,
      child: ExcludeSemantics(
        child: Image.asset(
          sex == PetSex.male
              ? PetAssets.petSexMaleIcon
              : PetAssets.petSexFemaleIcon,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// 性别配色（徽章本色/受光/收深 + 头像底色渐变两端）。取值全在 `pet_tokens.dart`。
class PetSexPalette {
  const PetSexPalette({
    required this.face,
    required this.light,
    required this.deep,
    required this.backdropTop,
    required this.backdropBottom,
  });

  final Color face;
  final Color light;
  final Color deep;
  final Color backdropTop;
  final Color backdropBottom;
}

/// 取某个性别的配色（未知走暖杏兜底；未知不画徽章，只有底色会用到它）。
PetSexPalette petSexPalette(PetSex sex) {
  switch (sex) {
    case PetSex.male:
      return const PetSexPalette(
        face: PetColors.petSexMaleFace,
        light: PetColors.petSexMaleLight,
        deep: PetColors.petSexMaleDeep,
        backdropTop: PetColors.petSexMaleBackdropTop,
        backdropBottom: PetColors.petSexMaleBackdropBottom,
      );
    case PetSex.female:
      return const PetSexPalette(
        face: PetColors.petSexFemaleFace,
        light: PetColors.petSexFemaleLight,
        deep: PetColors.petSexFemaleDeep,
        backdropTop: PetColors.petSexFemaleBackdropTop,
        backdropBottom: PetColors.petSexFemaleBackdropBottom,
      );
    case PetSex.unknown:
      return const PetSexPalette(
        face: PetColors.petSexUnknownBackdropBottom,
        light: PetColors.petSexUnknownBackdropTop,
        deep: PetColors.petSexUnknownBackdropBottom,
        backdropTop: PetColors.petSexUnknownBackdropTop,
        backdropBottom: PetColors.petSexUnknownBackdropBottom,
      );
  }
}

/// 头像里的**性别底色**（全 App 唯一一份：顶栏头像与「我的」页宠物卡共用）。
///
/// 上浅下深的柔和渐变 + 顶端一点聚光——宠物是带透明通道的 PNG，这块底占头像近一半
/// 面积，从「一整块平涂」改成「有光向的底」是这一轮收益最大的一处。
class PetSexBackdrop extends StatelessWidget {
  const PetSexBackdrop({required this.sex, this.child, super.key});

  final PetSex sex;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = petSexPalette(sex);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[palette.backdropTop, palette.backdropBottom],
        ),
      ),
      child: DecoratedBox(
        // 顶端聚光：让这块底不再是一块平色，宠物像站在光里。
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.85),
            radius: 0.95,
            colors: <Color>[PetColors.petSexBackdropGlow, Color(0x00FFFFFF)],
          ),
        ),
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

class PetSexSelector extends StatelessWidget {
  const PetSexSelector({
    required this.selected,
    required this.onSelected,
    this.hasError = false,
    this.enabled = true,
    this.keyPrefix = 'pet-sex',
    this.language = AppLanguage.chinese,
    super.key,
  });

  final PetSex? selected;
  final ValueChanged<PetSex> onSelected;
  final bool hasError;

  /// 是否可点。
  ///
  /// 2026-10-20 新增：分享来的宠物档案整页只读，性别原来只靠外层 `IgnorePointer`
  /// 挡点击——外观仍是白底描边的可点样子，读起来像「还能选」。这一档把选项画成与只读
  /// 输入框同一块灰底灰字（`#F4EFEC` / 无描边 / 灰字），并且不挂点击回调。
  final bool enabled;

  final String keyPrefix;

  /// 展示语言（选项文案与读屏标签）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: FirstUseMessageCatalog(language).petGenderSelectorSemantic,
      child: SizedBox(
        key: ValueKey('$keyPrefix-selector'),
        height: 46,
        child: Row(
          children: [
            Expanded(
              child: _PetSexChoice(
                key: ValueKey('$keyPrefix-male'),
                sex: PetSex.male,
                selected: selected == PetSex.male,
                hasError: hasError,
                enabled: enabled,
                language: language,
                onTap: () => onSelected(PetSex.male),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _PetSexChoice(
                key: ValueKey('$keyPrefix-female'),
                sex: PetSex.female,
                selected: selected == PetSex.female,
                hasError: hasError,
                enabled: enabled,
                language: language,
                onTap: () => onSelected(PetSex.female),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PetSexChoice extends StatelessWidget {
  const _PetSexChoice({
    required this.sex,
    required this.selected,
    required this.hasError,
    required this.enabled,
    required this.language,
    required this.onTap,
    super.key,
  });

  final PetSex sex;
  final bool selected;
  final bool hasError;
  final bool enabled;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final male = sex == PetSex.male;
    // 只读档（[PetSexSelector.enabled] 为 false）：底 / 边 / 字与只读输入框同一档
    // （`#F4EFEC` 灰底、无描边、灰字），不再用白底彩色描边那套「可点」外观。
    //
    // 2026-11-23 用户口径（逐字）：「改为跟创建宠物档案页面的一样的性别选中颜色呀」
    // ——性别这一档从全 App 的方案 A（暖粉底 + 珊瑚边）里**破例**出来，恢复按性别
    // 上色：弟弟浅蓝、妹妹暖粉，底 / 边 / 字三层一起换（色值见 `PetSexChoiceStyle`，
    // 与方案 A 之前逐字一致）。错误态、只读态优先且保持原样。
    final background = !enabled
        ? const Color(0xFFF3F4F6)
        : hasError
        ? const Color(0xFFFFF8F6)
        : selected
        ? male
              ? PetSexChoiceStyle.maleFace
              : PetSexChoiceStyle.femaleFace
        : Colors.white;
    final borderColor = !enabled
        ? Colors.transparent
        : hasError
        ? const Color(0xFFD45B42)
        : selected
        ? male
              ? PetSexChoiceStyle.maleBorder
              : PetSexChoiceStyle.femaleBorder
        : const Color(0xFFE5E7EB);
    final foreground = !enabled
        ? const Color(0xFFB3A49C)
        : selected
        ? male
              ? PetSexChoiceStyle.maleText
              : PetSexChoiceStyle.femaleText
        : const Color(0xFF4B5563);
    return Semantics(
      button: enabled,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: sex.displayLabel(language),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            sex.displayLabel(language),
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: foreground,
              fontSize: PetTextSize.label,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}
