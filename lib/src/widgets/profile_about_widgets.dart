import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_info_providers.dart';
import '../app_info/app_version_info.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'maoqiu_butler_orb.dart';

import '../theme/pet_typography.dart';

/// 「关于我们」页底部、公司名上方那条**彩虹渐变细线**的高度。
///
/// 用户口径 2026-10-26：先要求「不要白线，要是渐变，五彩缤纷的线」（第一版是 3dp、
/// 五支饱和色直接硬接），看过之后「不好看，你实现一种」——现在改成 **2dp 发丝线**：
/// 每支 token 色混 30% 白压成糖果色、两端再淡出到透明，读起来是一条柔和彩光，
/// 而不是一段色带。渐变在 build 里现算（要按 token 色混白，无法 const）。
const double _signatureLineHeight = 2;

class HelpMascot extends StatelessWidget {
  const HelpMascot({super.key});

  @override
  Widget build(BuildContext context) {
    // 与其它页面统一使用**会动**的毛小球（原来是静态 CustomPaint，用户反馈
    // 「帮助与反馈里面的毛小球咋是暂停的」）。
    return const SizedBox(
      key: ValueKey('profile-help-mascot'),
      width: 118,
      height: 104,
      child: Center(child: MaoqiuButlerOrb(size: 96)),
    );
  }
}

class ContactEmail extends StatelessWidget {
  const ContactEmail({required this.messages, super.key});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('profile-contact-email'),
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            messages.contactEmailLabel,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.caption,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                'maoqiuhome@163.com',
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AboutContent extends ConsumerWidget {
  const AboutContent({required this.messages, super.key});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 版本号取本机包版本（`package_info_plus`，见 `appVersionNameProvider`），
    // 读不到时回落兜底常量。二级回落保证这一行永远是可渲染的单行文本、字数同档，
    // 替换不引起几何变化。
    // 用户口径：App 内升级提示功能已删除（原先这里优先展示服务端最新已发布版本）。
    final versionName =
        ref.watch(appVersionNameProvider).value ?? kFallbackAppVersionName;
    // 关于页底部那条彩虹线：五支 token 色各混 30% 白（糖果色），两端再淡出到透明。
    Color candy(Color color, [double alpha = 0.95]) => Color.alphaBlend(
      Colors.white.withValues(alpha: 0.25),
      color,
    ).withValues(alpha: alpha);
    final signatureLineGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[
        candy(PetColors.iconFaceCoral, 0),
        candy(PetColors.iconFaceCoral),
        candy(PetColors.iconFaceAmber),
        candy(PetColors.iconFaceGreen),
        candy(PetColors.iconFaceSky),
        candy(PetColors.iconFaceViolet),
        candy(PetColors.iconFaceViolet, 0),
      ],
      stops: const <double>[0, 0.12, 0.33, 0.54, 0.75, 0.88, 1],
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 15),
          child: Row(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2156392B),
                      offset: Offset(0, 12),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/pet_app/app-icon.png',
                    fit: BoxFit.cover,
                    cacheWidth: 192,
                    semanticLabel: messages.appIconSemantic,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.appName,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: PetTextSize.display,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 2026-11-23 用户口径（逐字）：「煤球宠物下面的版本号，文案太小了」
                    // ——版本号 10 → **13**（`PetTextSize.label`），仍用暖灰字，行高不变。
                    Text(
                      messages.versionLabel(versionName),
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF8B7D76),
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0x8FFFFFFF),
              border: Border(
                left: BorderSide(color: Color(0xFFEB9F82), width: 3),
              ),
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Text(
              messages.aboutIntro,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xFF554945),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            messages.aboutBeliefTitle,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              fontSize: PetTextSize.pageTitle,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Principle(
          index: '01',
          title: messages.aboutPrinciple1Title,
          copy: messages.aboutPrinciple1Copy,
        ),
        const SizedBox(height: 5),
        Principle(
          index: '02',
          title: messages.aboutPrinciple2Title,
          copy: messages.aboutPrinciple2Copy,
        ),
        const SizedBox(height: 5),
        Principle(
          index: '03',
          title: messages.aboutPrinciple3Title,
          copy: messages.aboutPrinciple3Copy,
        ),
        const Spacer(),
        // 2026-10-26 用户口径：公司名上方那条白 / 浅米色分隔线不要，换成彩虹渐变细线
        // （糖果色 + 两端淡出，见 build 顶部的 `signatureLineGradient`）。
        Container(
          height: _signatureLineHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_signatureLineHeight / 2),
            gradient: signatureLineGradient,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          messages.companyName,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: Color(0xFF4A3D38),
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

class Principle extends StatelessWidget {
  const Principle({
    required this.index,
    required this.title,
    required this.copy,
    super.key,
  });

  final String index;
  final String title;
  final String copy;

  @override
  Widget build(BuildContext context) {
    // 2026-11-23 用户口径（逐字）：「关于我们页面，那个把陪伴留在家里左边的序号不要是
    // 灰色的，不好」→ 先改暖金后又「序号 01 和 03 太像了呀」——三档改成三个明确不同的
    // 色相：01 珊瑚（暖橘红）、02 薄荷（绿）、03 天青（冷蓝，取自签名线上那支
    // `iconFaceSky` 同族色相，压深到 `#2C7C9B` 保证 10dp 字的对比度）。
    final markStyle = switch (index) {
      '02' => (const Color(0xFFE9F1EB), const Color(0xFF48715C)),
      '03' => (const Color(0xFFE7F2F8), const Color(0xFF2C7C9B)),
      _ => (const Color(0xFFF2F8FF), PetColors.coralDeep),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: markStyle.$1,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              index,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: markStyle.$2,
                fontSize: PetTextSize.micro,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  copy,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.textWarmMuted,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.body,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
