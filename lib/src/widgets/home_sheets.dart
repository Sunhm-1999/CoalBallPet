import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../camera/camera_permission.dart';
import '../camera/pet_camera.dart';
import '../config/app_config.dart';
import '../data/pet_demo_data.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/pet_idle_animations.dart';
import '../pet_share/pet_share_join_notifier.dart';
import '../pet_share/pet_share_scanner.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'furball_toast.dart';
import 'maoqiu_butler_orb.dart';
import 'pet_action_button.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_app_background.dart';
import 'pet_chevron.dart';
import 'pet_flat_button.dart';
import 'pet_gender.dart';
import 'pet_idle_cloud_image.dart';
import 'pet_network_image.dart';
import 'pet_pressable.dart';
import 'profile_back_button.dart';
import 'prototype_dialog_close_button.dart';
import 'shared_pet_owner_tag.dart';

import '../theme/pet_typography.dart';
import 'pet_stage_layers.dart';

/// 分享加入里「重试也没用」的失败：用 toast 提示并直接退回发起页
/// （你已经是成员 / 不能加自己分享的 / 宠物名额满 / 成员名额满）。
/// 注意 **不含** `invitationNotFound`：扫到坏码时留在扫描页重扫更合适。
const Set<FirstUseFailureKind> _terminalShareFailures = <FirstUseFailureKind>{
  FirstUseFailureKind.alreadyMember,
  FirstUseFailureKind.shareSelf,
  FirstUseFailureKind.petLimitReached,
  FirstUseFailureKind.caregiverLimitReached,
};

class HomePetSheetResult {
  const HomePetSheetResult.pet(this.pet) : addPet = false;

  /// 2026-10-29 用户口径：「当毛球小屋页面有宠物了，添加宠物的按钮放在切换宠物
  /// 弹窗的底部」——弹层底部那枚「添加宠物」返回这个结果，由页面接着走原来的
  /// 创建 / 分享宠物的选择流程。
  const HomePetSheetResult.addPet() : pet = null, addPet = true;

  final PetDemoProfile? pet;
  final bool addPet;
}

enum PetEntryChoice { create, shared }

class HomeRecordResult {
  const HomeRecordResult({required this.value, required this.note});

  final String value;
  final String note;
}

enum HomeDeviceAction { camera, feeder }

class PetSwitchSheet extends StatelessWidget {
  const PetSwitchSheet({
    required this.pets,
    required this.selected,
    this.messages = const HomeMessageCatalog.chinese(),
    this.onAddPet,
    super.key,
  });

  final List<PetDemoProfile> pets;
  final PetDemoProfile selected;

