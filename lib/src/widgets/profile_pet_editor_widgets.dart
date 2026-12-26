import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/pet_demo_data.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_action_button.dart';
import 'pet_footer_safe_area.dart';
import 'pet_pressable.dart';
import 'profile_pet_widgets.dart';

import '../theme/pet_typography.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({required this.title, required this.copy, super.key});

  final String title;
  final String copy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 72),
      child: Center(
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: PetTextSize.section,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              copy,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.micro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PetListRow extends StatelessWidget {
  const PetListRow({
    required this.pet,
    required this.messages,
    required this.onTap,
    this.onShare,
    this.renewal,
    super.key,
  });

  final PetDemoProfile pet;
  final ProfileMessageCatalog messages;

  /// 整张卡「进入这只宠物的详情」的回调。
  ///
  /// 用户口径 2026-12-03：「我的宠物界面，每一个宠物卡片组件，除分享 icon 外的其他
  /// 任意位置，用户点击后要可以进入详情页面进行编辑」——卡片整体（头像 / 名字 /
  /// 品种年龄 / 编辑铅笔 / 留白）都是触控区；行尾分享图标是卡内独立按钮，点它只进
  /// 分享页（内层手势优先，不会顺带打开详情）。为空时整卡不响应，编辑铅笔压到
  /// 45% 不透明度作禁用提示（与 2026-10-30 的禁用口径一致）。
  final VoidCallback? onTap;

  /// 行尾「分享宠物」图标的回调；为空时不渲染该图标（被分享来的宠物不显示，
  /// 只有宠物所有者能分享）。
  ///
  /// 用户口径 2026-10-30：「把分享宠物的按钮入口放在我的宠物的每个宠物卡的右边，
  /// 右边就是一个分享宠物按钮和一个编辑按钮，点击编辑就是进入详情」；同日
  /// 「分享按钮换为第二个图标」（附 `分享.png`）。
  final VoidCallback? onShare;

  /// 头像取图失败时的续签挂点（见 [PetAvatarRenewal]）；null 保持原行为。
  final PetAvatarRenewal? renewal;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      // 用户口径 2026-12-03：「我的宠物界面，每一个宠物卡片组件，除分享 icon 外的
      // 其他任意位置，用户点击后要可以进入详情页面进行编辑」——2026-10-30 的
      // 「整行不响应、只有图标可点」到此为止：整张卡收成一个触控区，编辑铅笔
      // 不再单独承担点击，只剩行尾分享图标是卡内的独立按钮。
      child: PetPressable(
        onTap: onTap,
        enabled: onTap != null,
        semanticLabel: messages.editPetSemantic(pet.name),
        // 卡内嵌了分享按钮：按下分享时外层 `GestureDetector` 同样会收到 tapDown，
        // 开着按压缩放 / 下沉会把整张卡带着一起动（订单卡同款处理，见
        // `profile_orders_widgets.dart`），所以整卡只保留点击与语义、不做按压形变。
        feedback: PetPressFeedback.none,
        // 卡面自己画圆角描边（半径 22），内容全部落在 11 的内距里，不必再裁一刀。
        clip: false,
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFFFE),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              ProfilePetAvatar(
                image: profilePortraitFor(pet),
                networkImageUrl: pet.networkImageUrl,
                sex: pet.sex,
                size: 62,
                radius: 19,
                badgeSize: 20,
                badgeOffset: -3,
                framed: false,
                renewal: renewal,
                language: messages.language,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: PetTextSize.cardTitle,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pet.meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.micro,
                      ),
                    ),
                  ],
                ),
              ),
              // 行尾编辑铅笔：整卡可点之后它只是「这里能改」的视觉提示，不再是一枚
              // 独立按钮（点它命中的仍是整卡，进的还是详情）；44dp 版位、26dp 图标
              // 维持 2026-10-30 的尺寸，禁用时保持 45% 不透明度。
              SizedBox(
                key: ValueKey<String>(
                  'profile-pet-list-edit-${pet.petId ?? pet.name}',
                ),
                width: 44,
                height: 44,
                child: Center(
                  child: Opacity(
                    opacity: onTap == null ? 0.45 : 1,
                    child: Image.asset(
                      PetAssets.petEditIcon,
                      width: 26,
                      height: 26,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              if (onShare case final share?) ...[
                _PetListRowIconButton(
                  key: ValueKey<String>(
                    'profile-pet-list-share-${pet.petId ?? pet.name}',
                  ),
                  icon: PetAssets.petShareIcon,
                  semanticLabel: messages.sharePetLabel,
                  onTap: share,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 「我的宠物」列表行右侧的分享图标按钮（无底 3D 贴纸样式）。
///
/// 2026-12-03 起编辑铅笔已并入整卡点击，这里只剩**分享**这一枚；用户口径
/// 2026-10-30：「分享按钮换为第二个图标」（附 `分享.png`）——26dp 显示、
/// 44×44 触控区（§22），在 86 高的行里垂直居中；`onTap` 为空时整枚压到 45%
/// 不透明度且不可点。
class _PetListRowIconButton extends StatelessWidget {
  const _PetListRowIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  final String icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: PetPressable(
        onTap: onTap,
        borderRadius: 22,
        semanticLabel: semanticLabel,
        child: Center(
          child: Opacity(
            opacity: onTap == null ? 0.45 : 1,
            child: Image.asset(
              icon,
              // 用户口径 2026-10-30：「两个按钮稍微大一些」——图标从 22dp 提到 26dp
              // （+18%，与删除按钮 20→23 同一档「稍微」），触控区仍是 44×44。
              width: 26,
              height: 26,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

/// 被分享过来的宠物的**删除 / 退出分享**入口。
///
/// 2026-10-20 起从「我的宠物」列表行搬到**资料档案页顶栏最右侧**（用户口径：
/// 「那个删除按钮应该在进入的资料档案的标题最右边」），因此不再是文件私有——
/// 使用方是 `profile_page.dart` 的 `_petDetailPage`。列表行不再渲染它。
///
/// 几何：触控区 44×44（§22），可见只有 icon 23 —— 顶栏 72 高装得下，也不撑高标题栏。
///
/// 视觉：**无底**，只有一枚 20dp **危险红**垃圾桶（[PetColors.danger]），锚在 44dp 触控区
/// 正中（用户口径 2026-10-20：「右上角的删除按钮有点丑」→ 去掉柔珊瑚圆底；
/// 随后「应该是红色的呀」→ 图标保留危险红，红色只落在图标本身，不再铺一块粉底）。
///
/// 进行中（[busy]）把图标换成同色小转圈并禁用点击：退出分享是写操作，连点会拿到
/// 「该分享已不存在」的 404，不如在 UI 上先挡住。
class PetListDeleteButton extends StatelessWidget {
  const PetListDeleteButton({
    required this.semanticLabel,
    required this.onTap,
    this.busy = false,
    super.key,
  });

  final String? semanticLabel;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: PetPressable(
        onTap: onTap,
        enabled: !busy && onTap != null,
        borderRadius: 22,
        semanticLabel: semanticLabel,
        child: Center(
          // 用户口径 2026-10-20：「右上角的删除按钮有点丑」→「应该是红色的呀」→
          // 「稍微再大一些」：去掉柔珊瑚圆底，图标保留危险红（[PetColors.danger]），
          // 尺寸从 20 提到 23（触控区仍是 44，不撑高顶栏）。
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: PetColors.danger,
                  ),
                )
              : const ComicIcon(
                  LucideIcons.trash2,
                  size: 23,
                  color: PetColors.danger,
                ),
        ),
      ),
    );
  }
}

InputDecoration petDetailInputDecoration({bool readOnly = false}) {
  const borderColor = Color(0xFFE5E7EB);
  return InputDecoration(
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: readOnly ? const Color(0xFFF3F4F6) : Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: readOnly ? Colors.transparent : borderColor,
      ),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: readOnly ? Colors.transparent : borderColor,
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: readOnly ? Colors.transparent : PetColors.coralDeep,
      ),
    ),
  );
}

class PetDetailFieldLabel extends StatelessWidget {
  const PetDetailFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        color: PetColors.textWarmMuted,
        fontSize: PetTextSize.label,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

/// 详情页的**只读派生值**行（「毛色」/「年龄阶段」）。
///
/// 与同栏可编辑行同高（51dp）、同宽、同圆角、同字号，但**没有 chevron**——白底 +
/// 描边 + chevron 是「这一行点得动」的既有视觉语言，而这两行是从品种派生的固定值
/// （用户口径 2026-10-19：建档页那两行也不可手改）。看护人（分享宠物）态沿用同栏
/// 那套灰底只读渲染。
class PetDetailReadOnlyValue extends StatelessWidget {
  const PetDetailReadOnlyValue({
    required this.value,
    required this.readOnly,
    super.key,
  });

  final String value;

  /// 看护人（分享宠物）态：与同栏其它行一致，换成不可编辑的灰底。
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 51,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: readOnly ? const Color(0xFFF3F4F6) : Colors.white,
        border: Border.all(
          color: readOnly ? Colors.transparent : const Color(0xFFE5E7EB),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: readOnly ? const Color(0xFF4B5563) : const Color(0xFF111827),
          fontSize: PetTextSize.bodyLarge,
        ),
      ),
    );
  }
}

class PetProfileSaveFooter extends StatelessWidget {
  const PetProfileSaveFooter({
    required this.safeBottom,
    required this.submitting,
    required this.messages,
    required this.onSave,
    super.key,
  });

  final double safeBottom;
  final bool submitting;
  final ProfileMessageCatalog messages;
  final VoidCallback onSave;

  /// 页脚除安全区之外的高度（52 高 + 上 10 / 下 12 内距 + 1dp 顶部描边 = 75）。
  ///
  /// 详情页的页脚是钉在屏幕底的浮层，滚动内容末尾要按它让出同样的高度，
  /// 免得滚到底时最后一行被页脚压住（`profile_page.dart` 用这个常量）。
  static const double height = 75;

  @override
  Widget build(BuildContext context) {
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）：高度与下内距同源，
    // Android 的 safeBottom 通常为 0，几何不变。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      key: const ValueKey('profile-pet-detail-footer'),
      // 页脚只剩「保存修改」一颗（用户口径 2026-10-30：「删除详情页下面的分享宠物
      // 的按钮」）：52 高 + 上 10 / 下 12 内距 + 1dp 顶部描边 = 75。
      height: height + footerSafeBottom,
      padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + footerSafeBottom),
      decoration: const BoxDecoration(
        color: Color(0xF7FFFCF9),
        border: Border(top: BorderSide(color: Color(0xE6E5E7EB))),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
            // 2026-10-15「所有这样的按钮都按新按钮规范做」）：几何沿用原值——可见高
            // 52、字 14 / w800、无横向内边距，圆角并入规范的 PetRadius.control(16)；
            // key / 文案 / 回调一行未动。
            // 宽度：原来那颗 M3 `FilledButton` 靠 `minimumSize: Size.fromHeight(52)`
            // （宽 = double.infinity）铺满页脚，而外层 `Column` 是 center 对齐、只给
            // 松宽度约束，所以这里显式给同一个满铺宽度。
            // 提交中（[submitting]）原实现就是「文案换成保存中 + 不可点」，因此保留文案
            // 切换、只按共享禁用口径呈现（米白平底 + 次要字色，见 §38）。
            // 原实现是 M3 `FilledButton`，没有按压缩放，反馈沿用
            // [PetPressFeedback.none]。
            width: double.infinity,
            height: 52,
            child: PetPrimaryActionButton(
              key: const ValueKey('profile-pet-detail-save'),
              label: submitting
                  ? messages.savingLabel
                  : messages.saveChangesLabel,
              onTap: submitting ? null : onSave,
              height: 52,
              fontSize: PetTextSize.button,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}
