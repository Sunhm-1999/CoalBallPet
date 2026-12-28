import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import 'comic_icon.dart';
import 'furball_toast.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

enum SupportGlyph {
  help,
  about,
  agreement,
  privacy,
  orders,

  /// 「检查更新」入口。
  update,

  /// 「我的毛球」入口。
  furball,
}

/// 一枚入口图标的三份来源：位图（正常态）、Material 字形（位图缺失兜底）和
/// 渐变底板基色（兜底 [ComicIcon] 用）。
///
/// 「我的」页的行菜单（[SupportRow]）共用这一份映射：同一入口沿用同一枚图标、
/// 同一支色相，不允许各写一套（AGENTS §56/§58）。
@immutable
final class SupportGlyphSpec {
  const SupportGlyphSpec({
    this.asset,
    required this.glyph,
    required this.face,
    this.artScale = 1,
    this.artLeftInset = 0,
  });

  /// 位图素材；为 null 时直接走 [ComicIcon] 的实色渐变字形。
  final String? asset;
  final IconData glyph;
  final Color face;

  /// 图标**画面**在 36dp 方框里的缩放（1 = 满框，默认值，既有图标逐像素不变）。
  ///
  /// 各枚素材的透明边不一样：实测 `profile-menu-help.png` 的内容只占画布高约 78%
  /// （上下各 ~11% 透明边），而 `furball-icon.png` 的内容几乎占满 98%。同样塞进 36dp，
  /// 毛球会明显比帮助 / 关于那几枚"大一圈"。2026-11-19 用户口径（逐字）：「我的页面的
  /// 我的毛球的图标应该跟帮助与反馈的图标大小一样」——毛球这枚按 0.79 缩到与帮助图标
  /// 同等视觉高度。
  final double artScale;

  /// 图标画面左侧的额外内缩（dp，左对齐补偿）。
  ///
  /// 帮助图标的画面左缘在画布 3.7% 处、毛球在 0.4% 处；缩放后若都从方框左缘排，
  /// 毛球会比帮助图标更靠左。这里补 1.2dp，让两行的**画面**左缘对齐（同日用户口径
  /// 的后半句：「然后左对齐」）。
  final double artLeftInset;
}

/// 返回入口图标规格。色相口径：订单=品牌珊瑚、帮助=天蓝（旧图标就是蓝气泡）、
/// 关于=蜜金、协议=暖灰（纸面）、隐私=绿（绿盾）；「我的毛球」使用毛球形象。
SupportGlyphSpec supportGlyphSpec(SupportGlyph kind) => switch (kind) {
  SupportGlyph.orders => const SupportGlyphSpec(
    asset: PetAssets.profileMenuOrders,
    glyph: LucideIcons.receiptText,
    face: PetColors.iconFaceCoral,
    artScale: 0.841,
    artLeftInset: 2.86,
  ),
  SupportGlyph.help => const SupportGlyphSpec(
    asset: PetAssets.profileMenuHelp,
    glyph: LucideIcons.headset,
    face: PetColors.iconFaceSky,
    // 2026-11-20 用户口径（逐字）：「帮助与反馈、关于我们、用户协议和隐私协议的图标
    // 看起来比订单的稍微大一丢丢了」——这枚原素材可见高 28.0dp（与订单同档），
    // 但和同一张卡里另外三枚放在一起仍显大，这里一并收一档到约 26.9dp。
    artScale: 0.964,
    artLeftInset: 0.65,
  ),
  // 2026-11-20 用户口径（逐字）：「帮助与反馈、关于我们、用户协议和隐私协议的图标看起来
  // 比订单的稍微大一丢丢了」——按素材 alpha 实测换算可见高度：订单 28dp，
  // 而帮助 28.0、关于我们 31.1、用户协议 33.3、隐私协议 33.3。
  // 四枚统一按 **27dp** 反解 `artScale`（27 ÷ (36 × 画面占比)），比订单行略收一档，
  // 让同一张服务卡里的图标看起来更协调。
  SupportGlyph.about => const SupportGlyphSpec(
    asset: PetAssets.profileMenuAbout,
    glyph: LucideIcons.info,
    face: PetColors.iconFaceAmber,
    artScale: 0.869,
    artLeftInset: 2.36,
  ),
  SupportGlyph.agreement => const SupportGlyphSpec(
    asset: PetAssets.profileMenuAgreement,
    glyph: LucideIcons.fileText,
    face: PetColors.iconFaceStone,
    artScale: 0.811,
    artLeftInset: 3.45,
  ),
  SupportGlyph.privacy => const SupportGlyphSpec(
    asset: PetAssets.profileMenuPrivacy,
    glyph: LucideIcons.shield,
    face: PetColors.iconFaceGreen,
    artScale: 0.811,
    artLeftInset: 3.45,
  ),
  SupportGlyph.update => const SupportGlyphSpec(
    glyph: LucideIcons.refreshCw,
    face: PetColors.iconFaceViolet,
  ),
  // 毛球入口用它自己的那颗毛球素材（与头部余额胶囊、毛球明细页同一个形象），
  // 不走「支持类」的文档 / 盾牌图形。
  SupportGlyph.furball => const SupportGlyphSpec(
    asset: PetAssets.furballIcon,
    glyph: LucideIcons.pawPrint,
    face: PetColors.iconFaceAmber,
    // 两个数值来自两张素材的 alpha 实测（见 [SupportGlyphSpec.artScale]）。
    artScale: 0.79,
    artLeftInset: 3.78,
  ),
};

