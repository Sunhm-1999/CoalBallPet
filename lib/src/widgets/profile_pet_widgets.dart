import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../data/pet_demo_data.dart';
import '../data/pet_sex.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_gender.dart';
import 'pet_network_image.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

const _profileSamoyedPortrait = 'assets/pet_app/profile-about-samoyed.png';
const _profileGoldenShadedPortrait = 'assets/pet_app/pet-golden-shaded.png';

/// 宠物行整卡高度：装得下 52dp 头像 + 名称行，上下各留约 11dp 呼吸位。
///
/// 2026-11-19 用户口径（逐字）：「字和头像有点太紧凑了」——名称行与头像的间距
/// 加大（3 → 6dp），卡片同步 92 → 96dp；空态与本行同一高度，避免宠物列表
/// 回来后整块跳一下。
const _profilePetEntryHeight = 96.0;

/// 宠物头像「签名 URL 续签」下传（宠物头像的 `avatarUrl` 是服务端短期签名地址，
/// 过期后取图失败会回退默认图，且展示侧不会自行重试）：
///
/// - `onLoadError`：取图失败冒泡给页面 —— 由页面决定是否静默重拉一次宠物列表
///   换新签名（注意回调在 build 期触发，实现方不得同步写 provider/setState）；
/// - `token`：续签代数。服务端重签后 URL 字符串若恰好相同，仅靠换 URL 不会让
///   展示侧重新取图，页面递增 token 即可强制重取。
///
/// 不传（null）的调用处与既有行为完全一致——该能力是可选的，不是所有头像都必须续签。
typedef PetAvatarRenewal = ({int token, ValueChanged<Object> onLoadError});

String profilePortraitFor(PetDemoProfile pet) => switch (pet.image) {
  PetAssets.petSamoyed => _profileSamoyedPortrait,
  PetAssets.petCat => _profileGoldenShadedPortrait,
  _ => pet.image,
};

class PetEntry extends StatelessWidget {
  const PetEntry({
    required this.pets,
    required this.messages,
    required this.onTap,
    this.renewal,
    super.key,
  });

  final List<PetDemoProfile> pets;
  final ProfileMessageCatalog messages;
  final VoidCallback onTap;

  /// 头像取图失败时的续签挂点（见 [PetAvatarRenewal]）；null 保持原行为。
  final PetAvatarRenewal? renewal;

