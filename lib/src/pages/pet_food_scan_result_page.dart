import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_circle_stamp.dart';
import '../widgets/pet_food_safety_widgets.dart';

import '../theme/pet_typography.dart';

/// 「能不能吃」的**拍照识别结果页**：照片 → 识别 → 名称 / 介绍 / 宠物结论。
///
/// ## 页面结构（自 2026-10-20 新增；同日删除示例结果提示；2026-10-23 对象并入照片白卡）
///
/// 自上而下两块，与食物详情页同一套版式：
///
/// 1. **照片大卡**：1:1 照片 + 居中食物名，**白色卡片的右下角**盖结论圆章（能吃 / 注意 /
///    不能吃，颜色取该档文案色）；识别中时照片上盖一层遮罩并转圈，名字位置写「正在识别…」；
/// 2. **说明卡**：原因 + 怎么喂（危险档再追误食提示）——与详情页**同一份组件**
///    （[PetFoodNoteCard]），用户要求「介绍内容就跟能不能吃的详情页的介绍一样」。
///
/// ## 数据从哪来
///
/// * 照片由调用方（「能不能吃」页）从全屏取景页 takePicture 后带进来；
/// * 食物条目由百炼智能体识别（`pet_food_scan_agent.dart`）：命中包内知识库时直接用
///   那条原条目（介绍与详情页逐字一致），没命中时用智能体返回的字段临时构造；
/// * 宠物清单走共享的 [homePetsProvider]（§16），本页不另存一份。
///
/// ## 状态归属
///
/// 识别**不在这里**：2026-10-20 起拍摄页拍完先在原地确认、点确认后在那页转圈识别
/// （与创建宠物档案的拍摄页一致），识别完成才带着结果进本页——所以这一页没有
/// loading / 计时器 / 自己的状态，拿到的 [item] 直接渲染（无状态页，§24）。
class PetFoodScanResultPage extends ConsumerWidget {
  const PetFoodScanResultPage({
    required this.photo,
    required this.item,
    required this.targetAudience,
    super.key,
  });

  /// 刚拍到的照片字节（拍摄页确认后交回的那一份）。
  final Uint8List photo;

  /// 拍摄页里已经识别好的食物条目。
  final PetFoodItem item;

  /// 本次识别的**目标宠物**（「今天吃什么」/「能不能吃」页当前选中的那一只）。
  ///
  /// 结果页只给它一只的结论（用户口径 2026-10-21：「应该要改造成结论，那个宠物能不能吃，
  /// 而不是你的宠物」），不再列账号下所有宠物。
  final PetFoodAudience targetAudience;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = PetFoodMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return HomeDetailFrame(
      // 顶栏写「拍照识别」而不是栏目名：这一页的输入是一张照片，用户要能一眼看出
      // 自己还在识别流程里（返回后仍回到「能不能吃」列表）。
      title: messages.scanResultTitle,
      messages: homeMessages,
      child: ListView(
        key: const ValueKey('pet-food-scan-result-scroll'),
        padding: EdgeInsets.fromLTRB(
          0,
          PetSpacing.s4,
          0,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          // 用户口径 2026-10-23：「去除顶部的对象整个模块，改为加到下面的白色卡片里面，
          // 就是图片上面」——对象（头像 / 名字 / 品种）不再单独占一张卡，并进下面的照片白卡。
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSizes.pageGutter,
            ),
            child: _ScanHeroCard(
              photo: photo,
              item: item,
              targetAudience: targetAudience,
              messages: messages,
            ),
          ),
          // 与食物详情页同一段间距（大卡 → 说明卡 s5）：那层「示例结果」提示已按
          // 用户口径 2026-10-20 删除，识别完成后直接接介绍。
          const SizedBox(height: PetSpacing.s5),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSizes.pageGutter,
            ),
            child: PetFoodNoteCard(item: item, messages: messages),
          ),
        ],
      ),
    );
  }
}

/// 照片大卡：1:1 照片 + 居中的食物名（识别已在拍摄页完成，照片上不再压转圈遮罩）。
///
/// 版式与食物详情页的大卡同一套（纯白卡 + 卡内 1:1 图位 + 名字），区别只在
/// 图源：那里是包内实拍素材，这里是 `Image.memory` 的**用户刚拍的照片**；
/// 以及**白色卡片的右下角**多盖一枚结论圆章（[PetCircleStamp]，与品种百科「在养」章同一套形态）。
class _ScanHeroCard extends StatelessWidget {
  const _ScanHeroCard({
    required this.photo,
    required this.item,
    required this.targetAudience,
    required this.messages,
  });

  final Uint8List photo;

  /// 识别结果（识别已在拍摄页完成，这里不会是 null）。
  final PetFoodItem item;

  /// 本次识别的目标宠物：右下角那枚章里写的就是它对这一项的结论。
  final PetFoodAudience targetAudience;

  final PetFoodMessageCatalog messages;

  /// 解码宽度：照片来自相机 `ResolutionPreset.high`，按展示宽度解码即可，不把原图
  /// 整张塞进显存（工程里 `profile_pet_creation_flow` 的确认态也取 720）。
  static const int _decodeWidth = 720;

  /// 结论圆章的直径（旋转前）：约白卡宽度的三分之一，是「大水印」而不是小徽标；
  /// 旋转 -11.5° 后外接盒约 132dp，留 12dp 内边距后完整落在照片（白卡）内
  /// （用户口径 2026-10-23：「对应不要超出白色卡片」）。
  static const double _watermarkSize = 112;

  /// 章内文案字号：中文三字（不能吃）横排刚好收在内圈里，长英文再由圆章内部等比缩小。
  static const double _watermarkFontSize = PetTextSize.page;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    final verdict = targetAudience.verdictOf(item);
    return Container(
      key: const ValueKey('pet-food-scan-hero'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        // 与详情页大卡同一层最淡落影：纯白卡压在暖白页底上，靠它把边界托起来。
        boxShadow: PetShadows.xs,
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(PetSpacing.s3),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(PetRadius.control),
                    child: _photoBox(),
                  ),
                ),
              ),
              Text(
                item.displayName(messages.language),
                key: ValueKey<String>('pet-food-scan-name-${item.id}'),
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  fontFamily: PetFonts.sans,
                ),
              ),
              const SizedBox(height: PetSpacing.s4),
            ],
          ),
          // 结论圆章盖在**整张白色卡片的右下角**（用户口径 2026-10-23：「白色卡片的
          // 右下角，就是以前的位置」）——不是照片内部的角，卡级 Stack 定位。
          Positioned(
            right: PetSpacing.s3,
            bottom: PetSpacing.s3,
            child: PetCircleStamp(
              label: messages.verdictLabel(verdict),
              // 水印色 = 这一档结论的文案色（与筛选条、结论胶囊同一份映射），
              // 且按原色盖出来（opacity 1.0），不做半透明淡化。
              color: petFoodVerdictColor(verdict),
              size: _watermarkSize,
              fontSize: _watermarkFontSize,
              letterSpacing: 2,
              opacity: 1,
              key: ValueKey<String>('pet-food-scan-watermark-${item.id}'),
            ),
          ),
        ],
      ),
    );
  }

  /// 照片（整块 1:1 铺满卡面）：识别已在拍摄页完成，照片上不再压转圈遮罩。
  Widget _photoBox() {
    return Image.memory(
      photo,
      fit: BoxFit.cover,
      cacheWidth: _decodeWidth,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
  }
}