/// 我的页底部统一菜单卡片壳：竖向排列若干 [rows]（通常为 [SupportRow]），
/// 行间以细分隔线分隔。
class ProfileMenuCard extends StatelessWidget {
  const ProfileMenuCard({required this.rows, super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: PetCardDecoration.surface(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0)
              const SizedBox(
                height: 0.8,
                child: ColoredBox(color: Color(0xFFE5E7EB)),
              ),
            rows[index],
          ],
        ],
      ),
    );
  }
}

/// 「我的设备 / 我的宠物」半宽快捷卡：标题 + 数量。
class ProfileQuickEntryCard extends StatelessWidget {
  const ProfileQuickEntryCard({
    required this.label,
    required this.countLabel,
    required this.onTap,
    super.key,
  });

  final String label;
  final String countLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: '$label，$countLabel',
      borderRadius: PetRadius.card,
      child: Container(
        height: ProfileQuickEntryStyle.height,
        padding: ProfileQuickEntryStyle.padding,
        decoration: PetCardDecoration.surface(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: ProfileQuickEntryStyle.titleStyle,
            ),
            const SizedBox(height: ProfileQuickEntryStyle.countGap),
            Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: ProfileQuickEntryStyle.countStyle,
            ),
          ],
        ),
      ),
    );
  }
}

/// 「检查更新」行：点击后行尾转圈 1.5 秒，再在页面中央弹出「已是最新版本」toast。
class ProfileCheckUpdateRow extends StatefulWidget {
  const ProfileCheckUpdateRow({
    required this.label,
    required this.resultMessage,
    super.key,
  });

  final String label;
  final String resultMessage;

  @override
  State<ProfileCheckUpdateRow> createState() => _ProfileCheckUpdateRowState();
}

class _ProfileCheckUpdateRowState extends State<ProfileCheckUpdateRow> {
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    await Future<void>.delayed(ProfileQuickEntryStyle.updateCheckDuration);
    if (!mounted) return;
    setState(() => _checking = false);
    showFurballToast(context, message: widget.resultMessage);
  }

  @override
  Widget build(BuildContext context) {
    return SupportRow(
      label: widget.label,
      kind: SupportGlyph.update,
      onTap: _checking ? _ignoreTap : _check,
      trailing: _checking
          ? const SizedBox.square(
              dimension: ProfileQuickEntryStyle.updateSpinnerSize,
              child: CircularProgressIndicator(
                strokeWidth: ProfileQuickEntryStyle.updateSpinnerStrokeWidth,
                color: ProfileQuickEntryStyle.updateSpinnerColor,
              ),
            )
          : null,
    );
  }

  static void _ignoreTap() {}
}