  /// 弹层底部「添加宠物」按钮的回调；为 null 时不渲染该按钮（其它入口沿用旧版式）。
  ///
  /// 有宠物时除了首页右上角的「+」，切换宠物弹层底部也保留这一枚添加入口。
  final VoidCallback? onAddPet;

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return _SheetSurface(
      minHeight: 360,
      topPadding: 12,
      horizontalPadding: 19,
      bottomPadding: 0,
      scrollable: false,
      child: SizedBox(
        height: 348,
        child: Column(
          key: const ValueKey('pet-switch'),
          mainAxisSize: MainAxisSize.max,
          children: [
            SizedBox(
              key: const ValueKey('pet-switch-header'),
              width: double.infinity,
              height: 44,
              child: Row(
                children: [
                  const SizedBox(width: 92),
                  Expanded(
                    child: Center(
                      child: Text(
                        messages.switchPetSemantic,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          // 底部弹窗居中标题统一档（用户口径 2026-10-30）。
                          fontSize: PetTextSize.pageTitle,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: Align(
                      alignment: Alignment.centerRight,
                      // 关闭键的视觉尺寸由共享组件统一（2026-10-30 用户口径：
                      // 「统一成切换宠物这个大小」→ 全 App 视觉 34dp），这里
                      // 不再单独缩放。
                      child: PrototypeDialogCloseButton(
                        key: const ValueKey('pet-switch-close'),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              key: const ValueKey('pet-switch-list'),
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 18),
                itemCount: pets.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final pet = pets[index];
                  return RepaintBoundary(
                    child: _PetOption(
                      pet: pet,
                      messages: messages,
                      selected: pet.petId != null && selected.petId != null
                          ? pet.petId == selected.petId
                          : identical(pet, selected),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(HomePetSheetResult.pet(pet)),
                    ),
                  );
                },
              ),
            ),
            // 2026-10-29：「添加宠物的按钮放在切换宠物弹窗的底部」——贴列表下方、
            // 安全区折进下内边距；未传回调时不渲染（旧入口布局不变）。
            if (onAddPet case final onAddPet?)
              Padding(
                padding: EdgeInsets.fromLTRB(0, 10, 0, 12 + safeBottom),
                child: SizedBox(
                  key: const ValueKey('pet-switch-add'),
                  width: double.infinity,
                  height: 48,
                  child: PetPrimaryActionButton(
                    label: messages.addPetLabel,
                    onTap: onAddPet,
                    height: 48,
                    radius: PetRadius.glassControl,
                    fontSize: PetTextSize.button,
                    semanticLabel: messages.addPetLabel,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PetAvatarWithSex extends StatelessWidget {
  const _PetAvatarWithSex({
    required this.pet,
    required this.size,
    this.language = AppLanguage.chinese,
  });

  final PetDemoProfile pet;
  final double size;

  /// 展示语言（性别徽标的读屏文案）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = pet.networkImageUrl?.trim();
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.surface,
                border: Border.all(color: PetColors.surface, width: 3),
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x130F172A),
                    offset: Offset(0, 4),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: PetNetworkImage(
                  url: avatarUrl ?? '',
                  fallback: Image.asset(
                    pet.image,
                    fit: BoxFit.cover,
                    cacheWidth: (size * 2).round(),
                  ),
                  fit: BoxFit.cover,
                  decodeWidth: (size * 2).round(),
                ),
              ),
            ),
          ),
          if (pet.sex.isKnown)
            Positioned(
              left: -3,
              bottom: -3,
              child: PetSexBadge(
                key: ValueKey('pet-switch-${pet.name}-sex'),
                sex: pet.sex,
                size: 20,
                borderWidth: 2,
                language: language,
              ),
            ),
        ],
      ),
    );
  }
}

class PetEntryChoiceSheet extends StatelessWidget {
  const PetEntryChoiceSheet({
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: const ValueKey('pet-entry-choice-sheet'),
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 36,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  messages.addPetLabel,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: -2,
                  child: PrototypeDialogCloseButton(
                    key: const ValueKey('pet-entry-choice-close'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _PetEntryChoiceTile(
            key: const ValueKey('pet-entry-choice-create'),
            kind: 0,
            title: messages.createPetSheetTitle,
            subtitle: messages.createPetSheetSubtitle,
            onTap: () => Navigator.of(context).pop(PetEntryChoice.create),
          ),
          const SizedBox(height: 9),
          _PetEntryChoiceTile(
            key: const ValueKey('pet-entry-choice-shared'),
            kind: 1,
            title: messages.addSharedPetSheetTitle,
            subtitle: messages.addSharedPetSheetSubtitle,
            onTap: () => Navigator.of(context).pop(PetEntryChoice.shared),
          ),
        ],
      ),
    );
  }
}

/// 全屏扫描分享宠物页。
///
/// 2026-09-21 用户口径：原本是「半透明遮罩 + 350 宽小卡片」弹窗，看起来像在毛球小屋
/// 上弹窗扫描；现改为**整页**（全屏取景 + 顶部标题 + 标准返回键），与创建宠物的
/// 拍照页同一形态。加入请求在飞期间不可退出的不变式保持不变
/// （`petShareJoinStateProvider` 是 autoDispose，退出会取消在飞的 accept）。
class SharedPetScanPage extends StatelessWidget {
  const SharedPetScanPage({
    super.key,
    this.initialInvitationCode,
    this.scannerBuilder,
  });

  /// 注册引导带过来的邀请码：进页面即自动开始加入。
  final String? initialInvitationCode;

  /// 测试注入用的扫码器构建器；线上走 `petShareScannerBuilderProvider`。
  final PetShareScannerBuilder? scannerBuilder;

  @override
  Widget build(BuildContext context) {
    return _SharedPetScanPageContent(
      initialInvitationCode: initialInvitationCode,
      scannerBuilder: scannerBuilder,
    );
  }
}

class _SharedPetScanPageContent extends ConsumerStatefulWidget {
  const _SharedPetScanPageContent({
    required this.scannerBuilder,
    required this.initialInvitationCode,
  });

  final PetShareScannerBuilder? scannerBuilder;
  final String? initialInvitationCode;

  @override
  ConsumerState<_SharedPetScanPageContent> createState() =>
      _SharedPetScanPageContentState();
}

class _SharedPetScanPageContentState
    extends ConsumerState<_SharedPetScanPageContent> {
  bool _popped = false;
  String? _startedInvitationCode;

  @override
  void initState() {
    super.initState();
    ref.listenManual<PetShareJoinState>(petShareJoinStateProvider, (
      previous,
      next,
    ) {
      if (_popped) return;
      if (next.phase == PetShareJoinPhase.succeeded) {
        _popped = true;
        final acceptedPet = next.acceptedPet;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pop(acceptedPet);
        });
        return;
      }
      if (next.phase != PetShareJoinPhase.failed) return;
      final failure = next.failure;
      // 「你已经是这只宠物的成员」这类**重试也没用**的失败：只弹一次全局 toast，
      // **留在当前页面**（不退出，用户 2026-09-21 口径）；页面内的那条红色文案
      // 对这几类不再显示（见 `_PetSharePreviewResult`）。网络/限流等可重试失败
      // 仍走页面内提示 + 「重试」。
      if (failure == null || !_terminalShareFailures.contains(failure.kind)) {
        return;
      }
      final message = ref.read(firstUseMessagesProvider).present(failure);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // 每次失败都提示（不去重）：用户再点一次「确认添加」应该再看到一次。
        showFurballToast(context, message: message);
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = widget.initialInvitationCode?.trim();
    if (code == null || code.isEmpty || _startedInvitationCode == code) return;
    _startedInvitationCode = code;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(petShareJoinStateProvider.notifier).start(code));
    });
  }

  PetShareScannerBuilder _scannerBuilder() {
    return widget.scannerBuilder ??
        ref.read(petShareScannerBuilderProvider) ??
        const PetCameraPetShareScannerBuilder();
  }

  FirstUseMessageCatalog get _messages => ref.read(firstUseMessagesProvider);

  /// 扫描步（黑底整页取景）的状态栏 / 导航栏样式：与「创建宠物」拍照页
  /// （`_PetCameraPage` 的那枚 `AnnotatedRegion`）**逐字段一致**——黑底白图标。
  static const SystemUiOverlayStyle _scanOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.black,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  /// 结果步是浅色整页（`0xFFF5F8FC`）：图标转深色，与「我的」等浅色二级页同一口径。
  static const SystemUiOverlayStyle _resultOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFFF5F8FC),
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petShareJoinStateProvider);
    final homeMessages = ref.watch(homeMessagesProvider);
    // 注意要把 `succeeded` 也算进来：加入成功后页面会立刻 pop，但这一帧如果回落到
    // 扫描态，就会「闪一下扫描页」（用户 2026-09-21 反馈）。
    final showResult =
        state.phase == PetShareJoinPhase.confirming ||
        state.phase == PetShareJoinPhase.accepting ||
        state.phase == PetShareJoinPhase.succeeded ||
        state.phase == PetShareJoinPhase.failed;
    // 加入请求在飞期间不允许退出：`petShareJoinStateProvider` 是 autoDispose，
    // 退出会让在飞的 acceptSharedPet 被取消，而服务端可能已经绑定成功 ——
    // 之后既拿不到 acceptedPet、首页也不刷新，用户会以为没加上。
    final accepting = state.phase == PetShareJoinPhase.accepting;
    final safeTop = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: showResult ? _resultOverlayStyle : _scanOverlayStyle,
      child: PopScope(
        canPop: !accepting,
        onPopInvokedWithResult: (didPop, _) {},
        child: Material(
          key: const ValueKey('shared-pet-scan-page'),
          // 扫描步骤：相机整页（铺满取景，不透明）；结果步骤：浅色整页。
          color: showResult ? const Color(0xFFF5F8FC) : Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 相机铺满整页（与创建宠物的拍照页同一形态）：标题/文案浮在画面之上，
              // 顶部不留黑边；「正在加入」等结果步骤改用浅色卡片。
              if (!showResult)
                Positioned.fill(
                  child: _SharedPetScanner(
                    scannerBuilder: _scannerBuilder(),
                    homeMessages: homeMessages,
                    onInvitation: (code) {
                      unawaited(
                        ref
                            .read(petShareJoinStateProvider.notifier)
                            .start(code),
                      );
                    },
                  ),
                ),
              // 压暗层**下沉到扫描视图内部**（见 `_SharedPetScanner` 的 Stack：相机之上、
              // 白框与提示之下）。这里原来是把整屏渐变压在 `_SharedPetScanner` **之上**
              // ——顶部压暗确实让压在相机上的返回键可读，但扫描框与框下那行提示也被一起
              // 压掉约 25% 黑，纯白提示因此在相机画面上看着是**灰字**（用户口径
              // 2026-11-05：「怎么将分享二维码放入框内这个文字是灰色的，不是白色的」）。
              // 位置一换，相机照旧被压暗（返回键可读性不变），白框与提示恢复纯白；
              // 渐变本身仍与「创建宠物」拍照页逐字一致（顶 `0x66` / 底 `0x99`）。
              // 顶部标题栏只留给结果步那张浅色整页（「确认分享宠物」）；扫描步按
              // 用户 2026-10-15 口径与「创建宠物」拍照页统一成**同款外壳**：顶部只有
              // 左上标准返回键、没有白色标题，提示文案贴在页面底部（见 `_SharedPetScanner`）。
              if (showResult)
                SafeArea(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 58,
                        child: Center(
                          child: Text(
                            homeMessages.confirmSharedPetTitle,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.pageTitle,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      // 结果内容自带布局（内部有 Expanded），这里给它整页剩余高度。
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: _PetSharePreviewResult(
                              state: state,
                              messages: _messages,
                              homeMessages: homeMessages,
                              onConfirm: () {
                                unawaited(
                                  ref
                                      .read(petShareJoinStateProvider.notifier)
                                      .confirm(),
                                );
                              },
                              onRetry: () {
                                final notifier = ref.read(
                                  petShareJoinStateProvider.notifier,
                                );
                                // 一次点击 = 一次新的尝试：`retry()` 只把状态退回
                                // `confirming`、并不发起 accept，所以这里紧接着再
                                // `confirm()`，失败会**再次弹 toast**（用户口径：
                                // toast 不能只弹一次、按钮保持「确认添加」）。
                                notifier.retry();
                                unawaited(notifier.confirm());
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Positioned(
                left: 20,
                top: safeTop + 12,
                // 与其它二级页一致：标准返回键；加入请求在飞时忽略点击。
                // 不换深色档：奶白圆面 + 深墨细箭头就是全 App 唯一那枚返回键
                //（2026-10 口径）——扫描步压在黑色相机画面上也照旧用它。
                child: ProfileBackButton(
                  key: const ValueKey('shared-pet-scan-back'),
                  onPressed: () {
                    if (accepting) return;
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetSharePreviewResult extends StatelessWidget {
  const _PetSharePreviewResult({
    required this.state,
    required this.messages,
    required this.homeMessages,
    required this.onConfirm,
    required this.onRetry,
  });

  final PetShareJoinState state;
  final FirstUseMessageCatalog messages;

  /// 首页目录（物种名 / 年龄 / 分享人这些首页口径的文案）。
  final HomeMessageCatalog homeMessages;

  final VoidCallback onConfirm;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final preview = state.preview;
    if (preview == null) {
      return _SharePreviewFailure(
        failure: state.failure,
        messages: messages,
        homeMessages: homeMessages,
      );
    }
    final pet = preview.pet;
    final owner = pet.sharedByDisplayName?.trim() ?? '';
    final breed = pet.breed?.trim();
    // 顶部主视觉走**品种专属待机动画**，且只认**云端**那一支：与首页宠物卡同一份
    // 注册表（`petIdleAnimationFor` 按服务端建档文案做关键词匹配，含毛色变体），
    // 取 `PetIdleAnimation.breedId`（＝云端清单里的 `setId`）交给
    // [PetIdleCloudImage] —— 与建档页立绘、宠物卡待机主体同一条链路。
    //
    // 为什么不能再用包内素材（改前的 `Image.asset(idleAnimation.assetFor(...))`）：
    // 包内帧动画素材已于 2026-10-10 整体上云（`3f8f6656` 删除 701 个 `.webp`，
    // 测试/出图只保留 8 套），而分享预览接口下发的宠物**不带**
    // `homeAnimationSetId`（见 `home_dashboard.dart` 里 `_cloudOnlyRendering` 的注释：
    // 「品种未收录 / 老接口 / 分享预览」），于是那些已下线品种的 asset 在包内根本
    // 不存在 —— 确认页中间是一片空白（用户 2026-10-13 报「扫别人分享的宠物，有的
    // 时候没有宠物形象」：品种落在已下线那 67 套时必空，落在保留的 8 套时正常）。
    //
    // 品种没命中专属素材时由注册表按物种兜底到通用犬 / 通用猫，物种未知也按狗处理
    // （与改前同一口径），所以 setId 永远非空；**当前口径下这一页只认云端那一支**
    // （用户要求禁用所有本地品种形象，见 `debugUseBundledPetBreedAssets`）——
    // 云端那支没就绪时停在加载占位，不再回退注册表里的包内素材。
    final isCat = pet.species == PetSpecies.cat;
    // 年龄档同样参与（用户口径 2026-11-02：年龄与品种分开；2026-10-13 补充：幼年 / 成年是
    // **建档时指定**的档位，先从落库品种文案读，见 [petLifeStageForPet]）：幼年档的宠物在
    // 分享确认页主视觉里也播幼年那一套；该品种没有幼年素材时照旧成年那一支，不留空窗。
    final idleSetId =
        petIdleAnimationFor(
          breed,
          species: isCat ? HomePetSpecies.cat : HomePetSpecies.dog,
          lifeStage: petLifeStageForPet(
            breed: breed,
            ageStage: pet.ageStage,
            ageYears: pet.ageYears,
          ),
        )?.breedId ??
        (isCat ? genericCatIdleAnimation : dogDefaultIdleAnimation).breedId;
    final species = isCat ? homeMessages.catLabel : homeMessages.dogLabel;
    final age = pet.ageYears == null
        ? homeMessages.ageUnknownLabel
        : homeMessages.ageYearsLabel(pet.ageYears!);
    final failure = state.failure;
    final accepting = state.phase == PetShareJoinPhase.accepting;
    final succeeded = state.phase == PetShareJoinPhase.succeeded;
    // 只有**可重试**的失败（网络/限流等，页面内有红字提示）才把按钮文案换成「重试」；
    // 「你已经是这只宠物的成员」这类终态失败只弹 toast，按钮保持「确认添加」，用户
    // 想再点一次就再点（会再弹一次 toast）。
    final retryableFailure =
        failure != null &&
        failure.kind != FirstUseFailureKind.cancelled &&
        !_terminalShareFailures.contains(failure.kind);
    final confirmLabel = succeeded
        ? homeMessages.addedLabel
        : accepting
        ? homeMessages.joiningLabel
        : retryableFailure
        ? homeMessages.retryLabel
        : homeMessages.confirmAddLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        children: [
          // 内容整块在页面里垂直居中（按钮仍贴底）。
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部中间：扫描到的宠物「待机动画」——按**品种**取**云端**素材
                  // （用户口径 2026-10-12：「确认分享宠物页面显示的不是根据品种生成的
                  // 动画」）。解析与渲染复用云端待机图那唯一一层（[PetIdleCloudImage]，
                  // ＝宠物卡待机主体 / 家园宠物主体 / 建档页立绘同一份实现）：动画 WebP
                  // 贴上就自动循环，「减少动效」由该层自己换静态首帧；云端那支没就绪时
                  // 它画包内注册表那一套（见 [idleSetId] 的注释）。
                  SizedBox(
                    key: const ValueKey('shared-pet-result'),
                    width: 210,
                    height: 210,
                    child: PetIdleCloudImage(
                      key: const ValueKey('shared-pet-result-cloud-image'),
                      setId: idleSetId,
                      // 解码宽度与宠物卡 / 毛球小屋家园的待机主体同一口径（480）。
                      cacheWidth: petStageIdleAnimationCacheWidth,
                      imageKey: const ValueKey('shared-pet-result-idle'),
                      stillKey: const ValueKey('shared-pet-result-idle-still'),
                      placeholderKey: const ValueKey(
                        'shared-pet-result-idle-placeholder',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    homeMessages.sharedPetTitle(owner),
                    key: const ValueKey('shared-pet-result-owner'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pet.name,
                    key: const ValueKey('shared-pet-result-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${breed == null || breed.isEmpty ? species : breed} · $age',
                    key: const ValueKey('shared-pet-result-meta'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF6F5F57),
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  // 终态失败（已是成员等）已经用 toast 提示过，页面内不再重复显示。
                  if (failure != null &&
                      failure.kind != FirstUseFailureKind.cancelled &&
                      !_terminalShareFailures.contains(failure.kind)) ...[
                    const SizedBox(height: 8),
                    Text(
                      messages.present(failure),
                      key: const ValueKey('shared-pet-result-failure'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: Color(0xFFBC674B),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // 材质换成全 App 唯一的珊瑚主行动胶囊（[PetPrimaryActionButton]，用户口径
          // 2026-10-15「所有类似的自写珊瑚按钮都按新按钮规范做」）：几何沿用原值
          // （310×46、14dp 字、w800），圆角并入规范的 [PetRadius.control]；不可点
          // （加入中 / 已加入）走共享按钮的米白禁用口径，原实现是裸
          // `GestureDetector`（没有按压缩放），故 `feedback: none` 保留手感。
          SizedBox(
            width: 310,
            height: 46,
            child: PetPrimaryActionButton(
              key: const ValueKey('shared-pet-result-confirm'),
              label: confirmLabel,
              onTap: accepting || succeeded
                  ? null
                  : failure == null
                  ? onConfirm
                  : onRetry,
              height: 46,
              radius: PetRadius.control,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
              semanticLabel: confirmLabel,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _SharePreviewFailure extends StatelessWidget {
  const _SharePreviewFailure({
    required this.failure,
    required this.messages,
    required this.homeMessages,
  });

  final FirstUseFailure? failure;
  final FirstUseMessageCatalog messages;

  /// 首页目录（这一页沿用首页口径的兜底提示）。
  final HomeMessageCatalog homeMessages;

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    final text =
        failure == null || failure.kind == FirstUseFailureKind.cancelled
        ? homeMessages.shareInviteCodeUnavailable
        : messages.present(failure);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 64,
              height: 64,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFF2F8FF),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '!',
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: PetTextSize.display,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              key: const ValueKey('shared-pet-result-failure'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: Color(0xFF6F5F57),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharedPetScanner extends StatefulWidget {
  const _SharedPetScanner({
    required this.scannerBuilder,
    required this.homeMessages,
    this.onInvitation,
  });

  final PetShareScannerBuilder scannerBuilder;

  /// 首页目录（扫描页的提示文案）。
  final HomeMessageCatalog homeMessages;
  final ValueChanged<String>? onInvitation;

  @override
  State<_SharedPetScanner> createState() => _SharedPetScannerState();
}

class _SharedPetScannerState extends State<_SharedPetScanner>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Widget _scannerView = widget.scannerBuilder.build(
    widget.onInvitation ?? (_) {},
  );

  /// 相机权限预检结果：`null` = 还没查完（只显示毛球占位，不挂相机）。
  ///
  /// 2026-11-20 用户口径（逐字）：「扫码添加分享宠物没有开启相机权限，直接就是黑屏，
  /// 没有对应的毛小球形象，提示文案和去开启按钮」——先查权限，没授权时直接渲染
  /// 页面背景 + 毛球 + 提示 + 去开启，根本不挂相机。
  bool? _cameraGranted;

  /// 是否正在等系统授权框的回包：系统框自己的 `inactive → resumed` 不能被当成
  /// 「从系统设置回来」再预检一遍（会和仍在等待回包的申请抢跑）。
  bool _permissionRequestActive = false;

  /// 申请相机权限（挡住生命周期重入，见 [_permissionRequestActive]）。
  Future<CameraPermissionRequestResult> _requestCameraPermission() async {
    _permissionRequestActive = true;
    try {
      return await requestCameraPermission();
    } finally {
      _permissionRequestActive = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkCameraPermission());
  }

  Future<void> _checkCameraPermission() async {
    final state = await checkCameraPermission();
    if (!mounted) return;
    var granted = state == CameraPermissionState.granted;
    // 「从未申请过」先弹一次系统授权框：Android 是底部那张「仅此次允许 /
    // 使用应用时允许」，iOS 是只弹一次的 Alert。不申请的话，Android 首次进入
    // 只会看到 App 自己的无权限版面（2026-12-03 用户口径），iOS 则连系统设置
    // 里都不会生成「相机」开关（2026-11-24 用户口径：「跳转系统设置后没有相机」）。
    if (state == CameraPermissionState.notDetermined) {
      final result = await _requestCameraPermission();
      if (!mounted) return;
      granted = result.granted;
    }
    setState(() => _cameraGranted = granted);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 系统授权框自己的 inactive → resumed 不算「从系统设置回来」。
    if (_permissionRequestActive) return;
    // 从系统设置回来：重新预检一次，开了权限就重新挂相机。
    if (state == AppLifecycleState.resumed && _cameraGranted == false) {
      unawaited(_checkCameraPermission());
    }
  }

  /// 「去开启」：系统还能弹授权框时先弹框，系统已经不再弹（iOS 拒绝过 /
  /// Android「禁止后不再询问」）才跳系统设置。是否弹框以原生返回的
  /// `dialogShown` 为准，避免用户刚点完「不允许」就被丢进设置页。
  Future<void> _enableCameraPermission() async {
    final result = await _requestCameraPermission();
    if (!mounted) return;
    if (result.granted) {
      await _checkCameraPermission();
      return;
    }
    if (result.dialogShown) return;
    final opened = await openPetCameraSystemSettings();
    if (!mounted) return;
    if (opened) return;
    showFurballToast(
      context,
      message: CameraMessageCatalog(
        widget.homeMessages.language,
      ).cameraOpenSettingsFailedHint,
      variant: FurballToastVariant.error,
    );
  }

  /// 扫描步顶部标题：与「创建宠物」拍照页同一坐标与样式（76dp 页头中线、19dp 加粗）。
  ///
  /// 2026-11-20 用户口径（逐字）：「添加分享宠物应该跟创建宠物页面一样有标题呀」——
  /// 2026-10-15 那版扫描步把标题整条去掉了；现在按创建宠物页补回来，颜色跟随底板：
  /// 压在相机上（[onDark]）用暖白 + 暗阴影，权限版面的浅色页底用深墨。
  Widget _titleBar({required bool onDark}) {
    return Positioned(
      left: 76,
      right: 76,
      top:
          MediaQuery.paddingOf(context).top +
          (PetSizes.pageHeaderHeight - 44) / 2,
      height: PetSizes.touchTarget,
      child: Center(
        child: Text(
          widget.homeMessages.addSharedPetSheetTitle,
          key: const ValueKey('shared-pet-scan-title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: TextStyle(
            color: onDark ? PetColors.onCoral : const Color(0xFF111827),
            fontSize: PetTextSize.pageTitle,
            fontWeight: PetTextWeight.bold,
            shadows: onDark
                ? const [
                    Shadow(
                      color: Color(0x99000000),
                      offset: Offset(0, 1),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }

  /// 相机权限缺失时的整页版面：页面背景 + 毛小球 + 一行提示 + 「去开启」。
  Widget _cameraBlockedView(CameraMessageCatalog camera) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // 权限版面是浅色页底：状态栏图标跟着转深墨（外层扫描步默认是黑底白图标）。
            const Positioned.fill(
              child: IgnorePointer(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.dark,
                    statusBarBrightness: Brightness.light,
                    systemNavigationBarColor: Color(0xFFF5F8FC),
                    systemNavigationBarIconBrightness: Brightness.dark,
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
            const PetAppBackground(),
            if (_cameraGranted == null)
              const Center(
                child: MaoqiuButlerOrb(
                  size: 96,
                  animationKeyPrefix: 'shared-pet-scan-permission-orb',
                ),
              )
            else
              _titleBar(onDark: false),
            Positioned(
              left: 24,
              right: 24,
              // 与「添加设备」无权限版面同一条基线：文案组底贴虚拟取景框
              // （252）上方 24dp。
              bottom: constraints.maxHeight / 2 - 126 + 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MaoqiuButlerOrb(
                    size: 96,
                    animationKeyPrefix: 'shared-pet-scan-permission-orb',
                  ),
                  // 与「添加设备 / 创建宠物」的权限版面同一套间距：毛球 ↔ 提示 16dp、
                  // 提示 ↔ 去开启 24dp（用户口径 2026-11-20：「添加分享宠物页面的提示
                  // 模块，明显去开启按钮距离上面的提示文案近了」）。
                  const SizedBox(height: 16),
                  Text(
                    camera.shareScanPermissionRequiredHint,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: 160,
                    child: PetFlatButton(
                      key: const ValueKey('shared-pet-scan-open-settings'),
                      label: camera.cameraPermissionOpenAction,
                      onTap: () => unawaited(_enableCameraPermission()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  late final AnimationController _scanController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _scanController
        ..stop()
        ..value = 0.5;
    } else if (!_scanController.isAnimating) {
      unawaited(_scanController.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = CameraMessageCatalog(widget.homeMessages.language);
    // 没授权 / 还在预检：不挂相机，直接给页面背景那一套（见 _cameraBlockedView）。
    if (_cameraGranted != true) return _cameraBlockedView(camera);
    // 整页取景（用户 2026-09-21 口径）：相机画面铺满全屏，中间只留扫描框 + 动画线。
    // 提示文案的位置在 2026-10-15 由「扫描框正下方」改到**页面底部**，与「创建宠物」
    // 拍照页统一成同款外壳（见下面那个 Positioned）。原来是「白底圆角小盒子里的
    // 310×310 取景框」。
    //
    // 压暗层的位置（用户口径 2026-11-05）：压**相机**、不压**取景内容**——层序是
    // 黑底 → 相机 → 渐变压暗 → 扫描框/动画线/提示。原来是页面层把这层渐变盖在
    // 整个扫描视图之上，白框与框下的提示一起被压掉约 25% 黑，纯白提示看起来是灰字。
    return Stack(
      key: const ValueKey('shared-pet-scanning'),
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF080808)),
        KeyedSubtree(
          key: const ValueKey('shared-pet-camera-preview'),
          child: _scannerView,
        ),
        // 上下各压一段深色（顶部让压在相机画面上的返回键可读，底部保留与「创建宠物」
        // 拍照页同一档的压暗），中段透明不遮相机。渐变与「创建宠物」拍照页**逐字一致**
        // （顶 `0x66` / 底 `0x99`）——两个入口从同一张「添加宠物」弹层进去，压暗程度必须一样。
        // 2026-11-20 起提示文案挪到扫描框上方，顶部的 `0x66` 同时兜住它的可读性；
        // 底部那段压暗只为与拍照页保持同一张底，不再承担文字背衬。
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x66000000),
                    Colors.transparent,
                    Color(0x99000000),
                  ],
                  stops: [0, 0.34, 1],
                ),
              ),
            ),
          ),
        ),
        // 顶部标题（2026-11-20：与创建宠物拍照页同款）。
        _titleBar(onDark: true),
        Center(
          child: Column(
            // 2026-11-20 用户口径（逐字）：「将分享二维码放入框内的提示文案要在扫描框的上面」
            // ——提示从页面底部移回扫描框正上方，与框作为一个整体垂直居中。
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  widget.homeMessages.placeShareQrInFrame,
                  textAlign: TextAlign.center,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.bodyLarge,
                    fontWeight: PetTextWeight.bold,
                    shadows: [
                      Shadow(
                        color: Color(0x99000000),
                        offset: Offset(0, 1),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                key: const ValueKey('shared-pet-scan-view'),
                width: 240,
                height: 240,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xE6FFFFFF),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _scanController,
                      builder: (context, _) => Positioned(
                        left: 16,
                        right: 16,
                        top: 22 + 196 * _scanController.value,
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFA886B),
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xB3FA886B),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PetEntryChoiceTile extends StatelessWidget {
  const _PetEntryChoiceTile({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final int kind;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          // 扁平口径：入口行是白底 + 一条发丝暖描边（secondary），不落影。
          color: PetFlatButtons.secondaryFace,
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            // 2026-10-26 用户口径（「添加宠物底部弹窗里面的图标还没换」）：两行图标
            // 换成与无宠物首页那两步入场卡**同一枚贴纸**（创建 = 狗头 + 珊瑚加号、
            // 分享 = 扫码框 + 绿色加号）；46dp 版位里居中 42dp，贴纸自带底色，不再套
            // 浅粉 / 浅蓝底 + 线框字形。
            SizedBox.square(
              dimension: 46,
              child: Center(
                child: Image.asset(
                  kind == 0
                      ? PetAssets.newUserCreatePetIcon
                      : PetAssets.newUserScanPetIcon,
                  width: 42,
                  height: 42,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                ],
              ),
            ),
            const PetChevron(),
          ],
        ),
      ),
    );
  }
}

class HomeRecordSheet extends StatefulWidget {
  const HomeRecordSheet({
    required this.kind,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final HomeRecordKind kind;

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  State<HomeRecordSheet> createState() => _HomeRecordSheetState();
}

class _HomeRecordSheetState extends State<HomeRecordSheet> {
  final _noteController = TextEditingController();
  late String _selectedValue;
  bool _mediaSelected = false;

  bool get _isMoment => widget.kind == HomeRecordKind.moment;

  HomeMessageCatalog get _messages => widget.messages;

  /// 当前档位的快捷选项（按目录语言取；「生活瞬间」为空列表）。
  List<String> get _options => widget.kind.optionsFor(_messages.language);

  @override
  void initState() {
    super.initState();
    // 「生活瞬间」这一档的初值是一张照片（本地口径），其余沿用目录选项。
    _selectedValue = _isMoment ? _messages.onePhotoLabel : _options[1];
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QUICK RECORD',
                      style: TextStyle(
                        color: PetColors.coral,
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.heavy,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.kind.sheetTitleFor(_messages.language),
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.pageTitle,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ),
              PrototypeDialogCloseButton(
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _isMoment ? _messages.momentPhotoHint : _messages.recordSyncHint,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
          const SizedBox(height: 18),
          if (_isMoment)
            _AlbumPicker(
              selected: _mediaSelected,
              messages: _messages,
              onTap: () => setState(() => _mediaSelected = true),
            )
          else
            Row(
              children: [
                for (final option in _options)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: option == _options.last ? 0 : 8,
                      ),
                      child: _ValueButton(
                        value: option,
                        selected: _selectedValue == option,
                        onTap: () => setState(() => _selectedValue = option),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          Text(
            _messages.noteOptionalLabel,
            style: const TextStyle(
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          TextField(
            controller: _noteController,
            minLines: 3,
            maxLines: 3,
            style: const TextStyle(
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
            ),
            decoration: InputDecoration(
              hintText: _isMoment
                  ? _messages.noteHintFetchedToy
                  : _messages.noteHintDrankWater,
              hintStyle: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.caption,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(11),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: const BorderSide(color: Color(0x1A784D3A)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PetRadius.control),
                borderSide: const BorderSide(color: PetColors.coral),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 材质换成全 App 唯一的珊瑚主行动胶囊（[PetPrimaryActionButton]，用户口径
          // 2026-10-15）：几何沿用原 M3 `FilledButton` 的取值（铺满、52dp、12 号字、
          // w800、左右各 24 内边距），圆角并入规范的 [PetRadius.control]；不可点
          // （生活瞬间未选照片）走共享按钮的米白禁用口径。原来那颗 `FilledButton`
          // 没有按压缩放，故 `feedback: none` 把这一点手感原样保留。
          SizedBox(
            width: double.infinity,
            height: 52,
            child: PetPrimaryActionButton(
              label: _messages.saveRecordLabel,
              onTap: _isMoment && !_mediaSelected
                  ? null
                  : () => Navigator.of(context).pop(
                      HomeRecordResult(
                        value: _selectedValue,
                        note: _noteController.text.trim(),
                      ),
                    ),
              height: 52,
              radius: PetRadius.control,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}

class HomeDeviceSheet extends StatelessWidget {
  const HomeDeviceSheet({
    required this.petName,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String petName;

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return _SheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetHeading(
            eyebrow: 'SMART HOME',
            title: messages.homeDevicesTitle,
            trailing: messages.devicesOnlineTrailing,
          ),
          const SizedBox(height: 18),
          _DeviceActionTile(
            icon: LucideIcons.video,
            iconBackground: PetColors.sky,
            title: messages.livingRoomCameraTitle,
            subtitle: messages.petInLivingRoomLive(petName),
            action: messages.viewLiveFeedAction,
            onTap: () => Navigator.of(context).pop(HomeDeviceAction.camera),
          ),
          const SizedBox(height: 10),
          _DeviceActionTile(
            icon: LucideIcons.utensils,
            iconBackground: const Color(0xFFF9E4A5),
            title: messages.smartFeederTitle,
            subtitle: messages.feederStatusSubtitle,
            action: messages.feedNowAction,
            onTap: () => Navigator.of(context).pop(HomeDeviceAction.feeder),
          ),
          const SizedBox(height: 10),
          _DeviceStatusTile(messages: messages),
        ],
      ),
    );
  }
}

class HomeFeedSheet extends StatefulWidget {
  const HomeFeedSheet({
    required this.petName,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String petName;

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  State<HomeFeedSheet> createState() => _HomeFeedSheetState();
}

enum _FeedStage { idle, preparing, executing, success }

class _HomeFeedSheetState extends State<HomeFeedSheet> {
  int _amount = 10;
  _FeedStage _stage = _FeedStage.idle;

  bool get _busy => _stage != _FeedStage.idle;

  HomeMessageCatalog get _messages => widget.messages;

  String get _buttonLabel => switch (_stage) {
    _FeedStage.idle => _messages.confirmDispenseLabel,
    _FeedStage.preparing => _messages.preparingSendLabel,
    _FeedStage.executing => _messages.deviceExecutingLabel,
    _FeedStage.success => _messages.dispenseSuccessLabel,
  };

  Future<void> _submit() async {
    if (_busy) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    setState(() => _stage = _FeedStage.preparing);
    await Future<void>.delayed(
      reduceMotion ? Duration.zero : const Duration(milliseconds: 320),
    );
    if (!mounted) return;
    setState(() => _stage = _FeedStage.executing);
    await Future<void>.delayed(
      reduceMotion ? Duration.zero : const Duration(milliseconds: 680),
    );
    if (!mounted) return;
    setState(() => _stage = _FeedStage.success);
    await Future<void>.delayed(
      reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
    );
    if (mounted) Navigator.of(context).pop(_amount);
  }

  @override
  Widget build(BuildContext context) {
    return _SheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SMART FEEDER',
            style: TextStyle(
              color: PetColors.coral,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _messages.extraMealTitle(widget.petName),
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _messages.fedTodaySummary,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final amount in const [5, 10, 15])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: amount == 15 ? 0 : 8),
                    child: _ValueButton(
                      value: '${amount}g',
                      selected: _amount == amount,
                      onTap: _busy
                          ? null
                          : () => setState(() => _amount = amount),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                _messages.feederLevelLabel,
                style: const TextStyle(
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(99)),
                  child: LinearProgressIndicator(
                    value: 0.72,
                    minHeight: 7,
                    color: PetColors.honey,
                    backgroundColor: Color(0xFFECE2D7),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                '72%',
                style: TextStyle(
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    // 扁平次行动档：白底 + 一条发丝暖描边 + 深墨字（主题已兜住
                    // `elevation: 0`），几何一行不动。
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PetFlatButtons.secondaryInk,
                      backgroundColor: PetFlatButtons.secondaryFace,
                      side: const BorderSide(
                        color: PetFlatButtons.secondaryBorder,
                        width: PetFlatButtons.borderWidth,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(PetRadius.control),
                      ),
                    ),
                    child: Text(_messages.cancelLabel),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  // 材质换成全 App 唯一的珊瑚主行动胶囊（[PetPrimaryActionButton]，
                  // 用户口径 2026-10-15）：几何沿用原 M3 `FilledButton` 的取值
                  // （48dp、14 号字、w800、左右各 24 内边距），圆角并入规范的
                  // [PetRadius.control]；出粮进行中（`_busy`）走共享按钮的米白禁用
                  // 口径（原先那颗自己把禁用底也画成珊瑚色）。原来那颗
                  // `FilledButton` 没有按压缩放，故 `feedback: none` 保留手感。
                  child: PetPrimaryActionButton(
                    label: _buttonLabel,
                    onTap: _busy ? null : _submit,
                    height: 48,
                    radius: PetRadius.control,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.heavy,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    feedback: PetPressFeedback.none,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({
    required this.child,
    this.minHeight,
    this.topPadding = 16,
    this.horizontalPadding = PetSpacing.s5,
    this.bottomPadding,
    this.scrollable = true,
  });

  final Widget child;
  final double? minHeight;
  final double topPadding;
  final double horizontalPadding;
  final double? bottomPadding;

  /// 是否由外层 `SingleChildScrollView` 承担滚动。
  ///
  /// 2026-10-29 用户口径（逐字）：「切换宠物弹窗弹出来有点卡顿，然后再里面滑动也卡，
  /// 切换宠物关闭时也卡」——切换宠物弹层自己有一个固定高度（348）的 `ListView`，
  /// 外层再套一层 `SingleChildScrollView` 是**嵌套滚动**：滚动时两层都参与布局与
  /// 重绘，再加上这张 42dp 大阴影的面板，弹出 / 滑动 / 关闭都会掉帧。这一档把外层
  /// 滚动关掉，只留内层列表滚；其它弹层不传，行为不变。
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: PetMotion.normal,
      padding: EdgeInsets.only(bottom: keyboard),
      child: PetBottomSheetSurface(
        constraints: BoxConstraints(minHeight: minHeight ?? 0, maxWidth: 600),
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          topPadding,
          horizontalPadding,
          bottomPadding ?? 28 + MediaQuery.paddingOf(context).bottom,
        ),
        // 面板材质统一交给 `PetBottomSheetSurface`（纯白面 / 28dp 顶圆角 / 向上柔影 /
        // 无抓手）；远端「切换宠物弹层关掉外层嵌套滚动」的性能口径保留在这一行。
        child: scrollable ? SingleChildScrollView(child: child) : child,
      ),
    );
  }
}

class _SheetHeading extends StatelessWidget {
  const _SheetHeading({
    required this.eyebrow,
    required this.title,
    required this.trailing,
  });

  final String eyebrow;
  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: PetColors.coral,
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.heavy,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
        ),
        Text(
          trailing,
          style: const TextStyle(
            color: PetColors.coral,
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _PetOption extends StatelessWidget {
  const _PetOption({
    required this.pet,
    required this.messages,
    required this.selected,
    required this.onTap,
  });

  final PetDemoProfile pet;

  /// 弹层文案目录（语言注入）。
  final HomeMessageCatalog messages;

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SheetTap(
      onTap: onTap,
      child: Container(
        key: ValueKey('pet-switch-option-${pet.name}'),
        height: 70,
        padding: const EdgeInsets.all(10),
        // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框。
        // 未选中仍保持白底无描边；已有的行尾勾选指示器保留，不新增/删除。
        decoration: BoxDecoration(
          color: selected ? PetListSelectStyle.face : PetColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: selected ? PetListSelectStyle.border : null,
        ),
        child: Row(
          children: [
            _PetAvatarWithSex(pet: pet, size: 48, language: messages.language),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Text(
                        pet.name,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      if (pet.sharedByDisplayName case final owner?) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: SharedPetOwnerTag(
                            key: ValueKey(
                              'pet-switch-shared-owner-${pet.name}',
                            ),
                            text: messages.sharedPetTitle(owner),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    pet.meta,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: PetColors.coral,
                  shape: BoxShape.circle,
                ),
                child: const ComicIcon(
                  LucideIcons.check,
                  size: 14,
                  color: PetColors.onCoral,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ValueButton extends StatelessWidget {
  const _ValueButton({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: OutlinedButton(
        onPressed: onTap,
        // 方案 A（用户 2026-11-23）：选中 = 极淡暖粉面 + 1.5dp 珊瑚实边，
        // 文字保持未选中态同一档深墨；未选中仍是白底 + 发丝暖描边。几何不动。
        style: OutlinedButton.styleFrom(
          foregroundColor: PetFlatButtons.secondaryInk,
          backgroundColor: selected
              ? PetOptionSelectStyle.face
              : PetFlatButtons.secondaryFace,
          side: selected
              ? PetOptionSelectStyle.borderSide
              : const BorderSide(
                  color: PetFlatButtons.secondaryBorder,
                  width: PetFlatButtons.borderWidth,
                ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
        ),
        child: Text(
          value,
          maxLines: 1,
          style: const TextStyle(
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _AlbumPicker extends StatelessWidget {
  const _AlbumPicker({
    required this.selected,
    required this.onTap,
    this.messages = const HomeMessageCatalog.chinese(),
  });

  final bool selected;
  final VoidCallback onTap;

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return _SheetTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          // 扁平口径：相册选择条走白底 + 一条发丝暖描边（secondary），
          // 不再铺浅桃渐变。
          color: PetFlatButtons.secondaryFace,
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(PetRadius.control),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PetColors.peach,
                borderRadius: BorderRadius.circular(13),
              ),
              child: ComicIcon(
                selected ? LucideIcons.check : LucideIcons.imagePlus,
                color: PetColors.coral,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selected
                        ? messages.photosSelectedLabel
                        : messages.pickFromAlbumLabel,
                    style: const TextStyle(
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    messages.maxSixItemsHint,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              selected ? messages.reselectLabel : messages.chooseAlbumLabel,
              style: const TextStyle(
                color: PetColors.coral,
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceActionTile extends StatelessWidget {
  const _DeviceActionTile({
    required this.icon,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBackground;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SheetTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          // 扁平口径：动作行是白底 + 一条发丝暖描边（secondary），不落影。
          color: PetFlatButtons.secondaryFace,
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(PetRadius.control),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ComicIcon(icon, color: PetColors.text, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              action,
              style: const TextStyle(
                color: PetColors.coral,
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceStatusTile extends StatelessWidget {
  const _DeviceStatusTile({this.messages = const HomeMessageCatalog.chinese()});

  /// 弹层文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8F1),
        borderRadius: BorderRadius.circular(PetRadius.control),
      ),
      child: Row(
        children: [
          const ComicIcon(LucideIcons.droplet, color: PetColors.info),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              messages.waterFountainOnlineLabel,
              style: const TextStyle(
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              color: PetColors.success,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(dimension: 7),
          ),
        ],
      ),
    );
  }
}

class _SheetTap extends StatefulWidget {
  const _SheetTap({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_SheetTap> createState() => _SheetTapState();
}

class _SheetTapState extends State<_SheetTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        duration: PetMotion.instant,
        scale: _pressed ? 0.985 : 1,
        child: AnimatedSlide(
          duration: PetMotion.instant,
          offset: _pressed ? const Offset(0, 0.025) : Offset.zero,
          child: widget.child,
        ),
      ),
    );
  }
}