  @override
  Widget build(BuildContext context) {
    if (pets.isEmpty) {
      // 2026-11-20 用户口径（逐字）：「还没有宠物时，我的页面的还没有宠物的卡片下面的
      // 小文案去掉，卡片大小跟我的毛球一样」——副文案整条下线；卡片改成与「我的毛球」
      // 那张 `ProfileMenuCard` 同高（54dp 行高 + 0.8 边框）、同圆角 22、同落影，
      // 加号按钮 36dp 与文字缩进 62dp 都保持上一轮的对齐口径。
      return PetPressable(
        key: const ValueKey('profile-pet-entry'),
        onTap: onTap,
        semanticLabel: messages.addPetLabel,
        borderRadius: 22,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFFFE),
            // 2026-11-23 用户口径（逐字）：「我的毛球和还没有宠物的选项卡片有描边呢，
            // 参考帮助与反馈模块的卡片描边」→ 去掉这条 0.8dp 发丝边，只留白面 + 落影；
            // 圆角 22 与卡片高度不变（与同排的「我的毛球」卡同一处理）。
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 8),
                blurRadius: 18,
              ),
            ],
          ),
          child: SizedBox(
            height: 54,
            child: Row(
              children: [
                // 2026-11-19 用户口径（逐字）：「还没有宠物的标题左边的按钮还是使用的图片，
                // 删除，改为使用统一的那种加号按钮，带阴影」——不再用 `homeHeaderAdd` 成品图，
                // 换成与顶栏「添加」同一枚 40dp 珊瑚 3D 面片 + 白色加号（材质复用
                // [PetAccentCapsuleFace]、笔形复用 [PetHeaderPlusPainter]，§56 不新造第二种），
                // `depth: 4` 与首页 / 设备页顶栏那颗完全一致，底座与柔影都在。
                // 点击仍由整卡 [PetPressable] 接管：这里只画视觉层、不接 onTap，避免嵌套两个
                // 可点按钮（读屏会念两遍），原 key 继续挂在面片上供几何回归。
                // 2026-11-20 用户口径（附素材 `宠物-加号.png`）：「还没有宠物，左边的图标
                // 换为这个，一样左右图标中间和其他在一条线哦」——狗头 + 珊瑚加号的贴纸取代
                // 原先的圆形加号面片。外框仍由整卡 [PetPressable] 接管点击（这里只画视觉层）。
                //
                // 对齐：槽位 36dp、内容居中 ⇒ 可见中心 = 槽中心 18dp（屏幕 x 33.6dp），
                // 与「我的毛球」「帮助与反馈」「订单」等同一列；素材宽高比 1.23，按 34dp
                // 宽等比显示（可见高约 27.6dp，与行菜单图标同档）。
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 36,
                    child: Center(
                      child: Image.asset(
                        PetAssets.profileEmptyPetAddIcon,
                        key: const ValueKey('profile-empty-pet-mark'),
                        width: 34,
                        height: 34,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        cacheWidth: 102,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  // 只剩标题一行；副文案（「添加第一只宠物，开始记录它的日常」）已按
                  // 用户 2026-11-20 口径整条去掉。
                  child: Text(
                    messages.noPetsTitle,
                    key: const ValueKey('profile-empty-pet-copy'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                // 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」——
                // 空态卡行尾那枚「›」（原 `profile-empty-pet-arrow` 18×30 盒）连同它
                // 前面 12dp 间距整块下线；整卡仍是一个 `PetPressable` 可点节点。
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      key: const ValueKey('profile-pet-entry'),
      height: _profilePetEntryHeight,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: messages.viewAllPetsSemantic(pets.length),
        borderRadius: 24,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFFFE),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 0.8),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 9),
                blurRadius: 20,
              ),
            ],
          ),
          // 2026-12-03 用户口径（逐字）：「还是这个界面的，查看> 这个也去掉」——
          // 行尾「查看 ›」整块下线（文字 + 箭头），宠物头像横滑独占整行、仍从左边起排。
          // 整卡仍是 [PetPressable] 的一个可点节点，读屏语义由 `viewAllPetsSemantic`
          // （「查看全部 N 只宠物」）承担，去掉这行文字不影响点击区与无障碍。
          child: SingleChildScrollView(
            key: const ValueKey('profile-pet-items'),
            scrollDirection: Axis.horizontal,
            primary: false,
            padding: EdgeInsets.zero,
            child: Row(
              children: [
                for (var index = 0; index < pets.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      right: index == pets.length - 1 ? 0 : 12,
                    ),
                    child: ProfilePetEntryItem(
                      key: ValueKey(
                        'profile-pet-item-${pets[index].petId ?? pets[index].name}',
                      ),
                      pet: pets[index],
                      primary: index == 0,
                      renewal: renewal,
                      language: messages.language,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfilePetEntryItem extends StatelessWidget {
  const ProfilePetEntryItem({
    required this.pet,
    required this.primary,
    this.renewal,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final PetDemoProfile pet;
  final bool primary;
  final PetAvatarRenewal? renewal;

  /// 展示语言（性别徽标的读屏文案）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      child: Column(
        children: [
          ProfilePetAvatar(
            key: primary
                ? const ValueKey('profile-pet-avatar')
                : ValueKey('profile-pet-avatar-${pet.petId ?? pet.name}'),
            image: profilePortraitFor(pet),
            networkImageUrl: pet.networkImageUrl,
            sex: pet.sex,
            sexKey: primary ? const ValueKey('profile-pet-sex') : null,
            size: 52,
            radius: 17,
            badgeSize: 18,
            badgeOffset: -2,
            framed: false,
            renewal: renewal,
            language: language,
          ),
          // 名称行与头像的间距 3 → 6dp：性别徽标本来就向下探出 2dp，3dp 的间距
          // 在视觉上只剩 1dp，读起来字和头像粘在一起（2026-11-19 用户口径）。
          const SizedBox(height: 6),
          Text(
            pet.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              fontSize: PetTextSize.label,
              // 单行标签走 `single`（13×1.2=15.6dp）。此前迁移时误写成
              // `body / 13`（=1.5dp 行盒），字形被挤出行盒、压回头像，也是这轮
              // 「太紧凑」的一部分原因。
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfilePetAvatar extends StatelessWidget {
  const ProfilePetAvatar({
    required this.image,
    this.networkImageUrl,
    required this.sex,
    this.sexKey,
    required this.size,
    required this.radius,
    required this.badgeSize,
    required this.badgeOffset,
    this.framed = true,
    this.renewal,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final String image;
  final String? networkImageUrl;
  final PetSex sex;
  final Key? sexKey;
  final double size;
  final double radius;
  final double badgeSize;
  final double badgeOffset;
  final bool framed;

  /// 头像取图失败时的续签挂点（见 [PetAvatarRenewal]）；null 保持原行为。
  final PetAvatarRenewal? renewal;

  /// 展示语言（性别徽标的读屏文案）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final avatarFallback = Image.asset(
      image,
      fit: BoxFit.cover,
      cacheWidth: (size * 2).round(),
    );
    final avatarImage = ClipRRect(
      borderRadius: BorderRadius.circular(framed ? radius - 3 : radius),
      child: PetNetworkImage(
        url: networkImageUrl ?? '',
        fallback: avatarFallback,
        decodeWidth: (size * 2).round(),
        onLoadError: renewal?.onLoadError,
        renewalToken: renewal?.token,
      ),
    );

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: framed
                ? DecoratedBox(
                    // 落影与圆角留在这一层；**性别底色**改由共享的 `PetSexBackdrop`
                    // 画（2026-10-13 第三轮：平涂 → 上浅下深 + 顶端聚光），
                    // 与首页顶栏头像同一份实现（AGENTS §56/§58）。
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x150F172A),
                          offset: Offset(0, 7),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: PetSexBackdrop(
                        sex: sex,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: avatarImage,
                        ),
                      ),
                    ),
                  )
                : avatarImage,
          ),
          if (sex.isKnown)
            Positioned(
              left: badgeOffset,
              bottom: badgeOffset,
              child: PetSexBadge(
                key: sexKey,
                sex: sex,
                size: badgeSize,
                borderWidth: 2,
                language: language,
              ),
            ),
        ],
      ),
    );
  }
}