/// 「我的」页入口图标的**统一绘制**：固定 36dp 版位 + 按素材实测归一化的画面大小与左缘。
///
/// 2026-11-20 用户口径（逐字）：「我的毛球、还没有宠物、订单、帮助与反馈、关于我们、
/// 用户协议、隐私协议的图标要完全竖直对齐，要看着这些图标在一列上」——各素材的透明边
/// 差别很大，所以按 alpha 实测把每枚的**可见画面中心**统一到同一竖线：
/// 屏幕 x = 0.8（边框）+ 14（行内衬）+ 18（槽位中心）= **33.6dp**。
///
/// 各种素材的透明边差得很远（例如帮助图标画面只占画布高 78%、毛球 98%），
/// 直接都按 36dp 画，读起来就是「有的图标大、有的小、左边还参差不齐」。这里：
/// - 画面高度统一到 [SupportGlyphSpec.artScale] 折算后的同一档（对齐「帮助与反馈」）；
/// - 画面左缘统一到同一竖线（[SupportGlyphSpec.artLeftInset]，允许负值=向左补）；
/// - 版位仍固定 36dp，各行因此左右对齐（2026-11-19 用户口径：
///   「我的-订单那个卡片里面的所有图标的大小跟帮助与反馈的一样，然后一样，
///   左边的订单和预约图标要和帮助与反馈左对齐」）。
class SupportGlyphImage extends StatelessWidget {
  const SupportGlyphImage({required this.spec, this.size = 36, super.key});

  final SupportGlyphSpec spec;

  /// 版位边长（dp）：行菜单为 36。
  final double size;

  @override
  Widget build(BuildContext context) {
    final scaled = size * spec.artScale;
    final glyph = ComicIcon(
      spec.glyph,
      size: scaled,
      color: spec.face,
      plate: true,
    );
    final asset = spec.asset;
    return SizedBox.square(
      dimension: size,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: Offset(spec.artLeftInset * (size / 36), 0),
          child: asset == null
              ? glyph
              : Image.asset(
                  asset,
                  width: scaled,
                  height: scaled,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  cacheWidth: (scaled * 3).round(),
                  errorBuilder: (context, error, stackTrace) => glyph,
                ),
        ),
      ),
    );
  }
}

class SupportRow extends StatelessWidget {
  const SupportRow({
    required this.label,
    required this.kind,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final String label;
  final SupportGlyph kind;
  final VoidCallback onTap;

  /// 行尾的附加读数（2026-11-19 用户口径：「我的毛球右边箭头左边要显示
  /// 毛球数呀」——「我的毛球」入口行用它挂毛球读数）。默认 null：其余行逐像素不变。
  ///
  /// 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」——行尾那枚
  /// 「›」已整块下线（行内不再画那枚 `PetChevron`），读数直接贴到行内衬右缘；
  /// 整行仍是 [PetPressable] 的一个可点节点，点击区与读屏语义不变。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final spec = supportGlyphSpec(kind);
    // 图标口径（用户 2026-12）：「app 内所有能见的图标…都改成实色渐变扁平」，
    // 图形层叫**单色负形图形**（Solid-Gradient Flat + Knockout Monochrome Glyph）。
    // 沿革：2026-10-16 曾是七张 3D 贴纸位图（`assets/pet_app/profile-support-*.png`：
    // 平涂底 + 暖墨勾线 + 第二/第三种颜色细节），正是这一轮要收掉的画法，整块下线；
    // 现在每行只给**一支基色 + 一枚字形**，由 [ComicIcon] 画成一层实色渐变圆角底板
    // （左上亮 → 右下深）+ 一个暖白负形，没有描边 / 高光 / 内暗 / 投影。与底栏、订单
    // 分类图标是同一份实现、同一套 token（§57：不另起第二套图标画法）。
    // 版位不变：仍占 32dp 方框（底板在其中单边内缩，见 `PetGradientIcons`），
    // 行高 54 / 文字 / 点击与读屏语义未动（行尾箭头已于 2026-12-03 按用户口径下线）。
    return SizedBox(
      height: 54,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: label,
        borderRadius: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              // 2026-10-28 用户口径「继续统一整个我的页面」——36dp 版位；
              // 画面大小与左缘走 [SupportGlyphImage] 的统一归一化。
              SupportGlyphImage(spec: spec),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 8),
                trailing,
              ],
              // 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」——
              // 行尾箭头（共享 `PetChevron`）整块下线；行高、行首图标、文字与点击区不变。
            ],
          ),
        ),
      ),
    );
  }
}
