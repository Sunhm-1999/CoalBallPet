import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../app/providers/pet_deletion_providers.dart';
import '../app/providers/pet_archive_calendar_providers.dart';
import '../app/providers/session_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../app/providers/profile_providers.dart';
import '../auth/auth_models.dart';
import '../auth/auth_repository.dart';
import '../config/app_log.dart';
import '../config/feature_flags.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_demo_data.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_repository.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_messages.dart';
import '../home/home_models.dart';
import '../home/home_pet_interaction_reward.dart';
import '../home/home_pet_like_notifier.dart';
import '../home/home_repository.dart';
import '../home/pet_age_stage.dart';
import '../home/pet_idle_animations.dart';
import '../orders/orders_messages.dart';
import '../orders/orders_models.dart';
import '../orders/orders_repository.dart';
import '../payments/iap_models.dart';
import '../payments/iap_products_notifier.dart';
import '../payments/payment_models.dart';
import '../payments/service_agreement_link.dart';
import '../payments/service_payment_channels.dart';
import '../payments/service_purchase_controller_notifier.dart';
import '../pet_share/pet_share_messages.dart';
import '../pet_share/pet_share_repository.dart';
import '../profile/address_book_controller_notifier.dart';
import '../profile/iap_reconcile_controller_notifier.dart';
import '../profile/profile_data_controller_notifier.dart';
import '../profile/profile_membership_controller_notifier.dart';
import '../profile/profile_membership_purchase_controller_notifier.dart';
import '../profile/profile_membership_types.dart';
import '../profile/profile_messages.dart';
import '../profile/profile_orders_controller_notifier.dart';
import '../profile/profile_page_controller_notifier.dart';
import '../profile/profile_transactions_controller_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/home_sheets.dart';
import '../widgets/home_archive_calendar_entries.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_solid_action_face.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_illustration_background.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_gender.dart';
import '../widgets/pet_name_field.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_weight_picker.dart';
import '../widgets/prototype_dialog_close_button.dart';
import '../widgets/tab_shell_bridge.dart';
import '../widgets/profile_settings_widgets.dart';
import '../widgets/profile_account_card.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_utility_widgets.dart';
import '../widgets/profile_weight_picker_widgets.dart';
import '../widgets/profile_pet_widgets.dart';
import '../widgets/deactivation_confirm_dialog.dart';
import '../widgets/logout_confirm_dialog.dart';
import '../widgets/order_cancel_confirm_dialog.dart';
import '../widgets/profile_support_widgets.dart';
import '../widgets/profile_orders_widgets.dart';
import '../widgets/profile_security_widgets.dart';
import '../widgets/profile_dialogs_widgets.dart';
import '../widgets/profile_legal_document_widgets.dart';
import '../widgets/profile_pet_editor_widgets.dart';
import '../widgets/profile_pet_entry_widgets.dart';
import '../widgets/profile_birth_picker_widgets.dart';
import '../widgets/profile_about_widgets.dart';
import '../widgets/profile_address_widgets.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_segment_tabs.dart';
import 'devices_page.dart';
import 'main_tab_page.dart';
import 'new_user_pet_creation_flow.dart';
import 'pet_breed_picker_page.dart';
import 'pet_share_page.dart';
import 'profile_page_widgets.dart';
import 'profile_pet_creation_flow.dart';

import '../theme/pet_typography.dart';

const _profileSamoyedPortrait = 'assets/pet_app/profile-about-samoyed.png';
const _profileGoldenShadedPortrait = 'assets/pet_app/pet-golden-shaded.png';

/// 宠物头像行的展示侧解码宽度：`ProfilePetEntryItem` 用 `ProfilePetAvatar(size: 52)`，
/// 组件内按 `size * 2` 取 `cacheWidth`（见 `profile_pet_widgets.dart`）。
/// 预取必须用同一个宽度，否则缓存条目展示侧读不到。
const _profilePetAvatarDecodeWidth = 104;

String profilePortraitFor(PetDemoProfile pet) => switch (pet.image) {
  PetAssets.petSamoyed => _profileSamoyedPortrait,
  PetAssets.petCat => _profileGoldenShadedPortrait,
  _ => pet.image,
};

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({
    this.navEntryIndex = 0,
    this.homePets,
    this.openMembership = false,
    this.openOrders = false,
    this.openOrderNo,
    this.openPets = false,
    this.openPetDetail = false,
    this.hidePetDetailWeight = false,
    this.openTopup = false,
    this.openLedger = false,
    this.openHelp = false,
    this.onPetCreated,
    this.onPetUpdated,
    this.tabShellBridge,
    super.key,
  });

  final int navEntryIndex;
  final List<HomePet>? homePets;
  final bool openMembership;
  final bool openOrders;

  /// 外部入口直达订单详情时携带的商户订单号；为空表示不直达详情。
  final String? openOrderNo;
  final bool openPets;
  final bool openPetDetail;

  /// 从「宠物档案」打开编辑资料时，体重改为在档案的体重模块里记录；
  /// 这里隐藏原有的服务端资料体重行，避免出现两套体重的可写入口。
  final bool hidePetDetailWeight;
  final bool openTopup;

  /// 直达「我的毛球」（毛球明细）二级表面。
  ///
  /// 用户口径 2026-11-23（逐字）：「毛球小屋右上角的我的毛球的点击路由要改一下，
  /// 统一进入到我的毛球的页面，现在是到了铲屎官中心的页面」——首页顶栏那枚余额胶囊
  /// 不再落到铲屎官中心。
  final bool openLedger;

  /// 直达「帮助与反馈」二级表面（云回看常见问题页的入口用它，见 `ProfilePageEntry`）。
  final bool openHelp;
  final Future<List<HomePet>> Function(String petId)? onPetCreated;
  final ValueChanged<HomePet>? onPetUpdated;

  /// 主 Tab 外壳桥：非空表示本页作为 [MainTabPage] 的「我的」Tab 内嵌，
  /// 此时不渲染自身底部导航与 PopScope，返回/回顶行为委托外壳统一处理。
  final TabShellBridge? tabShellBridge;

  /// 测试专用开关：头像签名到期判定的清单年龄阈值。
  ///
  /// 生产恒为 [HomeControllerNotifier.petMediaUrlRenewAfter]（90 分钟）；用例无法
  /// 真的等 90 分钟，故允许把它调小以验证「过期 → 进入我的页续签一次」的时序。
  @visibleForTesting
  static Duration petAvatarRenewAfterOverride =
      HomeControllerNotifier.petMediaUrlRenewAfter;

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

typedef _ProfileSurface = ProfilePageSurface;

/// 页面外壳订阅的 state 字段（性能批次 4）：页面与回归用例共用同一处口径，
/// 避免「页面收窄了订阅、用例却按旧口径断言」的漂移。
///
/// 只包含**外壳自身渲染**真正消费的字段：顶栏昵称/手机号、会员购买浮层的
/// 存在性（`membershipPurchaseFlowActive`）、底部导航头像（`profilePets`）。
/// 会员档位（`selectedPlan`）、计费周期（`billingCycle`）、充值档位
/// （`selectedTopupPoints`）、表单编辑（`editingXxx`）等属于二级面/浮层内部的
/// 局部状态，由 [_ProfileSurfaceStateScope] 订阅 —— 它们既不放这里、也不能
/// 没人订阅，否则写入后没有任何 widget 重建（表现为「点白银/黄金铲屎官不切换」
/// 这类点不动的 bug）。
///
/// 若外壳将来要用到新字段，必须加进这里 —— 漏加**不会**编译报错（页面里的
/// getter 走 `ref.read`，不看订阅口径），只会让外壳那块 UI 静默不更新；
/// 口径用例 `test/profile/profile_page_rebuild_scope_test.dart` 是唯一守卫。
({
  ProfilePageSurface surface,
  bool membershipPurchaseFlowActive,
  String nickname,
  String maskedPhone,
  List<PetDemoProfile> profilePets,
})
profileShellStateOf(ProfilePageState state) => (
  surface: state.surface,
  membershipPurchaseFlowActive: state.membershipPurchaseFlowActive,
  nickname: state.nickname,
  maskedPhone: state.maskedPhone,
  profilePets: state.profilePets,
);

/// 页面外壳订阅的 action 字段（同上口径）。
({bool petUpdateSubmitting, bool feedbackSubmitting}) profileShellActionOf(
  ProfilePageActionState state,
) => (
  petUpdateSubmitting: state.petUpdateSubmitting,
  feedbackSubmitting: state.feedbackSubmitting,
);

/// 「我的」主页钱包订阅口径（性能批次 13 / NEW-3，字段级 select）。
///
/// 主页只显示余额与任务中心：钱包轮询（充值到账确认）返回的
/// `OrdersWalletSummary` 是**新对象**，整对象 watch 时即便余额没变也会重建整块
/// 主页；按 `(balance, taskCenter)` 取值后，等值写入不再通知主页。
typedef ProfileMainWallet = ({int? balance, OrdersTaskCenter? taskCenter});

ProfileMainWallet profileMainWalletOf(ProfileWalletData state) =>
    (balance: state.walletSummary?.balance, taskCenter: state.taskCenter);

/// 「我的」主页会员订阅口径（同上）：只取主页卡片展示所需的中心数据与档期。
typedef ProfileMainMembership = ({
  OrdersMembershipCenter? center,
  OrdersMembershipSchedule? schedule,
});

ProfileMainMembership profileMainMembershipOf(ProfileMembershipData state) =>
    (center: state.center, schedule: state.schedule);

/// 主页订阅面（唯一定义处）：页面 `_ProfileDataScope(mainSurface: true)` 调用本
/// 函数完成订阅，回归用例挂载探针 widget 调用同一函数（见
/// `test/profile/profile_main_surface_scope_test.dart`）——改口径即改用例行为。
///
/// **刻意不含** `profileTransactionsStateProvider`（订单台账）与
/// `profileMembershipPurchaseStateProvider`（会员购买流程）：主页不显示这两份
/// 数据，而它们会被 3s 轮询（支付确认 / 充值到账 / 会员待确认）每拍新建 state，
/// 原先会让主页在支付等待窗口内被反复整块重建。
void watchProfileMainSurface(WidgetRef ref) {
  ref.watch(profileDataStateProvider.select(profileMainWalletOf));
  ref.watch(profileMembershipStateProvider.select(profileMainMembershipOf));
}

/// 「我的」二级面（非主页）的数据订阅分组。
///
/// 口径来自**逐 surface 的消费面核对**：对每个 `_xxxPage(...)` 方法体统计其对
/// 四个会话级 provider 的全部读取（getter 与直接 `ref.read`），结论见
/// [watchProfileDataSurface] 各分支注释。`ProfilePageSurface` 主 switch 会因
/// 不穷尽而**编译失败**，新增 surface 时必须显式选择分组。
enum ProfileDataSurface {
  /// 「我的」主页：走 [watchProfileMainSurface]（余额/任务中心 + 会员中心/档期）。
  main,

  /// 收货地址 / 地址编辑 / 账号与安全 / 改密 / 注销 / 宠物列表 / 宠物详情 /
  /// 帮助反馈 / 关于 / 用户协议 / 隐私协议：核对结论为**零消费**——这些方法体里
  /// 没有任何对四个会话级 provider 的读取。
  none,

  /// 铲屎官中心（会员）：余额卡 + 会员中心/档期。
  membership,

  /// 会员购买浮层：会员中心/档期 + 会员购买流程。
  membershipOverlay,

  /// 明细台账：台账（含分页/日期/筛选/区间汇总） + 余额兜底。
  ledger,

  /// 充值：充值档位（含加载/失败）+ 余额。
  topup,

  /// 我的订单列表：只消费订单自己的状态。
  orders,

  /// 订单详情：**与改造前一致不订阅**（进入时由 `profilePageStateProvider` 变化
  /// 重建，页面内的 `ref.read(profileOrdersStateProvider).selectedOrder` 只做取值）。
  orderDetail,
}

/// 二级面订阅面（唯一定义处）：只订阅该 surface 真正消费的字段。
///
/// 主页走 [watchProfileMainSurface]；两者都有回归用例挂探针 widget 调用同一函数
/// （改口径即改用例行为），见 `test/profile/profile_surface_scope_test.dart`。
///
/// 关键点：原先每个二级面都是「四个整对象 watch」，而其中三处 3s 轮询
/// （支付确认 / 充值到账 / 会员待确认）每拍都会新建 state 对象
/// （`ProfileWalletData` / `ProfileMembershipData` 均无值相等语义），
/// 于是「宠物页」这类**完全不显示这些数据**的页面也会被反复整块重建。
void watchProfileDataSurface(WidgetRef ref, ProfileDataSurface surface) {
  switch (surface) {
    case ProfileDataSurface.main:
      watchProfileMainSurface(ref);
    case ProfileDataSurface.none:
      // 零消费：不订阅任何会话级 provider。
      break;
    case ProfileDataSurface.membership:
      // `_membershipPage`：`_balance`（walletSummary.balance）、
      // `_membershipState` / `_membershipCenter`（center + schedule）。
      ref.watch(profileDataStateProvider.select((s) => s.walletSummary));
      ref.watch(
        profileMembershipStateProvider.select(
          (s) => (center: s.center, schedule: s.schedule),
        ),
      );
    case ProfileDataSurface.membershipOverlay:
      // `_buildMembershipOverlay`：`_membershipOverlay` / `_pendingMembershipPurchase`
      // / `_completedMembershipPurchase` / `_pendingPaymentPurchase` /
      // `_membershipPurchaseSubmitting` / `_membershipPendingChecking` /
      // `_membershipPendingTimedOut` + `_membershipCenter` / `_membershipState`。
      ref.watch(
        profileMembershipStateProvider.select(
          (s) => (center: s.center, schedule: s.schedule),
        ),
      );
      ref.watch(
        profileMembershipPurchaseStateProvider.select(
          (s) => (
            overlay: s.overlay,
            pendingPurchase: s.pendingPurchase,
            completedPurchase: s.completedPurchase,
            pendingPaymentPurchase: s.pendingPaymentPurchase,
            submitting: s.submitting,
            pendingChecking: s.pendingChecking,
            pendingTimedOut: s.pendingTimedOut,
          ),
        ),
      );
    case ProfileDataSurface.ledger:
      // `_ledgerPage`：`_walletTransactions` / `_ledgerLoading` / `_ledgerLoadingMore`
      // / `_ledgerError` / `_ledgerHasMore` / `_ledgerFilter` +
      // `ledgerYear`/`ledgerMonth`（月份标签与翻月）+ `periodSummary`（区间汇总）
      // + `_balance` / `_purchasedPoints` / `_activityPoints`（均来自 walletSummary）。
      ref.watch(profileDataStateProvider.select((s) => s.walletSummary));
      ref.watch(
        profileTransactionsStateProvider.select(
          (s) => (
            transactions: s.transactions,
            hasMore: s.hasMore,
            ledgerLoading: s.ledgerLoading,
            ledgerLoadingMore: s.ledgerLoadingMore,
            ledgerError: s.ledgerError,
            filter: s.filter,
            ledgerYear: s.ledgerYear,
            ledgerMonth: s.ledgerMonth,
            periodSummary: s.periodSummary,
            periodLoading: s.periodLoading,
            periodError: s.periodError,
          ),
        ),
      );
    case ProfileDataSurface.topup:
      // `_topupPage`：`_pointPurchaseOptions` / `_topupLoading` / `_topupError`
      // + `_balance`。
      ref.watch(profileDataStateProvider.select((s) => s.walletSummary));
      ref.watch(
        profileTransactionsStateProvider.select(
          (s) => (
            pointPurchaseOptions: s.pointPurchaseOptions,
            topupLoading: s.topupLoading,
            topupError: s.topupError,
          ),
        ),
      );
    case ProfileDataSurface.orders:
      ref.watch(profileOrdersStateProvider);
      // 待支付订单的「去支付」续付门控依赖账号级渠道口径（会员中心快照里的
      // `applePayEnabled`）：快照后到时按钮必须跟着刷新，否则白名单 iOS 账号会
      // 在多出一段时间的钱包续付入口。
      ref.watch(
        profileMembershipStateProvider.select(
          (s) => s.center?.applePayEnabled ?? false,
        ),
      );
    case ProfileDataSurface.orderDetail:
      // 与改造前一致：不订阅（见 [ProfileDataSurface.orderDetail]）。
      break;
  }
}

/// `ProfilePageSurface` → 订阅分组（穷尽 switch：新增 surface 会编译失败）。
ProfileDataSurface profileDataSurfaceOf(ProfilePageSurface surface) {
  return switch (surface) {
    ProfilePageSurface.main => ProfileDataSurface.main,
    ProfilePageSurface.membership => ProfileDataSurface.membership,
    ProfilePageSurface.ledger => ProfileDataSurface.ledger,
    ProfilePageSurface.topup => ProfileDataSurface.topup,
    ProfilePageSurface.orders => ProfileDataSurface.orders,
    ProfilePageSurface.orderDetail => ProfileDataSurface.orderDetail,
    ProfilePageSurface.addresses ||
    ProfilePageSurface.addressEditor ||
    ProfilePageSurface.security ||
    ProfilePageSurface.password ||
    ProfilePageSurface.deactivation ||
    ProfilePageSurface.pets ||
    ProfilePageSurface.petDetail ||
    ProfilePageSurface.help ||
    ProfilePageSurface.about ||
    ProfilePageSurface.userAgreement ||
    ProfilePageSurface.privacyPolicy ||
    // 任务中心 / 资产 / 邀请卡这几个同级入口页：数据由各页面自己的 provider 加载，
    // 页面方法体里不读四个会话级 provider。
    ProfilePageSurface.taskCenter ||
    ProfilePageSurface.assets ||
    ProfilePageSurface.invite => ProfileDataSurface.none,
  };
}

typedef _BillingCycle = ProfileMembershipBillingCycle;
typedef _MembershipPurchaseIntent = ProfileMembershipPurchaseIntent;
typedef _MembershipOverlay = ProfileMembershipOverlay;
typedef _MembershipPurchase = ProfileMembershipPurchase;
typedef _MembershipEntitlement = ProfileMembershipEntitlement;

class _ProfilePageState extends ConsumerState<ProfilePage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final GlobalKey<PasswordResetCardState> _passwordResetKey = GlobalKey();

  /// 帮助与反馈页底部「提交反馈」浮层的 key：页内返回 / 系统返回时先收起浮层，
  /// 避免 surface 切换期间按钮还压在新页面上（见 [_back]）。
  final GlobalKey<_ScreenFooterOverlayState> _helpFooterKey = GlobalKey();

  /// 毛球详情页底部「保存修改」浮层的 key：页内返回 / 系统返回时先收起浮层，
  /// 否则 surface 滑动动画期间按钮还压在新页面上（与帮助与反馈同一套处理）。
  final GlobalKey<_ScreenFooterOverlayState> _petDetailFooterKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _memberPlansController = ScrollController();
  final TextEditingController _feedbackController = TextEditingController();

  /// 「联系方式」下方的窄输入框（用户留联系电话 / 邮箱，供客服回访）。
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _petDetailNameController =
      TextEditingController();
  final FocusNode _feedbackFocusNode = FocusNode();

  final GlobalKey<AddressEditorCardState> _addressEditorKey = GlobalKey();
  ProviderContainer? _providerContainer;
  bool _navEntryScheduled = false;

  /// 宠物详情页「品种」行打开的**整页品种选择器**（与建档页同一个 `PetBreedPickerPage`）。
  ///
  /// 它和建档流程一样是**流程内的一层**、不走 `Navigator.push`：详情页本身是
  /// 「单路由 + 表面机」，插一条真实路由会让返回栈语义与 `PopScope` 拦截逻辑分叉
  /// （AGENTS §35）。所以这里只是一份瞬时的页内 UI 状态（§18），不放进 Provider。
  bool _petBreedPickerOpen = false;

  /// 体重保存请求在飞时的防抖标记：体重弹层确认即保存（2026-10-27 起走服务端），
  /// 连点两次会发两条覆盖写；只用于页内瞬时 UI 状态，不进 Provider（§18）。
  bool _petWeightSubmitting = false;

  /// 首屏图片预取的一次性守卫：`didChangeDependencies` 会随依赖变化重入
  /// （键盘弹起 / 主题变化 / 字体缩放等），无守卫时整套预取会反复重跑。
  bool _imagesPrecached = false;

  /// 内嵌主 Tab 时已注册「切回我的」会员刷新监听的标记，防止重复注册。
  bool _membershipTabListenerAttached = false;

  /// 头像签名 URL 续签：在飞合并（一屏多个头像同时失败只发一条请求）。
  Future<void>? _petAvatarRenewInFlight;

  /// 头像续签最近一次发起时刻，用于冷却（连失败也计入）。
  DateTime? _petAvatarRenewAttemptedAt;

  /// 头像续签代数：递增即让展示侧「重签后 URL 字符串没变也重取一次图」。
  int _petAvatarRenewalToken = 0;

  /// 进入「我的」时的一次性续签检查守卫（`didChangeDependencies` 会随依赖变化重入）。
  bool _petAvatarRenewalEntryChecked = false;

  /// 「我的宠物」里**正在退出分享**的那只宠物 ID（瞬时页内状态，§18）。
  ///
  /// 只服务于那一枚删除按钮：非空即把对应行切成「转圈 + 不可点」，既避免连点重复提交
  /// （第二次会拿到 404「该分享已不存在」），也让用户知道这一下点到了。不放进 Provider：
  /// 它不跨页面共享，值也只在这一次异步操作的生命周期里有意义。
  String? _leavingSharedPetId;

  /// 正在删除中的**自有**宠物 ID（瞬时页内状态，§18）。
  ///
  /// 与 [_leavingSharedPetId] 同构：只服务详情页右上角那枚删除图标，非空即切成
  /// 转圈 + 不可点，避免二次确认关掉后、请求还在飞时再次点开重复提交。真正的
  /// 请求互斥与取消由 `ProfilePageActionControllerNotifier.deletePet` 负责。
  String? _deletingOwnerPetId;

  /// 删除成功后由 `removeDeletedPet` 返回的「下一次刷新优先宠物」。
  ///
  /// 首页 `refresh()` 刻意**推迟到确认弹层关闭、详情页退回之后**再发：若在弹层还
  /// 开着时就重拉，删最后一只宠物时 `noPets` 会立刻触发首页跳「创建宠物」引导，
  /// 与弹层关闭 / 页面返回抢同一条导航栈。这里只暂存一个值，不是第二个真源。
  String? _deletedPetRefreshPreferredId;

  /// 续签最小间隔：一屏多个头像可能同时失败，冷却避免刷请求；签名窗口是 2 小时，
  /// 5 分钟冷却不会让用户错过恢复窗口。
  static const _petAvatarRenewCooldown = Duration(minutes: 5);
  // openMembership 直达铲屎官中心：会员档位就绪后把卡片定位到当前生效档位
  // 一次（缓存/网络两条路径都覆盖），此后用户手动切换不再跟随。
  bool _membershipEntryPlanSyncAttached = false;
  bool _membershipEntryPlanSynced = false;
  late final ProfileLegalDocument? _initialLegalDocument;
  late final ProfilePageEntry _entry;
  AuthRepository? _accountRepository;
  HomeRepository? _petRepository;
  HomeMessageCatalog _homeMessages = const HomeMessageCatalog.chinese();

  /// 预览兜底订单数据源：这里的默认值只是 `didChangeDependencies` 之前的占位，
  /// 实际生效的是同方法里按当前语言取的赋值（`PreviewOrdersRepository(language:)`）。
  OrdersRepository _ordersRepository = const PreviewOrdersRepository();
  OrdersMessageCatalog _ordersMessages = const OrdersMessageCatalog.chinese();

  /// 外部入口直达订单详情时的首屏加载态；只在 [ProfilePage.openOrderNo] 非空时使用。
  bool _orderDetailLoading = false;
  String? _orderDetailError;
  bool _openOrderDetailLoadScheduled = false;

  /// 正在取消中的订单号：列表卡与详情页按它禁用按钮并显示 loading。
  final Set<String> _cancelingOrderNos = <String>{};
  Future<void>? _accountProfileLoad;
  bool _accountProfileLoadScheduled = false;
  bool _petListLoadScheduled = false;

  /// 首页宠物集合 → 本页宠物列表的订阅是否已挂上（见 [_attachHomePetsSync]）。
  bool _homePetsSyncAttached = false;
  bool _profileDataLoadScheduled = false;
  final ScrollController _ordersScrollController = ScrollController();

  ProfilePageState get _pageState => ref.read(profilePageStateProvider(_entry));

  /// 「我的」文案目录：build 与事件回调都会用，统一走 `ref.read`
  /// （语言在启动期由 `appConfigProvider` 固定，页面不需要为切语言重建）。
  ProfileMessageCatalog get _messages => ref.read(profileMessagesProvider);

  /// 退出分享用的文案目录（「我的宠物」里被分享宠物那一枚删除按钮）。
  ///
  /// 复用宠物分享域自己的目录，而不是在「我的」目录里再抄一套：删的就是那条分享关系，
  /// 与分享页的「移除家人」是同一个域，失败提示也共用同一份错误码映射
  /// （`USER_PET_CAREGIVER_NOT_FOUND` 等），两处口径不会漂移。
  PetShareMessageCatalog get _petShareMessages =>
      ref.read(petShareMessagesProvider);

  ProfilePageActionState get _pageAction =>
      ref.read(profilePageActionStateProvider);

  ProfilePageControllerNotifier get _pageController =>
      ref.read(profilePageStateProvider(_entry).notifier);

  ProfilePageActionControllerNotifier get _pageActionController =>
      ref.read(profilePageActionStateProvider.notifier);

  _ProfileSurface get _surface => _pageState.surface;

  List<_ProfileSurface> get _surfaceHistory => _pageState.surfaceHistory;

  _BillingCycle get _billingCycle => _pageState.billingCycle;

  String get _selectedPlan => _pageState.selectedPlan;

  String get _visibleSelectedPlan => _selectedPlan;

  bool get _membershipPurchaseFlowActive =>
      _pageState.membershipPurchaseFlowActive;

  // 「我的订单」续付、会员购买与毛球充值共用同一个服务法币购买编排器：
  // 去支付防重入、会话号、回到前台才开始计时的 10 秒等待窗口、3 秒 × 20 次的
  // 待确认轮询全部归 `ServicePurchaseControllerNotifier` 所有，本页只读取其状态
  // 驱动 UI，不再各自维护一套计时器与标记。
  ServicePurchaseControllerNotifier get _purchaseController =>
      ref.read(servicePurchaseControllerProvider.notifier);

  ServicePurchaseState get _purchaseState =>
      ref.read(servicePurchaseControllerProvider);

  /// 「我的订单」去支付入口的防重入：只按订单续付这一个流程判定，会员购买 /
  /// 毛球充值在进行中时不应阻塞本入口（两者入口互不相干）。
  bool get _orderPaySubmitting =>
      _purchaseState.isBusyFor(ServicePurchaseFlow.orderResume);

  /// 已进入待确认轮询的订单号；未进入轮询时为 null——此时视为「仍在等待渠道
  /// 回调」，任何新的去支付都要被拦截，避免 Android 微信桥把两笔在途支付判为
  /// PAYMENT_IN_PROGRESS。
  String? get _orderPayPollOrderNo =>
      _purchaseState.stage == ServicePurchaseStage.polling
      ? _purchaseState.orderNo
      : null;

  /// 编排器的页面宿主：支付终态后退出订单详情页并刷新列表台账。
  ServicePurchaseHost get _purchaseHost => ServicePurchaseHost(
    onExitDetail: () {
      if (_surface == _ProfileSurface.orderDetail) _back();
    },
    refreshOrders: _loadOrders,
  );

  int? get _pointBalance => _pageState.pointBalance;

  String get _nickname => _pageState.nickname;

  String get _maskedPhone => _pageState.maskedPhone;

  UserProfile? get _userProfile => _pageState.userProfile;

  List<PetDemoProfile> get _profilePets => _pageState.profilePets;

  Map<String, HomePet> get _homePetsById => _pageState.homePetsById;

  HomePet? get _editingHomePet => _pageState.editingHomePet;

  PetSex? get _editingPetSex => _pageState.editingPetSex;

  PetBirthMonth? get _editingPetBirthMonth => _pageState.editingPetBirthMonth;

  /// 详情页「体重」行的展示值（`null` = 服务端档案未填写）。
  double? get _editingPetWeightKg => _pageState.editingPetWeightKg;

  String? get _editingPetBreed => _pageState.editingPetBreed;

  HomePetSpecies? get _editingPetSpecies => _pageState.editingPetSpecies;

  /// 这只宠物在服务端的物种**未确权**（`pet.species` 缺失 / 空 / `PET_SPECIES_UNSPECIFIED`
  /// / 脏值 ⇒ 客户端解析成 [HomePetSpecies.unknown]）。
  ///
  /// 《给 App 的对接核对单 · 猫狗双物种》§三.1：这类存量宠物在服务端**静默按犬兜底**
  /// （母版图与 6 个动作模板都走犬那一套），养的是猫就会出成「按狗画的猫」，而链路上
  /// 没有任何一处报错 —— 这一步只能靠客户端核对与回填。所以详情页必须留一条**确权**的路：
  /// 未确权时把「物种与品种」选择器放开到狗 + 猫全量（见 [_petBreedPickerSpeciesFilter]），
  /// 用户选中哪一行就把那一行的物种 + 品种一起下发（见 [_savePetDetail]），服务端据此回填。
  ///
  /// 判定只看**服务端快照**（`editingHomePet`），不看用户刚选中的编辑态：未确权状态下用户
  /// 想改主意（先点猫咪、再改回狗狗）时，选择器必须仍然两个物种都开着。
  bool get _petSpeciesUnconfirmed =>
      _editingHomePet?.species == HomePetSpecies.unknown;

  /// 详情页「品种」行当前**用来打勾**的物种（[HomePetSpecies]）。
  ///
  /// 优先用户刚选中的（[HomePetSpecies]），其次宠物快照；未确权物种落回品种目录：
  /// 目录里能查到这一项就用它的物种，查不到就按「狗狗」——与建档页 `petType` 的取值口径
  /// 一致（`'狗狗' / '猫咪'` 是**值**）。它只用于「给哪一行打勾」与已确权宠物的列表收窄；
  /// **不表示**服务端已经确权（未确权时收窄走 [_petBreedPickerSpeciesFilter]，返回 `null`）。
  PetBreedSpecies get _editingPetBreedSpecies {
    final species = _editingPetSpecies;
    if (species == HomePetSpecies.dog) return PetBreedSpecies.dog;
    if (species == HomePetSpecies.cat) return PetBreedSpecies.cat;
    return petBreedOptionFor(_editingPetBreed)?.species ?? PetBreedSpecies.dog;
  }

  /// 「物种与品种」选择器的**物种收窄**。
  ///
  /// * 已确权（`dog` / `cat`）⇒ 收窄到当前宠物物种：产品口径（2026-10-19）不允许跨物种
  ///   修改，服务端对物种不一致的请求直接 400，所以详情页不给用户选到会被拒的那些行。
  /// * **未确权 ⇒ `null`（狗 + 猫全量目录）**：这是存量宠物补物种的**唯一入口**，收窄成
  ///   猜测的物种就会把另一物种的品种全部藏起来，猫主人无从确权（核对单 §三.1）。
  PetBreedSpecies? get _petBreedPickerSpeciesFilter =>
      _petSpeciesUnconfirmed ? null : _editingPetBreedSpecies;

  /// 详情页「物种与品种」选择器里的 `petType` 文案（`'狗狗' / '猫咪'`），
  /// 与 [_editingPetBreedSpecies] 同源，保证"打勾的物种"和"打勾的那一行"一致。
  String get _editingPetTypeLabel => _editingPetBreedSpecies.label;

  bool get _petUpdateSubmitting => _pageAction.petUpdateSubmitting;

  bool get _deactivationAccepted => _pageState.deactivationAccepted;

  bool get _accountActionInFlight => _pageAction.accountActionInFlight;

  bool get _feedbackSubmitting => _pageAction.feedbackSubmitting;

  UserProfile? get _resolvedInitialUserProfile =>
      ref.read(resolvedUserProfileProvider);

  List<HomePet> get _homePets => widget.homePets ?? ref.read(homePetsProvider);

  PetDemoProfile? get _selectedPet {
    final preferred = ref.read(profileSelectedPetProvider);
    if (preferred != null && _resolvedInitialUserProfile?.petCount != 0) {
      // Keep the nav avatar aligned with the pet shown by the previous tab
      // instead of re-deriving it from the profile pet list.
      return preferred;
    }
    return _profilePets.isEmpty ? null : _profilePets.first;
  }

  int? get _balance => _walletSummary?.balance ?? _pointBalance;

  /// 摘要卡上的档位名 / 状态行是否可以按**服务端档位**渲染。
  ///
  /// 口径 = 「会员中心数据是否已回来」（`center != null`），**不是**「当前是不是
  /// 免费档」：只有数据没回来时才是占位 `--`，避免首帧把尚未加载的档位显示成免费档
  /// （会员卡刷新闪烁那条口径不变）。
  ///
  /// 2026-10-13 修复用户报「开通白银铲屎官后卡片上不显示档位名与有效期」：这里此前
  /// 挂在「当前档位是免费档」上，于是任何**已开通**的账号（gold/platinum/diamond/black）
  /// 恒为 false，卡上档位名与有效期一起退化成 `--`（徽章与进度轴仍按真实档位渲染，
  /// 所以只有这两行文字缺失）。
  bool get _membershipLoaded => _membershipCenter != null;

  ProfileMembershipPurchaseFlowData? get _membershipPurchaseData =>
      ref.read(profileMembershipPurchaseStateProvider);

  _MembershipOverlay? get _membershipOverlay =>
      _membershipPurchaseFlowActive ? _membershipPurchaseData?.overlay : null;

  _MembershipPurchase? get _pendingMembershipPurchase =>
      _membershipPurchaseFlowActive
      ? _membershipPurchaseData?.pendingPurchase
      : null;

  _MembershipPurchase? get _completedMembershipPurchase =>
      _membershipPurchaseFlowActive
      ? _membershipPurchaseData?.completedPurchase
      : null;

  _MembershipPurchase? get _pendingPaymentPurchase =>
      _membershipPurchaseFlowActive
      ? _membershipPurchaseData?.pendingPaymentPurchase
      : null;

  bool get _membershipPurchaseSubmitting =>
      _membershipPurchaseFlowActive &&
      (_membershipPurchaseData?.submitting ?? false);

  bool get _membershipPendingChecking =>
      _membershipPurchaseFlowActive &&
      (_membershipPurchaseData?.pendingChecking ?? false);

  /// 待确认轮询是否已跑满上限：页面据此从「支付结果确认中」切到「未等到支付结果」。
  bool get _membershipPendingTimedOut =>
      _membershipPurchaseFlowActive &&
      (_membershipPurchaseData?.pendingTimedOut ?? false);

  ProfileMembershipData? get _profileMembershipData =>
      ref.read(profileMembershipStateProvider);

  OrdersMembershipCenter? get _membershipCenter =>
      _profileMembershipData?.center;

  _MembershipEntitlement? get _membershipState {
    final data = _profileMembershipData;
    final center = data?.center;
    if (center == null) return null;
    return _membershipEntitlementFrom(center, data?.schedule);
  }

  ProfileWalletData? get _profileData => ref.read(profileDataStateProvider);

  OrdersWalletSummary? get _walletSummary => _profileData?.walletSummary;

  ProfileSnapshot? get _providerProfileSnapshot =>
      ref.read(profileSnapshotStateProvider);

  UserProfile? get _snapshotUserProfile =>
      _providerProfileSnapshot?.userProfile;

  OrdersMembershipCenter? get _snapshotMembershipCenter =>
      _providerProfileSnapshot?.membershipCenter;

  OrdersMembershipSchedule? get _snapshotMembershipSchedule =>
      _providerProfileSnapshot?.membershipSchedule;

  void _updateUserProfileSnapshot(UserProfile profile) {
    final notifier = _providerContainer?.read(
      profileSnapshotStateProvider.notifier,
    );
    if (notifier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && notifier.isActive) {
          notifier.updateUserProfile(profile);
        }
      });
    }
  }

  void _updateWalletSnapshot(OrdersWalletSummary summary) {
    final notifier = _providerContainer?.read(
      profileSnapshotStateProvider.notifier,
    );
    if (notifier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && notifier.isActive) {
          notifier.updateWalletSummary(summary);
        }
      });
    }
  }

  void _updateMembershipSnapshot({
    required OrdersMembershipCenter center,
    OrdersMembershipSchedule? schedule,
  }) {
    final notifier = _providerContainer?.read(
      profileSnapshotStateProvider.notifier,
    );
    if (notifier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && notifier.isActive) {
          notifier.updateMembership(center: center, schedule: schedule);
        }
      });
    }
  }

  /// 主 Tab 外壳内嵌时需要保持页面存活（切走再切回不重建）。
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // 注册生命周期监听：回前台时静默刷新会员状态，见 didChangeAppLifecycleState。
    WidgetsBinding.instance.addObserver(this);
    _entry = ProfilePageEntry(
      homePets: _homePets,
      openMembership: widget.openMembership,
      openOrders: widget.openOrders,
      openOrderNo: widget.openOrderNo,
      openPets: widget.openPets,
      openPetDetail: widget.openPetDetail,
      openTopup: widget.openTopup,
      openLedger: widget.openLedger,
      openHelp: widget.openHelp,
    );
    final pendingLegalDocument = ref.read(profileInitialLegalDocumentProvider);
    // 显式入口优先：调用方明说要开哪个表面（`openPets` 等）时，一次性文档不参与
    // 首屏判定，直接当它不存在（surface 的同一口径见
    // `profile_page_controller_notifier.dart` 的 switch）。
    _initialLegalDocument = _entry.hasExplicitEntry
        ? null
        : pendingLegalDocument;
    if (pendingLegalDocument != null) {
      // 一次性文档：**读走就要清掉**。
      //
      // `profileInitialLegalDocumentProvider` 只在不带参数打开 `/profile` 的那一瞬间
      // 有用（首屏隐私弹窗、登录页的「用户协议 · 隐私政策」链接会先把文档写进去，
      // 再由本方法读出来决定首屏 surface）。它**不是页面状态**，不能留到下一位读者
      // 手里——否则之后任何一次打开本页（首页宠物卡 → 切换宠物弹窗 → 左上角
      // 「我的宠物」，走 `openPets: true`）都会被这条残留值抢先判成隐私协议 / 用户
      // 协议页（用户口径 2026-10-27：「为什么在切换宠物的弹窗，点击左上角的我的宠物，
      // 进入的是隐私协议页面」）。
      //
      // 取帧后再清、不能在本方法里同步写：`initState` 仍在 build 阶段，此时改 provider
      // 会触发 Riverpod 的「Tried to modify a provider while the widget tree was
      // building」。容器在页面销毁后依然可用，因此不需要 `mounted` 兜底——用户若在
      // 这一帧内就退掉本页，残留同样要被清掉。
      final container = ProviderScope.containerOf(context, listen: false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        container.read(profileInitialLegalDocumentProvider.notifier).set(null);
      });
    }
    _ordersScrollController.addListener(_maybeLoadMoreOrders);
    final bridge = widget.tabShellBridge;
    if (bridge != null) {
      bridge.attach(
        scrollToTop: () {
          if (!mounted) return;
          unawaited(
            _scrollController.animateTo(
              0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : PetMotion.normal,
              curve: Curves.easeOutCubic,
            ),
          );
        },
        handleBack: _handleEmbeddedBack,
        routePopAllowed: _pageRoutePopAllowed,
      );
      // 打开任意二级功能面（我的订单、收货地址、设置等）时让主 Tab 导航让位，
      // 与独立路由模式下 `offstage: !isMain` 的隐藏行为保持一致；回到主表面才恢复。
      // 会员购买浮层只会在会员等非主表面上拉起，因此单靠 surface 即可判定。
      ref.listenManual<ProfilePageState>(
        profilePageStateProvider(_entry),
        (previous, next) =>
            bridge.setOverlayOpen(next.surface != ProfilePageSurface.main),
        fireImmediately: true,
      );
    }
    if (_resolvedInitialUserProfile != null) {
      _accountProfileLoadScheduled = true;
    }
    if (widget.openPetDetail) _prepareSelectedPetDetail();
  }

  /// 我的页作为主 Tab 内嵌时，系统返回先关闭会员购买浮层/品种选择器、退回二级面，
  /// 回到主表面后才允许切回毛球小屋或 pop 路由。
  bool _pageRoutePopAllowed() {
    final state = ref.read(profilePageStateProvider(_entry));
    final isMain = state.surface == _ProfileSurface.main;
    return _membershipOverlay == null && !_petBreedPickerOpen && isMain;
  }

  void _handleEmbeddedBack() {
    if (_petBreedPickerOpen) {
      _closePetBreedPicker();
      return;
    }
    if (_membershipOverlay != null) {
      _closeMembershipOverlay();
      return;
    }
    if (_surface != _ProfileSurface.main) {
      _back();
    }
  }

  void _upsertPreviewPet({
    required String name,
    required String breed,
    required PetSex sex,
  }) {
    _pageController.upsertPreviewPet(name: name, breed: breed, sex: sex);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _providerContainer = ref.container;
    final accountRepository = ref.read(authRepositoryProvider)!;
    _accountRepository = accountRepository;
    final cachedUserProfile = _snapshotUserProfile;
    if (_userProfile == null && cachedUserProfile != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _userProfile != null) return;
        final current = _snapshotUserProfile;
        if (current != null) _applyUserProfile(current);
      });
    } else if (_resolvedInitialUserProfile case final initialProfile?
        when cachedUserProfile == null) {
      _updateUserProfileSnapshot(initialProfile);
    }
    if (_initialLegalDocument != null) {
      _accountProfileLoadScheduled = true;
    } else if (!_accountProfileLoadScheduled) {
      _accountProfileLoadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _accountProfileLoad = _loadAccountProfile(accountRepository);
      });
    }
    final homeRepository = ref.read(homeRepositoryProvider);
    final homeMessages = ref.read(homeMessagesProvider);
    _petRepository = homeRepository;
    _homeMessages = homeMessages;
    // 宠物列表跟随首页集合（唯一真源）：本页常驻，宠物在别处新增后旧快照不会自己更新。
    _attachHomePetsSync();
    final homePets = _homePets;
    final shouldLoadProfilePets =
        ref.read(profilePetsProvider) == null &&
        (homePets.isEmpty && _resolvedInitialUserProfile?.petCount != 0);
    if (_initialLegalDocument == null &&
        shouldLoadProfilePets &&
        _petRepository != null &&
        !_petListLoadScheduled) {
      _petListLoadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadProfilePets(_petRepository!));
      });
    }
    _ordersRepository =
        ref.read(ordersRepositoryProvider) ??
        PreviewOrdersRepository(language: ref.read(appLanguageProvider));
    _ordersMessages =
        ref.read(ordersMessagesProvider) ??
        const OrdersMessageCatalog.chinese();
    final openOrderNo = widget.openOrderNo?.trim() ?? '';
    if (openOrderNo.isNotEmpty && !_openOrderDetailLoadScheduled) {
      _openOrderDetailLoadScheduled = true;
      _orderDetailLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadOpenOrderDetail(openOrderNo));
      });
    }
    // openMembership 直达（首页毛球数量/爱心档案升级等入口）：会员数据可能
    // 尚未就绪（缓存 post-frame seed 或网络加载完成才写入 membershipState），
    // 用监听 + 首帧兜底把选中档位定位到当前生效档位一次。
    if (widget.openMembership && !_membershipEntryPlanSyncAttached) {
      _membershipEntryPlanSyncAttached = true;
      ref.listenManual<ProfileMembershipData>(profileMembershipStateProvider, (
        previous,
        next,
      ) {
        if (identical(previous, next)) return;
        _syncEntryMembershipPlan();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncEntryMembershipPlan();
      });
    }
    if (widget.tabShellBridge != null && !_membershipTabListenerAttached) {
      _membershipTabListenerAttached = true;
      // 内嵌主 Tab 外壳：每次切回「我的」都静默刷新会员状态，运营后台直开、
      // 其他设备购买等外部变更无需先进入铲屎官中心即可反映到会员卡片上
      // （进入铲屎官中心本身也会强制刷新一次）。同一次切回顺带检查宠物头像
      // 签名是否临近过期——头像过期后展示侧不会自行重试，只能换一份新签名。
      ref.listenManual<int>(selectedTabProvider, (previous, next) {
        if (!mounted || next != MainTabIndex.profile) return;
        unawaited(_ensureMembershipLoaded(refresh: true, showErrors: false));
        _renewPetAvatarsIfStale();
      });
    }
    final cachedMembershipCenter = _snapshotMembershipCenter;
    final hasCachedMembership =
        _membershipState == null && cachedMembershipCenter != null;
    if (_membershipState == null && cachedMembershipCenter != null) {
      final container = _providerContainer;
      final center = cachedMembershipCenter;
      final schedule = _snapshotMembershipSchedule;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && container != null) {
          container
              .read(profileMembershipStateProvider.notifier)
              .update(center: center, schedule: schedule);
        }
      });
    }
    if (_initialLegalDocument == null && !_profileDataLoadScheduled) {
      _profileDataLoadScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadProfileData());
      });
    }
    if (_initialLegalDocument == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // 独立路由每次进入「我的」都拉取最新会员状态（含后台直开等外部变更）；
        // 内嵌主 Tab 首次进入同样拉取，之后由 Tab 激活与回前台监听兜底刷新。
        unawaited(
          _ensureMembershipLoaded(
            refresh: widget.tabShellBridge == null || hasCachedMembership,
          ),
        );
      });
    }
    if (widget.openOrders || _surface == _ProfileSurface.orders) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_loadOrders());
      });
    }
    // 进入「我的」时的一次性续签检查：独立路由/内嵌首次进入都可能拿到一份
    // 签名已临近过期的宠物清单（见 [_renewPetAvatarsIfStale]）。带一次性守卫，
    // 避免 `didChangeDependencies` 因键盘/主题/字体缩放等重入时重复排帧。
    if (!_petAvatarRenewalEntryChecked) {
      _petAvatarRenewalEntryChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _renewPetAvatarsIfStale();
      });
    }
    // 首屏图片预取：一次即可，且解码尺寸必须与展示侧 `cacheWidth` 一致——
    // 裸 `AssetImage` 解出来的缓存条目展示侧永远读不到（此前宠物立绘循环、
    // `newUserNavPets`、`profile-about-samoyed.png` 全是裸 key）。
    // 代价最大的是 `pet-golden-shaded.png`：2048²，单张解码 16MB，而本页
    // 只画 52dp 的宠物头像行（`ProfilePetEntryItem` → 51×2=104）。
    if (!_imagesPrecached) {
      _imagesPrecached = true;
      for (final pet in _profilePets) {
        unawaited(
          precacheImage(
            ResizeImage.resizeIfNeeded(
              _profilePetAvatarDecodeWidth,
              null,
              AssetImage(profilePortraitFor(pet)),
            ),
            context,
          ),
        );
      }
      // 「未有选中宠物」时底部导航的占位头像（108），与 PetBottomNav 同口径。
      unawaited(
        precacheImage(
          ResizeImage.resizeIfNeeded(
            108,
            null,
            const AssetImage(PetAssets.newUserNavPets),
          ),
          context,
        ),
      );
      // 宠物头像同样只画到 52dp 档（`ProfilePetEntryItem`），与上面同口径。
      unawaited(
        precacheImage(
          ResizeImage.resizeIfNeeded(
            _profilePetAvatarDecodeWidth,
            null,
            const AssetImage(_profileSamoyedPortrait),
          ),
          context,
        ),
      );
    }
    final navPet = _selectedPet;
    if (navPet != null) unawaited(_precacheNavAvatar(navPet));
    // 主 Tab 外壳内嵌时由外壳负责当前 Tab，避免与 PageView 竞争；
    // 独立路由且本页是「我的」整页（主表面）时，进入后才把主 Tab 选中态置为 3，
    // 保持「我的 Tab 3」的原有行为。直接打开的二级功能根页（增购毛球/我的订单/
    // 会员中心等）是盖在主 Tab 外壳上的整页路由，展示期间不得移动外壳的 Tab：
    // 否则外壳在页面展示期间被切到「我的」，返回时靠 _restoreSourceTabBeforePop
    // 边 pop 边复位——切 Tab 动画与路由退出动画并发会让「我的」一闪而过，快速
    // 往返多次还可能因动画排队/覆盖使复位被跳过，最终停在「我的」。
    if (widget.tabShellBridge == null &&
        ref.read(profilePageStateProvider(_entry)).surface ==
            _ProfileSurface.main) {
      if (_navEntryScheduled) return;
      _navEntryScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedTabProvider.notifier).select(MainTabIndex.profile);
        }
      });
    }
  }

  /// 本页是否正展示给用户：内嵌模式看主 Tab 选中，独立路由看是否位于栈顶。
  bool get _profilePageVisible {
    if (widget.tabShellBridge != null) {
      return ref.read(selectedTabProvider) == MainTabIndex.profile;
    }
    return ModalRoute.of(context)?.isCurrent ?? false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    // 从支付页切回 App：渠道回调的等待窗口从回到前台才开始计时，停留支付页的时间不计。
    _purchaseController.onAppResumed(
      onAbandoned: () {
        // 立即释放防重入（_settleOrderPaymentFlow 的复位是幂等兜底），用户不需要
        // 等异步列表刷新完成就能再次点击拉起支付。
        _showToast(_messages.paymentResultTimeoutToast);
        unawaited(_settleOrderPaymentFlow());
      },
    );
    if (!_profilePageVisible) return;
    // 从后台回前台时会员状态可能已被外部变更（如运营在后台直接开通会员），
    // 静默刷新会员中心与排期，会员卡片无需进入铲屎官中心即可更新。
    unawaited(_ensureMembershipLoaded(refresh: true, showErrors: false));
    // 长时间后台最可能跨过头像签名有效期（2 小时）：回前台时顺带检查一次。
    _renewPetAvatarsIfStale();
  }

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    // 会话号、回到前台的等待窗口与待确认轮询计时都由编排器持有，随本页销毁复位。
    // 埋点：销毁时支付仍在进行中（用户离开本页）记一次 `abandoned{user_exit}`；
    // 已收尾的尝试 submitting=false，不会误记。
    _providerContainer
        ?.read(servicePurchaseControllerProvider.notifier)
        .abandonUserExit();
    _providerContainer
        ?.read(servicePurchaseControllerProvider.notifier)
        .reset();
    _providerContainer
        ?.read(profileMembershipPurchaseStateProvider.notifier)
        .cancelPendingTimer();
    _ordersScrollController
      ..removeListener(_maybeLoadMoreOrders)
      ..dispose();
    _providerContainer
        ?.read(profilePageActionStateProvider.notifier)
        .cancelAll();
    _scrollController.dispose();
    _memberPlansController.dispose();
    _feedbackController.dispose();
    _contactController.dispose();
    _petDetailNameController.dispose();
    _feedbackFocusNode.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadProfileData() async {
    final notifier = ref.read(profileDataStateProvider.notifier);
    await Future.wait<void>([
      _loadWalletSummary(notifier),
      if (kShowTaskCenterEntry) _loadTaskCenter(notifier),
    ]);
  }

  Future<void> _loadWalletSummary(
    ProfileDataControllerNotifier notifier,
  ) async {
    final result = await notifier.loadWallet();
    if (!mounted || result == null) return;
    switch (result) {
      case OrdersSucceeded<OrdersWalletSummary>(:final value):
        _updateWalletSnapshot(value);
        ref
            .read(profileTransactionsStateProvider.notifier)
            .updatePeriodSummary(value);
      case OrdersFailed<OrdersWalletSummary>(:final failure):
        // 会话失效不弹 toast（与主页同口径）：登录态问题由全局失效弹窗兜底；
        // 从「我的」退出登录时底层外壳仍在收尾，这些刷新拿到的 401 更不该弹
        // 「登录已失效」（toast 走根 Overlay，会挂到退出后的登录/注册主页上）。
        if (failure.kind != OrdersFailureKind.cancelled &&
            failure.kind != OrdersFailureKind.unauthenticated) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
    }
  }

  Future<void> _loadTaskCenter(ProfileDataControllerNotifier notifier) async {
    final result = await notifier.loadTaskCenter();
    if (!mounted || result == null) return;
    switch (result) {
      case OrdersSucceeded<OrdersTaskCenter>():
        break;
      case OrdersFailed<OrdersTaskCenter>(:final failure):
        if (failure.kind != OrdersFailureKind.cancelled &&
            failure.kind != OrdersFailureKind.unauthenticated) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
    }
  }

  Future<void> _ensureMembershipLoaded({
    bool refresh = false,
    bool showErrors = true,
  }) async {
    final notifier = ref.read(profileMembershipStateProvider.notifier);
    final results = await notifier.load(refresh: refresh);
    if (!mounted || results.$1 == null) return;
    final centerResult = results.$1!;
    final scheduleResult = results.$2;
    switch (centerResult) {
      case OrdersSucceeded<OrdersMembershipCenter>(value: final center):
        // iOS 白名单账号的套餐价格以 StoreKit 展示价为准，预拉当前目录的全部商品
        // （其他账号不展示内购入口，也就不必拉商品）。
        if (isAppleExclusiveAccount(applePayEnabled: center.applePayEnabled)) {
          final ids = center.plans
              .map((plan) => plan.appleProductId)
              .whereType<String>()
              .toList(growable: false);
          if (ids.isNotEmpty) {
            await ref.read(iapProductsProvider.notifier).ensure(ids);
          }
        }
        switch (scheduleResult) {
          case OrdersSucceeded<OrdersMembershipSchedule>(value: final schedule):
            _updateMembershipSnapshot(center: center, schedule: schedule);
          case OrdersFailed<OrdersMembershipSchedule>(:final failure):
            if (failure.kind != OrdersFailureKind.cancelled &&
                failure.kind != OrdersFailureKind.unauthenticated &&
                showErrors) {
              _showToast(_ordersMessages.presentFailure(failure));
            }
            _updateMembershipSnapshot(center: center);
          case null:
            break;
        }
      case OrdersFailed<OrdersMembershipCenter>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled ||
            failure.kind == OrdersFailureKind.unauthenticated) {
          return;
        }
        if (showErrors) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
    }
  }

  Future<void> _loadOrders({bool loadMore = false}) async {
    final notifier = ref.read(profileOrdersStateProvider.notifier);
    await notifier.loadOrders(loadMore: loadMore);
  }

  /// 外部入口直达订单详情：按订单号拉取单个订单，不依赖列表当前筛选/分页。
  Future<void> _loadOpenOrderDetail(String orderNo) async {
    final result = await ref
        .read(profileOrdersStateProvider.notifier)
        .loadOrder(orderNo);
    if (!mounted) return;
    final error = switch (result) {
      OrdersFailed<OrdersUserOrder>(:final failure) =>
        failure.kind == OrdersFailureKind.cancelled
            ? null
            : _ordersMessages.presentFailure(failure),
      _ => null,
    };
    setState(() {
      _orderDetailLoading = false;
      _orderDetailError = error;
    });
  }

  /// 取消一笔待支付订单：确认后调用服务端，成功后刷新列表/详情并提示。
  Future<void> _cancelOrder(OrdersUserOrder order) async {
    if (_cancelingOrderNos.contains(order.orderNo)) return;
    // 2026-11-10 用户口径（逐字）：「取消这笔订单的弹窗卡片复用跟点击申请注销的
    // 一样的，然后文案和按钮适配一下卡片，要在合适的位置」——原来这里是通用暖风
    // 确认弹窗（图标 + 两枚按钮）；改用「申请注销」那张猫狗趴白色告示牌插画弹窗，
    // 版式 / 牌面矩形 / 两枚等宽按钮与注销弹窗完全同一份实现
    // （见 `OrderCancelConfirmDialog`），文案仍是订单目录里的现成三条。
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => OrderCancelConfirmDialog(
            key: ValueKey('profile-order-cancel-dialog-${order.orderNo}'),
            title: _messages.cancelOrderConfirmTitle,
            message: _messages.cancelOrderConfirmCopy,
            cancelLabel: _messages.cancelLabel,
            confirmLabel: _messages.cancelOrderLabel,
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _cancelingOrderNos.add(order.orderNo));
    final result = await ref
        .read(profileOrdersStateProvider.notifier)
        .cancelOrder(order.orderNo);
    if (!mounted) return;
    setState(() => _cancelingOrderNos.remove(order.orderNo));
    switch (result) {
      case OrdersSucceeded<OrdersUserOrder>():
        _showToast(_messages.cancelOrderSuccess);
      case OrdersFailed<OrdersUserOrder>(:final failure):
        if (failure.kind == OrdersFailureKind.cancelled) return;
        _showToast(_ordersMessages.presentFailure(failure));
        // 状态冲突通常意味着渠道已支付/订单已被处理：刷新列表让用户看到真实状态。
        if (failure.kind == OrdersFailureKind.conflict) {
          unawaited(_loadOrders());
        }
      case null:
        _showToast(_messages.cancelOrderFailed);
    }
  }

  void _maybeLoadMoreOrders() {
    if (!_ordersScrollController.hasClients) return;
    final position = _ordersScrollController.position;
    final data = ref.read(profileOrdersStateProvider);
    if (position.pixels >= position.maxScrollExtent - 120 &&
        data.hasMore &&
        !data.loadingMore &&
        !data.loading) {
      unawaited(_loadOrders(loadMore: true));
    }
  }

  void _changeOrderFilter(String value) {
    final notifier = ref.read(profileOrdersStateProvider.notifier);
    if (!notifier.changeFilter(value)) return;
    if (_ordersScrollController.hasClients) {
      _ordersScrollController.jumpTo(0);
    }
    unawaited(_loadOrders());
  }

  /// 「我的订单」去支付：先请求续付接口为原订单重新生成渠道参数，可支付时拉起微信/支付宝，
  /// 随后轮询列表确认支付结果；已支付或已过期不拉起支付，直接提示并按新状态刷新列表。
  /// 只对待支付（未过期）订单可调用，支付渠道沿用订单创建时选择的渠道。
  ///
  /// 防重入语义：同一订单从「续付请求 → 拉起支付 → 结果轮询结束」期间重复点击会给出
  /// 提示而不是静默忽略；用户在上一笔已进入结果轮询后点击**其他**待支付订单时允许发起
  /// 新支付（先停掉旧轮询，旧订单结果由后续列表刷新呈现），避免一笔在途轮询长时间
  /// 阻塞其他订单的支付入口。Android 微信桥对同时在途的支付只保留一个 pending 结果，
  /// 重复发起同一笔会得到 PAYMENT_IN_PROGRESS，因此同单并发仍必须拦截。
  Future<void> _payPendingOrder(OrdersUserOrder order) async {
    if (!order.isPendingPayment) return;
    // 只有「iOS 白名单账号（Apple 模式）」才拦虚拟商品的钱包续付；护理预约属于
    // 线下服务，仍允许微信/支付宝。Android 与其他平台、以及 iOS 非白名单账号
    // 都能继续支付自己那笔微信/支付宝待支付订单。
    if (!_membershipWalletAllowed &&
        order.category != OrdersUserOrderCategory.care) {
      _showToast(_messages.completeSubscriptionInAppStore);
      return;
    }
    if (_orderPaySubmitting) {
      final polling = _orderPayPollOrderNo;
      if (polling != null && polling != order.orderNo) {
        // 上一笔支付已进入结果确认轮询：用户转向其他订单时允许新支付，
        // 旧轮询停止（其最终结果仍会在新支付收尾的列表刷新中呈现）。
        _stopOrderPaymentPolling();
      } else {
        // 上一笔支付仍在等待渠道回调或确认轮询中（含回到前台后的 10 秒等待窗口）：
        // 同单重复发起会被 Android 桥判为 PAYMENT_IN_PROGRESS，这里提示后拦截。
        _showToast(_messages.paymentInProgressToast);
        return;
      }
    }
    if (order.paymentMethod != OrdersPaymentMethod.wechat &&
        order.paymentMethod != OrdersPaymentMethod.alipay) {
      _showToast(_messages.orderOnlinePaymentUnsupportedToast);
      return;
    }
    final repository = ref.read(ordersRepositoryProvider) ?? _ordersRepository;
    _purchaseController.beginAttempt(flow: ServicePurchaseFlow.orderResume);
    final session = _purchaseController.session;
    final result = await repository.resumeOrderPayment(
      orderNo: order.orderNo,
      paymentMethod: order.paymentMethod,
    );
    // 等待期间用户不可能再发起新支付（防重入已锁），会话号检查是防御性保护：
    // 被放弃/取代的旧流程异步返回后不得再触碰状态。
    if (!mounted || !_purchaseController.isCurrentSession(session)) return;
    switch (result) {
      case OrdersSucceeded<OrdersResumePaymentResult>(:final value):
        switch (value.resultCode) {
          case OrdersResumePaymentResultCode.pending:
            final payment = value.payment;
            if (payment == null || !payment.isLaunchable) {
              _showToast(_messages.paymentParamsFailedToast);
              unawaited(_settleOrderPaymentFlow());
            } else {
              unawaited(_launchOrderResumePayment(order, payment, session));
            }
          case OrdersResumePaymentResultCode.confirmed:
            _showToast(_messages.orderAlreadyPaidToast);
            unawaited(_settleOrderPaymentFlow());
          case OrdersResumePaymentResultCode.expired:
            _showToast(_messages.orderExpiredToast);
            unawaited(_settleOrderPaymentFlow());
          case OrdersResumePaymentResultCode.unknown:
            _showToast(
              _ordersMessages.presentFailure(
                const OrdersFailure(kind: OrdersFailureKind.contract),
              ),
            );
            unawaited(_settleOrderPaymentFlow());
        }
      case OrdersFailed<OrdersResumePaymentResult>(:final failure):
        // 取消也走统一收尾释放防重入标记，避免请求被取消后入口卡死。
        if (failure.kind != OrdersFailureKind.cancelled) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
        unawaited(_settleOrderPaymentFlow());
    }
  }

  /// 拉起续付支付：渠道请求组装、网关调用与「回到前台的 10 秒等待窗口」全部由
  /// [ServicePurchaseControllerNotifier.payWithChannel] 承担，本页只按返回的结果
  /// 分类决定后续 UI 与轮询；与会员/毛球购买流程共用同一实现。
  ///
  /// 渠道回调等待期间不设 Dart 固定超时：用户停留在微信/支付宝支付页的时间不计入，
  /// 从 App 回到前台（resumed）才开始 10 秒等待窗口（见 [didChangeAppLifecycleState]）；
  /// 窗口内回调到达正常收尾，窗口到期未到则提示“可再次点击”并释放入口。session 是
  /// 发起时的会话号，迟到/被放弃的回调回来后若会话已变更则只静默刷新，不做任何 UI。
  Future<void> _launchOrderResumePayment(
    OrdersUserOrder order,
    OrdersPaymentLaunch payment,
    int session,
  ) async {
    // 防御性保护：取号（resumeOrderPayment 之前）与拉起之间的异步间隙里，流程可能
    // 已被用户放弃或被新支付取代。
    if (!_purchaseController.isCurrentSession(session)) return;
    final outcome = await _purchaseController.payWithChannel(
      launch: payment,
      orderId: order.orderId,
      flow: ServicePurchaseFlow.orderResume,
      // 订单续付是唯一启用「回到前台才开始计时」等待窗口的流程。
      armGraceWindow: true,
    );
    // 会话已失效：直接退出，不做任何 UI 收尾（编排器内已校验过一次同样是这里）。
    if (!mounted || outcome.status == ServicePurchaseLaunchStatus.stale) return;
    if (outcome.status == ServicePurchaseLaunchStatus.gatewayMissing) {
      _showToast(_messages.devicePaymentUnsupportedToast);
      unawaited(_settleOrderPaymentFlow());
      return;
    }
    if (outcome.status == ServicePurchaseLaunchStatus.abandoned) {
      // 用户已放弃本次等待（回到前台 10 秒未等到回调）且尚未发起新支付时回调才到达：
      // 不再提示或启动轮询（防重入已由放弃流程释放），只静默刷新列表让新状态呈现。
      await _loadOrders();
      return;
    }
    final payResult = outcome.result!;
    if (payResult.status == PaymentStatus.timeout) {
      // 原生桥兜底超时（回调彻底丢失）才可能走到这里：提示可再次点击并收尾。
      _showToast(_messages.paymentResultTimeoutToast);
      unawaited(_settleOrderPaymentFlow());
      return;
    }
    if (payResult.shouldWaitForOrder ||
        payResult.status == PaymentStatus.success ||
        payResult.status == PaymentStatus.unknown) {
      _startOrderPaymentPolling(order.orderNo);
      return;
    }
    _showToast(
      ServicePurchaseMessages.paymentResult(
        payResult,
        language: ref.read(paymentMessagesProvider).language,
      ),
    );
    unawaited(_settleOrderPaymentFlow());
  }

  /// 支付终态后的统一收尾：退出订单详情页（若正在查看该订单）并刷新列表第一页，
  /// 让列表展示服务端最新状态，同时释放去支付防重入标记。
  ///
  /// 空消息表示静默收尾（调用方在别处已经提示过），编排器会保留当前阶段与上一条提示。
  Future<void> _settleOrderPaymentFlow() =>
      _purchaseController.settle('', _purchaseHost);

  /// 开始支付确认轮询：支付渠道已受理但结果未知时，周期性刷新「我的订单」第一页，
  /// 直到目标订单离开“待支付”或超时（20 次 × 3 秒）。轮询期间不弹层，成功后由
  /// 状态变化分支提示并收尾。计时器、前台门与次数上限由编排器实现。
  void _startOrderPaymentPolling(String orderNo) {
    _purchaseController.startPolling(
      orderNo: orderNo,
      probe: _probeOrderPaymentState,
      host: _purchaseHost,
    );
  }

  /// 探测目标订单的当前状态，读的是本页已加载的「我的订单」台账：
  /// 离开待支付集合、或不在当前筛选结果中（已被移出“待支付”）都按“支付结果已
  /// 确定”结束轮询，避免等待期间切换筛选导致漏判。台账尚未加载时按“继续等待”处理。
  Future<ServicePurchasePollOutcome> _probeOrderPaymentState() async {
    final orderNo = _purchaseState.orderNo;
    if (orderNo == null) return ServicePurchasePollOutcome.notFound;
    await _loadOrders();
    if (!mounted) return ServicePurchasePollOutcome.pending;
    final snapshot = ref.read(profileOrdersStateProvider);
    final loaded = snapshot.orders;
    if (loaded == null) return ServicePurchasePollOutcome.pending;
    OrdersUserOrder? target;
    for (final order in loaded.orders) {
      if (order.orderNo == orderNo) {
        target = order;
        break;
      }
    }
    if (target == null) return ServicePurchasePollOutcome.notFound;
    if (target.isPendingPayment) return ServicePurchasePollOutcome.pending;
    return switch (target.state) {
      OrdersUserOrderPaymentState.paid => ServicePurchasePollOutcome.paid,
      OrdersUserOrderPaymentState.expired => ServicePurchasePollOutcome.expired,
      _ => ServicePurchasePollOutcome.stateChanged,
    };
  }

  void _stopOrderPaymentPolling() => _purchaseController.stopPolling();

  /// 会员中心快照的账号级渠道口径：**只作用于 iOS**——Android 与其他平台固定
  /// 微信 + 支付宝；iOS 且在服务端 `ApplePayPhones` 白名单内（`applePayEnabled`）
  /// 的账号只走 App Store 订阅，名单外 iOS 账号与 Android 同口径。
  ///
  /// 档位是否已上架 App Store 由套餐卡按 `appleProductId` 判定；未上架时按
  /// 「该套餐暂不支持 App Store 支付」拦截（见 `_openMembershipPackage`）。
  bool get _membershipAppleExclusive => isAppleExclusiveAccount(
    applePayEnabled:
        _membershipCenter?.applePayEnabled ??
        _snapshotMembershipCenter?.applePayEnabled ??
        false,
  );

  /// 会员中心 / 我的订单续付是否展示微信与支付宝。
  bool get _membershipWalletAllowed => !_membershipAppleExclusive;

  OrdersMembershipPlan? _membershipPlanFor(String tierId, _BillingCycle cycle) {
    final tier = switch (tierId) {
      'gold' => OrdersMembershipTier.gold,
      'platinum' => OrdersMembershipTier.platinum,
      'diamond' => OrdersMembershipTier.diamond,
      _ => OrdersMembershipTier.premium,
    };
    final period = _periodFromBillingCycle(cycle);
    for (final plan
        in _membershipCenter?.plans ?? const <OrdersMembershipPlan>[]) {
      if (plan.tier == tier && plan.period == period) return plan;
    }
    return null;
  }

  /// 该档位**当前真正在售的周期**（月 → 季 → 年，取第一个有套餐的）。
  ///
  /// 为什么需要它：会员中心页没有周期切换（周期只在「选择套餐」页里选），页态默认停在
  /// **月卡**。若某档位只上架了季卡 / 年卡，`_membershipPlanFor(tier, month)` 恒为
  /// null，旧逻辑会在「立即开通」处直接弹「会员套餐暂不可用，请稍后重试」——用户既买不到
  /// 这个档位、也进不去套餐页换周期（2026-11-23 用户反馈的正是这句）。
  /// 现在先落到该档位真正有货的周期，再进套餐页；一档都买不到才算「不可用」。
  _BillingCycle? _availableCycleFor(String tierId) {
    for (final cycle in const <_BillingCycle>[
      _BillingCycle.month,
      _BillingCycle.quarter,
      _BillingCycle.year,
    ]) {
      if (_membershipPlanFor(tierId, cycle) != null) return cycle;
    }
    return null;
  }

  _MembershipEntitlement? _membershipEntitlementFrom(
    OrdersMembershipCenter center,
    OrdersMembershipSchedule? schedule,
  ) {
    final current = center.current;
    final tierId = _membershipTierId(current.plan.tier);
    if (tierId == null) return null;
    final cycle = _billingCycleFromPeriod(current.plan.period);
    final effectiveAt = current.effectiveAt ?? DateTime.now();
    final expiresAt = current.expiresAt ?? effectiveAt;
    final queue = <_MembershipPurchase>[
      for (final item
          in schedule?.items ?? const <OrdersMembershipScheduleItem>[])
        if (item.isScheduled && _membershipTierId(item.plan.tier) != null)
          _MembershipPurchase(
            planId: _membershipTierId(item.plan.tier)!,
            cycle: _billingCycleFromPeriod(item.plan.period),
            intent: _MembershipPurchaseIntent.next,
            method: _paymentMethodLabel(item.paymentMethod),
            orderedAt: item.paidAt ?? effectiveAt,
            effectiveAt: item.effectiveAt ?? expiresAt,
            expiryAt:
                item.expiresAt ??
                _addMembershipMonths(
                  item.effectiveAt ?? expiresAt,
                  _cycleMonths(_billingCycleFromPeriod(item.plan.period)),
                ),
            queuePosition: 0,
            amountMinor: item.plan.priceMinor,
            orderId: item.orderId,
          ),
    ];
    return _MembershipEntitlement(
      planId: tierId,
      cycle: cycle,
      startedAt: effectiveAt,
      expiryAt: expiresAt,
      latestPayment: _MembershipPurchase(
        planId: tierId,
        cycle: cycle,
        intent: _MembershipPurchaseIntent.open,
        method: _paymentMethodLabel(current.paymentMethod),
        orderedAt: current.paidAt ?? effectiveAt,
        effectiveAt: effectiveAt,
        expiryAt: expiresAt,
        queuePosition: 0,
        amountMinor: current.plan.priceMinor,
        orderId: current.orderId,
      ),
      queue: queue,
    );
  }

  Future<void> _loadProfilePets(HomeRepository repository) async {
    final result = await _pageActionController.loadProfilePets(repository);
    if (!mounted || result == null) return;
    switch (result) {
      case HomeSucceeded(:final value):
        final pets = value.map(_toProfilePet).toList(growable: false);
        final preferredPet = ref.read(profileSelectedPetProvider);
        final navPet =
            preferredPet != null && _resolvedInitialUserProfile?.petCount != 0
            ? preferredPet
            : pets.isEmpty
            ? null
            : pets.first;
        if (navPet != null) await _precacheNavAvatar(navPet);
        if (!mounted) return;
        _pageController.replacePets(homePets: value, profilePets: pets);
      case HomeFailed(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        if (failure.kind == HomeFailureKind.unauthenticated) {
          // The app-level expiration overlay waits for the relogin action.
          return;
        }
        _showToast(_homeMessages.presentFailure(failure));
    }
  }

  /// 「我的」页宠物列表跟随首页宠物集合（唯一真源）同步。
  ///
  /// 用户口径 2026-11-24（逐字）：「我的页面宠物模块，实际有两只宠物，但是这里只显示
  /// 一只，首页切换那里是两只」——本页 `profilePets` 原先只在 State 创建时从
  /// [ProfilePageEntry.homePets] 拷一份**快照**（见 `profile_page_controller_notifier.dart`
  /// 的 `_initialProfilePets`），之后只有「本页建档 / 本页加分享宠物 / 退出分享 / 头像
  /// 签名续签」四条路会重写它。而本页在主 Tab 里是 `wantKeepAlive` 常驻的，于是
  /// 「宠物在别处新增（毛球小屋建档、扫码加分享宠物、另一台设备或服务端直接加数据）
  /// → 首页建档/下拉刷新把 `homePageStateProvider.pets` 换成两只」之后，首页切换器
  /// 已经是两只，本页仍停在一只，直到重启 App 或触发上面四条路之一。
  ///
  /// 这里订阅与切换宠物弹层**同一份**集合（`homePageStateProvider.select((s) => s.pets)`）：
  /// 一变就重算 `profilePets` 与 `homePetsById`（后者决定「我的宠物」每一行能否点进
  /// 详情、详情页拿到的是不是新 [HomePet]），不额外发网络请求。等值判定见
  /// [_homePetsApplied]：首页只是原样刷新时不会让宠物栏白重建一次。
  void _attachHomePetsSync() {
    if (_homePetsSyncAttached) return;
    _homePetsSyncAttached = true;
    ref.listenManual<List<HomePet>>(
      homePageStateProvider.select((state) => state.pets),
      (previous, next) => _applyHomePets(next),
    );
  }

  /// 把首页宠物集合落进本页展示态（见 [_attachHomePetsSync]）。
  void _applyHomePets(List<HomePet> pets) {
    // 空集合 = 首页还没取到（`initialLoading`）或账号已无宠物：前者不能把列表清空；
    // 后者由本页自己的写路径负责（退出分享 → `_loadProfilePets`），这里不抢。
    if (!mounted || pets.isEmpty) return;
    // 调用方显式传了宠物集合（预览 / 用例注入）时以它为准，不被首页数据覆盖。
    if (widget.homePets != null) return;
    // 同上：`profilePetsProvider` 是预览 / 用例的注入口，注入了就不抢。
    if (ref.read(profilePetsProvider) != null) return;
    final profilePets = pets.map(_toProfilePet).toList(growable: false);
    if (_homePetsApplied(pets, profilePets)) return;
    _pageController.replacePets(homePets: pets, profilePets: profilePets);
  }

  /// 首页这批宠物是否**已经**在本页展示态里了（等值短路，避免无谓重建）。
  ///
  /// 两个条件同时成立才算「已应用」：
  /// * `homePetsById` 里就是这批 [HomePet] **实例**——详情页与「这一行能不能点」
  ///   读的都是它，实例换了说明首页给的是新快照，即便展示字段没变也要换一次；
  /// * 由它们推导出来的 [PetDemoProfile] 与当前列表逐项相等——防止本页被
  ///   `upsertPreviewPet` / `applyUpdatedPet` 单独改过之后，实例判定漏掉内容差异。
  bool _homePetsApplied(List<HomePet> pets, List<PetDemoProfile> profilePets) {
    final current = _profilePets;
    if (current.length != profilePets.length ||
        _homePetsById.length != pets.length) {
      return false;
    }
    for (var index = 0; index < pets.length; index += 1) {
      final pet = pets[index];
      if (!identical(_homePetsById[pet.petId], pet)) return false;
      final shown = current[index];
      final next = profilePets[index];
      if (shown.petId != next.petId ||
          shown.name != next.name ||
          shown.meta != next.meta ||
          shown.image != next.image ||
          shown.networkImageUrl != next.networkImageUrl ||
          shown.sex != next.sex ||
          shown.sharedByDisplayName != next.sharedByDisplayName) {
        return false;
      }
    }
    return true;
  }

  /// 头像续签挂点，下传给展示侧（见 [PetAvatarRenewal]）。
  PetAvatarRenewal get _petAvatarRenewal =>
      (token: _petAvatarRenewalToken, onLoadError: _handlePetAvatarLoadError);

  /// 触发器 A：清单已接近/超过服务端签名有效期时，静默重拉一次宠物列表。
  ///
  /// 宠物头像是服务端短期签名地址（实测腾讯云 COS 2 小时）。长会话里签名会过期，
  /// 而「尚未解码缓存过」的头像尺寸（我的页宠物栏 104、宠物详情 184）首次取图就会
  /// 失败并退回默认图；这里在进入「我的」/回前台时抢先换一次新签名。
  void _renewPetAvatarsIfStale() {
    if (!ref
        .read(homePageStateProvider.notifier)
        .petsMediaUrlsStale(maxAge: ProfilePage.petAvatarRenewAfterOverride)) {
      return;
    }
    unawaited(_renewPetAvatars());
  }

  /// 触发器 B：头像取图失败（签名过期 403 / 网络失败）时的续签入口。
  ///
  /// `errorBuilder` 在 build 期执行，这里不能同步写 provider / `setState`，因此排到
  /// 帧后再评估；同一帧内的多个失败由在飞合并与冷却收敛成一条请求。
  void _handlePetAvatarLoadError(Object error) {
    if (appLogEnabled) {
      // 带 errorBuilder 的取图失败在框架侧是静默的，这里补一条 debug-only 诊断，
      // 避免「头像为什么变成默认图」无从定位。
      appLog('PROFILE_PET_AVATAR load failed: $error');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_renewPetAvatars(force: true));
    });
  }

  /// 静默重拉一次宠物列表并把新签名写回各展示侧（A/B 两个触发器共用）。
  ///
  /// 语义边界：在飞合并、失败静默（不 toast、不假装成功）、未登录交给全局会话过期
  /// 弹窗；只换媒体地址、不进入 loading，见 [HomeControllerNotifier.applyPets]。
  Future<void> _renewPetAvatars({bool force = false}) {
    final existing = _petAvatarRenewInFlight;
    if (existing != null) return existing;
    final repository = _petRepository;
    if (repository == null) return Future<void>.value();
    final now = DateTime.now();
    final attemptedAt = _petAvatarRenewAttemptedAt;
    if (attemptedAt != null &&
        now.difference(attemptedAt) < _petAvatarRenewCooldown) {
      return Future<void>.value();
    }
    if (!force &&
        !ref
            .read(homePageStateProvider.notifier)
            .petsMediaUrlsStale(
              now: now,
              maxAge: ProfilePage.petAvatarRenewAfterOverride,
            )) {
      return Future<void>.value();
    }
    _petAvatarRenewAttemptedAt = now;
    late final Future<void> operation;
    operation = _performPetAvatarRenewal(repository).whenComplete(() {
      if (identical(_petAvatarRenewInFlight, operation)) {
        _petAvatarRenewInFlight = null;
      }
    });
    _petAvatarRenewInFlight = operation;
    return operation;
  }

  Future<void> _performPetAvatarRenewal(HomeRepository repository) async {
    final result = await _pageActionController.renewPetList(repository);
    if (!mounted || result == null) return;
    switch (result) {
      case HomeSucceeded(:final value):
        if (value.isEmpty) return;
        _pageController.replacePets(
          homePets: value,
          profilePets: value.map(_toProfilePet).toList(growable: false),
        );
        // 单真源：首页顶部头像、底部导航头像以及设备页/福利页读的都是这里。
        ref.read(homePageStateProvider.notifier).applyPets(value);
        _syncSelectedPetMediaUrl(value);
        // 服务端重签后的 URL 字符串可能完全相同（同一秒内重签）：换代数强制重取。
        setState(() => _petAvatarRenewalToken += 1);
      case HomeFailed(:final failure):
        if (failure.kind == HomeFailureKind.cancelled ||
            failure.kind == HomeFailureKind.unauthenticated) {
          return;
        }
        // 静默：续签失败不打扰用户，下次进入「我的」或下次取图失败再试。
        return;
    }
  }

  /// 把新签名同步给「当前宠物」快照（底部导航头像、设备页/福利页的当前宠物）。
  ///
  /// 只有 `petId` 命中且媒体地址确实变化时才写：宠物身份（petId/name）不变，
  /// 下游按 id 的判定不受影响。
  void _syncSelectedPetMediaUrl(List<HomePet> pets) {
    final selected = ref.read(profileSelectedPetProvider);
    final petId = selected?.petId;
    if (selected == null || petId == null || petId.isEmpty) return;
    HomePet? match;
    for (final pet in pets) {
      if (pet.petId == petId) {
        match = pet;
        break;
      }
    }
    if (match == null) return;
    final url = match.avatarUrl?.trim();
    final next = url == null || url.isEmpty ? null : url;
    if (next == selected.networkImageUrl) return;
    ref.read(profileSelectedPetProvider.notifier).set(_toProfilePet(match));
  }

  PetDemoProfile _toProfilePet(HomePet pet) {
    final breed = pet.breed?.trim();
    final age = pet.ageYears == null
        ? _messages.ageUnknownLabel
        : _messages.ageYearsLabel(pet.ageYears!);
    final fallbackImage = pet.species == HomePetSpecies.cat
        ? PetAssets.petCat
        : PetAssets.petSamoyed;
    final avatarUrl = pet.avatarUrl?.trim();
    return PetDemoProfile(
      petId: pet.petId,
      name: pet.name,
      meta:
          '${breed == null || breed.isEmpty ? _profileSpeciesName(pet.species) : breed} · $age',
      image: fallbackImage,
      networkImageUrl: avatarUrl == null || avatarUrl.isEmpty
          ? null
          : avatarUrl,
      companionDays: 0,
      weight: 0,
      waterCount: 0,
      waterTotal: '0 ml',
      mealCount: 0,
      mealTotal: '0 g',
      activityMinutes: 0,
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  String _profileSpeciesName(HomePetSpecies species) => switch (species) {
    HomePetSpecies.dog => _messages.speciesDogLabel,
    HomePetSpecies.cat => _messages.speciesCatLabel,
    HomePetSpecies.unknown => _messages.speciesPetLabel,
  };

  void _openPetDetail(PetDemoProfile profilePet) {
    final petId = profilePet.petId;
    if (petId == null) return;
    final pet = _homePetsById[petId];
    if (pet == null) return;
    _open(_ProfileSurface.petDetail, () {
      _preparePetDetail(pet, profilePet: profilePet);
    });
  }

  void _prepareSelectedPetDetail() {
    final preferredId = ref.read(profileSelectedPetProvider)?.petId;
    HomePet? pet;
    if (preferredId != null) {
      pet = _homePetsById[preferredId];
    }
    if (pet == null && _homePetsById.isNotEmpty) {
      pet = _homePetsById.values.first;
    }
    if (pet == null) return;
    _petDetailNameController.text = pet.name;
  }

  void _preparePetDetail(HomePet pet, {PetDemoProfile? profilePet}) {
    final breed = pet.breed?.trim();
    _petDetailNameController.text = pet.name;
    _petBreedPickerOpen = false;
    _pageController.preparePetDetail(
      pet: pet,
      sex: pet.sex.isKnown ? pet.sex : null,
      birthMonth: pet.birthDate == null
          ? null
          : PetBirthMonth.fromDateTime(pet.birthDate!),
      breed: breed == null || breed.isEmpty
          ? (profilePet == null ? null : _breedFromPetRow(profilePet))
          : breed,
      species: pet.species == HomePetSpecies.unknown ? null : pet.species,
      // 体重自 2026-10-27 起在服务端档案里（`pet.weight_kg` → `HomePet.weightKg`），
      // 进入详情面直接用快照值，不再异步读本机、也不会先闪一下「未填写」。
      weightKg: pet.weightKg,
    );
    _pageActionController.setPetUpdateSubmitting(false);
  }

  /// 打开「品种」整页选择器（共用的 [PetBreedPickerPage]：与建档页同一个页面、
  /// 同一份品种目录、同一套「物种 + 品种」回调，但**列表收窄到当前宠物物种**，
  /// 因为服务端不允许跨物种修改）。看护人（分享宠物）不可改。
  void _openPetBreedPicker() {
    if (_editingHomePet == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _petBreedPickerOpen = true);
  }

  void _closePetBreedPicker() {
    if (!_petBreedPickerOpen) return;
    setState(() => _petBreedPickerOpen = false);
  }

  /// 选择器回调：[species] 与 [breed] 一起写入（目录里每一行都带物种）。
  ///
  /// 已确权宠物的列表已被 `_petBreedPickerSpeciesFilter` 收窄，因此这里的 [species]
  /// 必定等于当前宠物物种 —— 服务端"不允许跨物种修改"这条约束在 UI 层就不会被触发。
  /// **未确权宠物**（核对单 §三.1）的列表是两个物种全量，这里的 [species] 就是用户这一次
  /// 选定的物种，与品种一起在保存时下发，构成一次「确权」。
  /// 物种仍然照收照发（不写死用当前值）：回传值与选择器打勾、保存请求共用同一个来源，
  /// 三处一旦分叉就会出现"看到的物种"和"发出去的物种"不一致。
  void _onPetBreedSelected(PetBreedSpecies species, String breed) {
    _pageController.setEditingPetIdentity(
      species: switch (species) {
        PetBreedSpecies.dog => HomePetSpecies.dog,
        PetBreedSpecies.cat => HomePetSpecies.cat,
      },
      breed: breed,
    );
    _closePetBreedPicker();
  }

  String? _breedFromPetRow(PetDemoProfile pet) {
    final first = pet.meta.split('·').first.trim();
    if (first.isEmpty) return null;
    // 物种兜底名是**值**：中文 meta 给中文名、英文 meta 给英文名，两种都要识别，
    // 否则英文界面下会把「Dog」当成品种写进 `petBreed` 落库（国际化边界）。
    const speciesFallbacks = {'狗', '狗狗', '猫', '猫咪', '宠物', 'Dog', 'Cat', 'Pet'};
    return speciesFallbacks.contains(first) ? null : first;
  }

  Future<void> _savePetDetail() async {
    if (_petUpdateSubmitting) return;
    final pet = _editingHomePet;
    final repository = _petRepository;
    final name = _petDetailNameController.text.trim();
    final sex = _editingPetSex;
    final birthMonth = _editingPetBirthMonth;
    // 昵称按服务端同一口径判空（去首尾空白）：只填空格时旧写法会走到服务端，
    // 被 trim 成空串后按 `USER_REQUEST_FIELD_INVALID` 拒绝，用户只看到通用提示。
    if (name.isEmpty) {
      _showToast(_messages.petNameRequired);
      return;
    }
    // 昵称超长（> 12 字）：输入框不截断，这里拦住并提示重填，不下发更新请求。
    // 服务端上限（`petNameMaxRunes`）与这里同一个值，客户端提前拦下就不会把
    // 字段错误降级成「请求参数异常，请稍后重试」。
    if (petNameTooLong(name)) {
      _showToast(_messages.petNameTooLong);
      return;
    }
    // 命中内容安全词库：提示重填，不下发更新请求（避免创建后用改名绕过）。
    if (petNameContainsSensitive(name)) {
      _showToast(_messages.petNameSensitive);
      return;
    }
    if (pet == null ||
        repository == null ||
        sex == null ||
        birthMonth == null) {
      _showToast(
        repository == null
            ? _homeMessages.presentFailure(
                const HomeFailure(kind: HomeFailureKind.unsupportedPlatform),
              )
            : _messages.completePetProfileHint,
      );
      return;
    }
    FocusScope.of(context).unfocus();
    // 身份（物种 / 品种）只在用户在选择器里**改过**时才下发；没改过时请求体与
    // 老路径逐字一致（见 `HomePetUpdateRequest.breed` 的注释）。对**物种未确权**的存量
    // 宠物（核对单 §三.1），用户在选择器里点中任意一行就落到这里 —— 物种 + 品种一起
    // 下发，服务端据此回填 `pet.species`；没点过则一个字也不发，不拿客户端的猜测去覆盖
    // 服务端数据。
    final identityEdited = _pageState.editingPetIdentityEdited;
    // 埋点：只在昵称**真的改了**时上报改名结果（04-A §11 `pet_settings.rename_result`）。
    final bool renamed = name != pet.name;
    final Stopwatch renameWatch = Stopwatch()..start();
    final result = await _pageActionController.savePetDetail(
      pet: pet,
      name: name,
      sex: sex,
      birthMonth: birthMonth,
      species: identityEdited ? _editingPetSpecies : null,
      breed: identityEdited ? _editingPetBreed : null,
      repository: repository,
    );
    if (!mounted || result == null) return;
    if (renamed) {
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.renameResult3,
            etype: AnalyticsEtype.result,
            pageId: AnalyticsPageId.meCenter,
            flowId: AnalyticsFlowId.petSettings,
            params: <String, Object?>{
              'ok': result is HomeSucceeded<HomePet>,
              if (result case HomeFailed<HomePet>(:final failure))
                'code': failure.serverCode ?? AnalyticsClientCodes.unknown,
              'nameLength': name.length,
              'costMs': renameWatch.elapsedMilliseconds,
            },
          );
    }
    switch (result) {
      case HomeSucceeded<HomePet>(:final value):
        _pageController.applyUpdatedPet(value, _toProfilePet(value));
        // 体重的保存已经在体重弹层确认时单独走 `updatePetWeight`（不在本按钮里），
        // 这里不再写本机 SharedPreferences，避免与服务端值分叉。
        // 单真源（AGENTS.md 第 16 条）：毛球小屋宠物卡、宠物切换器与底部导航头像读的
        // 都是 `homePageStateProvider` 里的这只宠物，改完品种/物种必须同时写回那里，
        // 否则「我的」Tab 里改完品种回到小屋，卡片形象还停在旧品种——那个入口是主 Tab
        // 常驻的 `ProfilePage`，没有 `onPetUpdated` 回调可以依赖（本页自己写一次，
        // 回调那条路的重复写入由 `applyUpdatedPet` 的同实例去重挡掉）。
        ref.read(homePageStateProvider.notifier).applyUpdatedPet(value);
        widget.onPetUpdated?.call(value);
        // 档案已更新；返回上一层后可见状态即确认，不再跨 surface 弹 toast。
        _back();
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled) return;
        if (failure.kind == HomeFailureKind.unauthenticated) {
          // The app-level expiration overlay waits for the relogin action.
          return;
        }
        _showToast(_homeMessages.presentFailure(failure));
    }
  }

  Future<void> _precacheNavAvatar(PetDemoProfile pet) async {
    final url = pet.networkImageUrl?.trim();
    final networkProvider = url == null || url.isEmpty
        ? null
        : ResizeImage.resizeIfNeeded(108, null, NetworkImage(url));
    // 只预热展示侧真正会读的 108 档（`PetBottomNav` 的 `_PairAvatar`）。
    // 原实现在此之前还裸解一次原图（pet-samoyed.png 509×1100≈2.1MB /
    // pet-cat.jpg 700×980≈2.6MB），而展示侧从不读裸 key，属纯浪费。
    await precacheImage(
      ResizeImage.resizeIfNeeded(108, null, AssetImage(pet.image)),
      context,
    );
    if (!mounted || networkProvider == null) return;
    await precacheImage(networkProvider, context);
  }

  Future<void> _choosePetBirthMonth() async {
    final selected = await showModalBottomSheet<PetBirthMonth>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x3B0F172A),
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetBirthMonthSheet(
          initial: _editingPetBirthMonth,
          now: DateTime.now(),
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: _messages,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    _pageController.setEditingPetBirthMonth(selected);
  }

  /// 打开体重选择弹层（与创建宠物档案页**同一个** [PetWeightPickerPanel]）。
  ///
  /// 还没记过这只宠物的体重时，滚轮按物种默认档起步（猫 4 kg / 其余 10 kg，与建档页同一条
  /// 规则）；表单那一格仍显示「未填写」，不拿默认值冒充真实体重。
  ///
  /// 2026-10-27 起体重存在服务端：**弹层点确定就直接保存**（`POST …/pets/{petId}/weight`），
  /// 不再等页面底部的「保存」按钮。这样与「能不能吃」页的补体重行为一致，也不会让
  /// 档案更新把体重漏掉；成功后回写首页共用的 `homePageStateProvider`，失败给 toast 并停在原值。
  Future<void> _choosePetWeight() async {
    if (_petWeightSubmitting) return;
    final pet = _editingHomePet;
    final repository = _petRepository;
    if (pet == null || repository == null) return;
    final initial =
        _editingPetWeightKg ??
        petDefaultWeightKg(
          isCat: _editingHomePet?.species == HomePetSpecies.cat,
        );
    final selected = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x3B0F172A),
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetWeightSheet(
          initial: initial,
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: _messages,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    // 选中的就是服务端当前值：不必要发请求，直接保持展示。
    if (_editingPetWeightKg == selected) return;
    _petWeightSubmitting = true;
    final Stopwatch weightWatch = Stopwatch()..start();
    final result = await repository.updatePetWeight(
      petId: pet.petId,
      weightKg: selected,
    );
    _petWeightSubmitting = false;
    if (!mounted) return;
    // 埋点：体重记录写入（04-A §11 `pet_archive.weight_record_result`）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.weightRecordResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.petArchive,
          flowId: AnalyticsFlowId.petArchive,
          params: <String, Object?>{
            'ok': result is HomeSucceeded<HomePet>,
            if (result case HomeFailed<HomePet>(:final failure))
              'code': failure.serverCode ?? AnalyticsClientCodes.unknown,
            'weightKg': selected,
            'costMs': weightWatch.elapsedMilliseconds,
          },
        );
    switch (result) {
      case HomeSucceeded<HomePet>(:final value):
        // 以服务端回包为准（DECIMAL(4,1) 可能把客户端值归一到一位小数）；
        // 只更新体重与宠物映射，不覆盖用户还没保存的档案编辑。
        _pageController.applyPetWeight(value);
        // 首页宠物卡 / 「能不能吃」页 / 切换宠物都读这一份共享状态，必须一起刷新。
        ref.read(homePageStateProvider.notifier).applyUpdatedPet(value);
        widget.onPetUpdated?.call(value);
        _showToast(_messages.petWeightSavedToast(petWeightLabel(selected)));
      case HomeFailed<HomePet>(:final failure):
        if (failure.kind == HomeFailureKind.cancelled ||
            failure.kind == HomeFailureKind.unauthenticated) {
          return;
        }
        _showToast(_messages.petWeightSaveFailed);
    }
  }

  Future<void> _loadAccountProfile(AuthRepository repository) async {
    final result = await _pageActionController.loadAccountProfile(repository);
    if (!mounted || result == null) return;
    switch (result) {
      case UserProfileSucceeded(:final profile):
        _applyUserProfile(profile);
        _updateUserProfileSnapshot(profile);
        return;
      case UserProfileFailed(:final failure):
        _presentAccountFailure(failure);
        return;
    }
  }

  void _applyUserProfile(UserProfile profile) {
    _pageController.applyUserProfile(profile);
  }

  void _presentAccountFailure(AuthFailure failure) {
    if (!mounted) return;
    if (failure.kind == AuthFailureKind.unauthenticated ||
        failure.kind == AuthFailureKind.refreshTokenInvalid) {
      // The app-level expiration overlay waits for the relogin action.
      return;
    }
    final presentation = ref.read(authMessagesProvider).present(failure);
    if (presentation.showToast && presentation.message.isNotEmpty) {
      _showToast(presentation.message);
    }
  }

  Future<void> _submitFeedback() async {
    if (_feedbackSubmitting) return;
    final messages = ref.read(authMessagesProvider);
    final content = _feedbackController.text.trim();
    if (content.isEmpty) {
      _feedbackFocusNode.requestFocus();
      _showToast(messages.feedbackRequired);
      return;
    }

    final repository = _accountRepository ?? ref.read(authRepositoryProvider)!;
    final result = await _pageActionController.submitFeedback(
      repository,
      content,
    );
    if (!mounted || result == null) return;
    switch (result) {
      case FeedbackSubmissionSucceeded():
        _feedbackController.clear();
        _feedbackFocusNode.unfocus();
        _showToast(messages.feedbackSubmitted);
      case FeedbackSubmissionFailed(:final failure):
        _presentAccountFailure(failure);
    }
  }

  void _showToast(
    String message, {
    FurballToastOwnership ownership = FurballToastOwnership.route,
  }) {
    showFurballToast(
      context,
      message: message,
      duration: const Duration(milliseconds: 2200),
      ownership: ownership,
    );
  }

  /// 未勾选注销须知就点「申请注销账号」：按钮仍是红的，只给页面中间的 toast。
  void _showDeactivationAgreementToast() {
    _showToast(_messages.deactivationAgreementRequiredToast);
  }

  /// 订单卡的点击落点：所有订单（含护理预约单）统一进 [OrderDetailContent]
  /// 那一页订单详情，不再让预约单跳到另一套护理详情。
  ///
  /// 订单详情只负责交易信息；预约单的核销码 / 改约 / 退款 / 评价不在这一页承载。
  void _openOrder(OrdersUserOrder order) {
    ref.read(profileOrdersStateProvider.notifier).selectOrder(order);
    _open(_ProfileSurface.orderDetail);
  }

  void _open(_ProfileSurface surface, [VoidCallback? update]) {
    // 换页内 surface：上一层的 toast 不能盖到新 surface 上。
    hideFurballToast();
    update?.call();
    if (surface == _ProfileSurface.membership) {
      _pageController.selectPlan(_membershipState?.planId ?? 'free');
    }
    _pageController.open(surface);
    if (surface == _ProfileSurface.membership) {
      unawaited(_loadProfileData());
    }
    if (surface == _ProfileSurface.membership) {
      unawaited(_ensureMembershipLoaded(refresh: true));
    }
    if (surface == _ProfileSurface.orders) {
      unawaited(_loadOrders());
    }
  }

  void _back() {
    if (_surface == _ProfileSurface.main) return;
    // 页内 surface 返回不是路由 pop，路由 observer 收不到；这里显式收掉当前面
    // 的 toast，避免它跟着滑出动画盖到上一层。
    hideFurballToast();
    // 帮助与反馈：surface 切换是页内滑动（不是路由 pop），浮层挂根 Overlay，
    // 滑动动画期间若不先收起，会先看到「我的」页、按钮随后才消失。
    if (_surface == _ProfileSurface.help) {
      _helpFooterKey.currentState?.hideNow();
    }
    // 2026-11-23 用户口径（逐字）：「点击返回后，为啥底部的保存修改按钮还在，然后会消失」——
    // 毛球详情页的页脚同样是根 Overlay 上的浮层，surface 滑动期间不会跟着页面走；
    // 这里与帮助与反馈一样，返回前先把它收掉。
    if (_surface == _ProfileSurface.petDetail) {
      _petDetailFooterKey.currentState?.hideNow();
    }
    if (_surface == _ProfileSurface.petDetail && _petUpdateSubmitting) {
      _pageActionController.cancelPetUpdate();
    }
    if (_surface == _ProfileSurface.password &&
        (_passwordResetKey.currentState?.returnToVerification() ?? false)) {
      return;
    }
    // 宠物卡齿轮等「从其它主 Tab 直达宠物详情」入口：宠物详情是最末级页面，
    // 没有更深的历史；无论内部 surfaceHistory 是否残留（例如选墙纸等操作后
    // 的状态抖动），返回都应直接退掉整个 ProfilePage 路由回到来源 Tab，
    // 而不是退回 ProfilePage 主表面（「我的」页）。
    if (_surface == _ProfileSurface.petDetail && widget.openPetDetail) {
      _restoreSourceTabBeforePop();
      Navigator.of(context).pop();
      return;
    }
    if (_surfaceHistory.isEmpty &&
        (widget.openMembership ||
            widget.openOrders ||
            (widget.openOrderNo?.trim().isNotEmpty ?? false) ||
            widget.openPets ||
            widget.openPetDetail ||
            widget.openTopup ||
            widget.openLedger ||
            widget.openHelp ||
            _initialLegalDocument != null)) {
      _restoreSourceTabBeforePop();
      Navigator.of(context).pop();
      return;
    }
    _pageController.back();
  }

  /// 整页 ProfilePage 路由（从其它主 Tab 直达的宠物设置等）关闭前，先把主 Tab
  /// 外壳复位到来源 Tab（[widget.navEntryIndex]，宠物卡为 0=毛球小屋）。
  /// 否则路由弹出瞬间外壳可能仍显示「我的」内容，再由首页 await 续体 select(0)
  /// 补一刀，产生「我的 → 毛球小屋」的两段动画。
  void _restoreSourceTabBeforePop() {
    if (widget.tabShellBridge != null) return;
    if (widget.navEntryIndex < 0) return;
    final shell = ref.read(selectedTabProvider);
    if (shell == widget.navEntryIndex) return;
    // 路由还盖在外壳上方时先切回来源 Tab：外壳的 PageView 动画在路由下方
    // 进行，路由退出后露出的已是来源 Tab 内容（毛球小屋），不再需要可见回切。
    ref.read(selectedTabProvider.notifier).select(widget.navEntryIndex);
  }

  void _selectMembershipPlan(String planId) {
    // 用户手动切换后不再自动跟随当前档位。
    _membershipEntryPlanSynced = true;
    _pageController.selectPlan(planId);
  }

  /// openMembership 直达入口的档位定位：会员数据就绪（含 free）后把选中
  /// 档位同步为当前生效档位一次，避免直达时停在默认「青铜」卡。
  void _syncEntryMembershipPlan() {
    if (!widget.openMembership || _membershipEntryPlanSynced) return;
    final activePlanId = _membershipState?.planId;
    if (activePlanId == null) return;
    _membershipEntryPlanSynced = true;
    _pageController.selectPlan(activePlanId);
  }

  _MembershipPurchaseIntent _membershipRelation(String planId) {
    final active = _membershipState;
    if (active == null) return _MembershipPurchaseIntent.open;
    return _planRank(planId) > _planRank(active.planId)
        ? _MembershipPurchaseIntent.upgrade
        : _MembershipPurchaseIntent.next;
  }

  _MembershipPurchase _createMembershipPurchase(
    String method, {
    _BillingCycle? cycle,
  }) {
    // 允许调用方显式给周期：中心页的「立即开通」可能落在该档位真正在售的那一档
    // （见 [_availableCycleFor]），此时页态里的 `_billingCycle` 还没重建完，
    // 直接读状态会拿到旧周期。
    final effectiveCycle = cycle ?? _billingCycle;
    final active = _membershipState;
    final intent = _membershipRelation(_selectedPlan);
    final orderedAt = DateTime.now();
    final queue = active?.queue ?? const <_MembershipPurchase>[];
    final predecessor = intent == _MembershipPurchaseIntent.next
        ? (queue.isNotEmpty ? queue.last : null)
        : null;
    final effectiveAt = intent == _MembershipPurchaseIntent.next
        ? predecessor?.expiryAt ?? active!.expiryAt
        : orderedAt;
    final plan = _membershipPlanFor(_selectedPlan, effectiveCycle);
    // iOS App Store：携带套餐 appleProductId 与 StoreKit 展示价（拉取完成前
    // 为 null，确认页回退目录价），其余平台为空保持旧语义。
    final appleProductId = method == 'apple' ? plan?.appleProductId : null;
    final amountDisplayLabel = appleProductId == null
        ? null
        : _iosPlanDisplayPrice(appleProductId);
    return _MembershipPurchase(
      planId: _selectedPlan,
      cycle: effectiveCycle,
      intent: intent,
      method: method,
      orderedAt: orderedAt,
      effectiveAt: effectiveAt,
      expiryAt: _addMembershipMonths(effectiveAt, _cycleMonths(effectiveCycle)),
      queuePosition: intent == _MembershipPurchaseIntent.next
          ? queue.length + 1
          : 0,
      amountMinor: plan?.priceMinor ?? 0,
      serverPlanId: plan?.planId,
      appleProductId: appleProductId,
      amountDisplayLabel: amountDisplayLabel,
      predecessorName: intent == _MembershipPurchaseIntent.next
          ? predecessor == null
                ? _planName(active!.planId, _messages)
                : _planName(predecessor.planId, _messages)
          : null,
    );
  }

  String? _iosPlanDisplayPrice(String productId) {
    return ref.read(iapProductsProvider).productOf(productId)?.displayPrice;
  }

  /// 套餐页点支付渠道：协议已确认，这里**直接下单**。
  ///
  /// 2026-09-21 用户口径：不再弹「确认订单」浮层，点微信/支付宝就直接去调起支付。
  /// 待支付购买先进 flow（overlay 仍是套餐页，用户看到的还是套餐页），随后走
  /// 与原来「确认支付」按钮同一条 [_confirmMembershipPurchase]。
  Future<void> _beginMembershipPurchase(String method) async {
    if (!_membershipWalletAllowed && method != 'apple') {
      _showToast(_messages.completeSubscriptionInAppStore);
      return;
    }
    // 下单在飞时不允许再次点渠道：否则会把 pendingPurchase 换掉，
    // 结果回调的 identical 校验会失效、用户拿不到支付结果。
    if (_membershipPurchaseSubmitting) return;
    final purchase = _createMembershipPurchase(method);
    if (purchase.serverPlanId == null || purchase.amountMinor <= 0) {
      _showToast(_messages.membershipUnavailableToast);
      return;
    }
    if (method == 'apple' && (purchase.appleProductId ?? '').isEmpty) {
      _showToast(_messages.planAppStoreUnsupportedToast);
      return;
    }
    ref
        .read(profileMembershipPurchaseStateProvider.notifier)
        .beginDirect(purchase);
    _pageController.setMembershipPurchaseFlowActive(true);
    await _confirmMembershipPurchase();
  }

  void _openMembershipPackage() {
    final planId = _visibleSelectedPlan;
    if (planId == 'free') return;
    // 周期落到该档位真正在售的那一档（默认月卡没上架时用季卡 / 年卡），
    // 否则套餐页会带着一个没有价格的周期进去（见 [_availableCycleFor]）。
    final cycle = _availableCycleFor(planId) ?? _billingCycle;
    if (cycle != _billingCycle) _pageController.setBillingCycle(cycle);
    _pageController.selectPlan(planId);
    final purchase = _createMembershipPurchase('wechat', cycle: cycle);
    if (purchase.serverPlanId == null || purchase.amountMinor <= 0) {
      _showToast(_messages.membershipUnavailableToast);
      return;
    }
    ref
        .read(profileMembershipPurchaseStateProvider.notifier)
        .beginPackage(purchase);
    _pageController.setMembershipPurchaseFlowActive(true);
  }

  /// 会员中心页脚主按钮。
  ///
  /// 套餐目录（`OrdersMembershipCenter.plans`）缺失时**不能**把按钮做成
  /// 禁用态：此前 `onTap` 依赖 `priceMinor`，目录未就绪/首次拉取失败时按钮
  /// 灰掉且无任何反馈，用户看到的就是「点立即开通没反应、进不去开通页」。
  /// 现在改为：先补拉一次目录，就绪即进入套餐选择页；确实拿不到套餐
  /// （该档位未开售/网络仍失败）才给出明确提示。
  Future<void> _handleMembershipPrimaryAction() async {
    // 判定口径是「这个档位有没有在售套餐」，不再只看当前周期（默认月卡）：
    // 某档位只上架季卡 / 年卡时，旧逻辑会在门口直接弹「会员套餐暂不可用」，
    // 用户拿不到套餐页、也无法换周期（2026-11-23 用户反馈）。
    var cycle = _availableCycleFor(_visibleSelectedPlan);
    if (cycle == null) {
      await _ensureMembershipLoaded(refresh: true, showErrors: false);
      if (!mounted) return;
      cycle = _availableCycleFor(_visibleSelectedPlan);
    }
    if (cycle == null) {
      // 目录已经拉到了、但这一档确实一条套餐都没有：给出可执行的提示，
      // 而不是让用户对着「稍后重试」反复点（目录都没拉到才走原来那句）。
      _showToast(
        _membershipCenter == null
            ? _messages.membershipUnavailableToast
            : _messages.membershipTierUnavailableToast,
      );
      return;
    }
    final plan = _membershipPlanFor(_visibleSelectedPlan, cycle);
    // iOS 无对应 App Store 商品时禁用并提示；其他平台按原钱包链路进入。
    if (_membershipAppleExclusive && (plan?.appleProductId ?? '').isEmpty) {
      _showToast(_messages.planAppStoreUnsupportedToast);
      return;
    }
    _openMembershipPackage();
  }

  /// 打开《煤球宠物会员协议》。
  ///
  /// 2026-11-23 用户口径（逐字）：「https://maoqiu.zhushiai.com/xieyi/membership-agreement.html
  /// 部署好了，换为调用这个 h5」——不再 push App 内置的整页文本，改为在 App 内用 WebView
  /// 打开线上 H5（与其它服务协议同一条链路：`openMembershipAgreementH5`）。
  Future<void> _openMembershipTerms() {
    return openMembershipAgreementH5(
      context,
      title: _messages.membershipTermsTitle,
      language: _messages.language,
    );
  }

  void _cancelMembershipPurchase() {
    ref.read(profileMembershipPurchaseStateProvider.notifier).cancel();
    _pageController.setMembershipPurchaseFlowActive(false);
  }

  Future<void> _confirmMembershipPurchase() async {
    final purchase = _pendingMembershipPurchase;
    if (purchase == null || _membershipPurchaseSubmitting) return;
    // iOS App Store 内购：不走“建服务端法币订单 + 拉起支付”，直接
    // StoreKit 购买 → verify → completed 流程。
    if (purchase.method == 'apple') {
      await _confirmAppleMembershipPurchase(purchase);
      return;
    }
    final serverPlanId = purchase.serverPlanId;
    if (serverPlanId == null || purchase.amountMinor <= 0) {
      _showToast(_messages.membershipUnavailableToast);
      return;
    }
    final notifier = ref.read(profileMembershipPurchaseStateProvider.notifier);
    final result = await notifier.submit(purchase);
    if (!mounted ||
        result == null ||
        !identical(_pendingMembershipPurchase, purchase)) {
      return;
    }
    switch (result) {
      case OrdersSucceeded<OrdersMembershipPurchaseResult>(:final value):
        if (value.resultCode == OrdersMembershipPurchaseResultCode.pending) {
          final pendingPurchase = _MembershipPurchase(
            planId: purchase.planId,
            cycle: purchase.cycle,
            intent: purchase.intent,
            method: purchase.method,
            orderedAt: DateTime.now(),
            effectiveAt: purchase.effectiveAt,
            expiryAt: purchase.expiryAt,
            queuePosition: purchase.queuePosition,
            amountMinor: purchase.amountMinor,
            predecessorName: purchase.predecessorName,
            serverPlanId: purchase.serverPlanId,
            orderId: value.orderId,
            idempotencyKey: purchase.idempotencyKey,
          );
          final payment = value.payment;
          // 回写带订单号的待支付购买：`_launchMembershipPayment` 的 identical 守卫
          // 比的就是状态里这一份，不回写守卫恒为 false，渠道拉起后的收尾
          // （释放防重入 / 清掉这次尝试的幂等键 / 进待确认轮询）会全部跳过，
          // 用户取消支付后再点渠道就复用了那张已作废预支付单的幂等键。
          notifier.markOrderCreated(pendingPurchase);
          if (payment != null && payment.isLaunchable) {
            unawaited(_launchMembershipPayment(pendingPurchase, payment));
          } else {
            notifier.startPendingCheck(
              pendingPurchase,
              resolver: _resolvedPendingPurchase,
            );
          }
          return;
        }
        final completed = _purchaseFromServerResult(purchase, value);
        if (completed == null) {
          _showToast(
            _ordersMessages.presentFailure(
              const OrdersFailure(kind: OrdersFailureKind.contract),
            ),
          );
          return;
        }
        switch (value.resultCode) {
          case OrdersMembershipPurchaseResultCode.activated:
          case OrdersMembershipPurchaseResultCode.scheduled:
            notifier.complete(completed);
            unawaited(_ensureMembershipLoaded(refresh: true));
          case OrdersMembershipPurchaseResultCode.pending:
            return;
          case OrdersMembershipPurchaseResultCode.unknown:
            _showToast(
              _ordersMessages.presentFailure(
                const OrdersFailure(kind: OrdersFailureKind.contract),
              ),
            );
        }
      case OrdersFailed<OrdersMembershipPurchaseResult>(:final failure):
        if (failure.kind != OrdersFailureKind.cancelled) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
    }
  }

  void _finishMembershipPurchase() {
    final notifier = ref.read(profileMembershipPurchaseStateProvider.notifier);
    final (purchase, wasPending) = notifier.finish();
    _pageController.setMembershipPurchaseFlowActive(false);
    if (purchase == null) return;
    if (wasPending) {
      unawaited(_ensureMembershipLoaded(refresh: true));
      return;
    }
    _showToast(
      purchase.intent == _MembershipPurchaseIntent.next
          ? _messages.membershipQueuedToast(
              _planName(purchase.planId, _messages),
            )
          : _messages.membershipActivatedToast(
              _planName(purchase.planId, _messages),
            ),
    );
  }

  /// 订单创建成功且后端返回可拉起支付参数时，走真实支付渠道；
  /// 支付完成后按结果决定是否继续轮询订单状态。
  ///
  /// 渠道请求组装与网关调用已收敛到编排器；会员购买**不启用**回到前台的等待窗口
  /// （沿用抽取前行为），结果状态由 `ProfileMembershipPurchaseControllerNotifier`
  /// 承载，编排器只负责拉起并立即释放自己那侧的防重入。
  Future<void> _launchMembershipPayment(
    _MembershipPurchase purchase,
    OrdersPaymentLaunch payment,
  ) async {
    final notifier = ref.read(profileMembershipPurchaseStateProvider.notifier);
    final outcome = await _purchaseController.payWithChannel(
      launch: payment,
      orderId: purchase.orderId ?? '',
      flow: ServicePurchaseFlow.membership,
    );
    if (!mounted || !identical(_pendingMembershipPurchase, purchase)) return;
    switch (outcome.status) {
      case ServicePurchaseLaunchStatus.gatewayMissing:
        // 渠道不可用时沿用抽取前行为：不提示「不支持」，直接转待确认轮询，
        // 由轮询兜底确认服务端是否已经收到支付结果。
        _purchaseController.releaseFlow();
        notifier.startPendingCheck(
          purchase,
          resolver: _resolvedPendingPurchase,
        );
      case ServicePurchaseLaunchStatus.stale:
        // 该笔会员购买已被放弃或被新支付取代：直接退出，不做任何 UI 收尾。
        return;
      case ServicePurchaseLaunchStatus.abandoned:
        // 会员购买未启用等待窗口，正常不会走到这里；防御性释放后交给待确认轮询。
        _purchaseController.releaseFlow();
        notifier.startPendingCheck(
          purchase,
          resolver: _resolvedPendingPurchase,
        );
      case ServicePurchaseLaunchStatus.completed:
        final result = outcome.result!;
        _purchaseController.releaseFlow();
        if (result.shouldWaitForOrder) {
          notifier.startPendingCheck(
            purchase,
            resolver: _resolvedPendingPurchase,
          );
          return;
        }
        notifier.endAttempt();
        _showToast(
          ServicePurchaseMessages.paymentResult(
            result,
            language: ref.read(paymentMessagesProvider).language,
          ),
        );
    }
  }

  /// 支付渠道结果文案统一由 `ServicePurchaseMessages.paymentResult` 提供，
  /// 本页不再保留转发包装（避免又多一份可漂移的实现）。

  void _closeMembershipOverlay() {
    // 埋点：会员购买浮层被用户关闭 / 返回时，若支付仍在进行中 ⇒
    // `abandoned{reason: user_exit}`；已收尾（submitting=false）不会误记。
    _purchaseController.abandonUserExit();
    ref.read(profileMembershipPurchaseStateProvider.notifier).close();
    _pageController.setMembershipPurchaseFlowActive(false);
  }

  _MembershipPurchase? _purchaseFromServerResult(
    _MembershipPurchase requested,
    OrdersMembershipPurchaseResult result,
  ) {
    final schedule = result.schedule;
    final paidAt = result.paidAt;
    if (schedule == null || paidAt == null) return null;
    final planId = _membershipTierId(schedule.plan.tier);
    if (planId == null) return null;
    final cycle = _billingCycleFromPeriod(schedule.plan.period);
    final effectiveAt = schedule.effectiveAt ?? paidAt;
    final expiryAt =
        schedule.expiresAt ??
        _addMembershipMonths(effectiveAt, _cycleMonths(cycle));
    final scheduled =
        result.resultCode == OrdersMembershipPurchaseResultCode.scheduled;
    return _MembershipPurchase(
      planId: planId,
      cycle: cycle,
      intent: scheduled ? _MembershipPurchaseIntent.next : requested.intent,
      method: requested.method,
      orderedAt: paidAt,
      effectiveAt: effectiveAt,
      expiryAt: expiryAt,
      queuePosition: scheduled
          ? (_membershipCenter?.scheduledCount ?? 0) + 1
          : 0,
      amountMinor: requested.amountMinor,
      predecessorName: requested.predecessorName,
      serverPlanId: requested.serverPlanId,
      orderId: result.orderId,
    );
  }

  /// iOS App Store 会员购买：StoreKit 购买 → /orders/apple/verify →
  /// activated/scheduled 按既有 completed/刷新流程收尾 → finish。
  ///
  /// 第一段（StoreKit 购买）与第三段（finish）都已收敛到编排器，本页只保留
  /// 会员域特有的第二段（验签结果解释）与收尾。
  Future<void> _confirmAppleMembershipPurchase(
    _MembershipPurchase purchase,
  ) async {
    final notifier = ref.read(profileMembershipPurchaseStateProvider.notifier);
    final outcome = await _purchaseController.purchaseApple(
      productId: purchase.appleProductId,
      flow: ServicePurchaseFlow.membership,
      onSubmittingChanged: notifier.setSubmitting,
    );
    if (!mounted || !identical(_pendingMembershipPurchase, purchase)) return;
    if (outcome.status == ServicePurchaseAppleStatus.unavailable) {
      notifier.cancel();
      _pageController.setMembershipPurchaseFlowActive(false);
      // 文案由编排器按缺失原因给出唯一实现（商品未配置 / 网关缺失）。
      _showToast(outcome.message);
      return;
    }
    if (outcome.status == ServicePurchaseAppleStatus.notPurchased) {
      // 提示已由编排器按 IAP 状态写入 notice；这里沿用既有语义保持弹层。
      return;
    }
    final storeResult = outcome.result!;
    // StoreKit 购买已完成；后续验签/结算属会员域，编排器这侧释放防重入。
    _purchaseController.releaseFlow();
    final jws = storeResult.signedTransaction;
    final transactionId = storeResult.transactionId;
    if (jws == null || jws.isEmpty) {
      // 凭证缺失（未验证）：不 finish，保留交易交给补单协调器复核。
      notifier.setSubmitting(false);
      _showToast(
        _ordersMessages.presentFailure(
          const OrdersFailure(kind: OrdersFailureKind.appleTransactionInvalid),
        ),
      );
      return;
    }
    final repository = ref.read(ordersRepositoryProvider);
    if (repository == null) {
      notifier.setSubmitting(false);
      return;
    }
    final result = await repository.verifyAppleTransaction(
      signedTransaction: jws,
    );
    if (!mounted || !identical(_pendingMembershipPurchase, purchase)) return;
    switch (result) {
      case OrdersSucceeded<OrdersAppleVerifyResult>(:final value):
        switch (value.resultCode) {
          case OrdersAppleVerifyResultCode.membershipActivated:
          case OrdersAppleVerifyResultCode.membershipScheduled:
            final completed = _applePurchaseFromVerify(purchase, value);
            if (completed == null) {
              notifier.setSubmitting(false);
              _showToast(
                _ordersMessages.presentFailure(
                  const OrdersFailure(kind: OrdersFailureKind.contract),
                ),
              );
              return;
            }
            notifier.complete(completed);
            unawaited(_ensureMembershipLoaded(refresh: true));
            unawaited(_finishIapTransaction(transactionId));
          case OrdersAppleVerifyResultCode.pointsCredited:
          case OrdersAppleVerifyResultCode.devicePackageActivated:
          case OrdersAppleVerifyResultCode.unknown:
            // 服务端未按会员商品结算：保留交易并提示，交给协调器复核。
            notifier.cancel();
            _pageController.setMembershipPurchaseFlowActive(false);
            _showToast(
              _ordersMessages.presentFailure(
                const OrdersFailure(kind: OrdersFailureKind.contract),
              ),
            );
        }
      case OrdersFailed<OrdersAppleVerifyResult>(:final failure):
        // 400/404/412 结算无望（凭证无效/商品不可用/折扣档位不匹配），
        // finish 丢弃；5xx/网络等保留交易稍后重试。
        if (failure.kind == OrdersFailureKind.appleTransactionInvalid ||
            failure.kind == OrdersFailureKind.notFound ||
            failure.kind == OrdersFailureKind.appleProductLevelMismatch) {
          unawaited(_finishIapTransaction(transactionId));
        }
        notifier.cancel();
        _pageController.setMembershipPurchaseFlowActive(false);
        if (failure.kind != OrdersFailureKind.cancelled) {
          _showToast(_ordersMessages.presentFailure(failure));
        }
    }
  }

  /// 由 App Store 校验结果构造会员已开通/排期快照（与
  /// [_purchaseFromServerResult] 同构，数据源为 OrdersAppleVerifyResult）。
  _MembershipPurchase? _applePurchaseFromVerify(
    _MembershipPurchase requested,
    OrdersAppleVerifyResult result,
  ) {
    final schedule = result.schedule;
    final scheduled =
        result.resultCode == OrdersAppleVerifyResultCode.membershipScheduled;
    final effectiveAt = schedule?.effectiveAt ?? requested.effectiveAt;
    final paidAt = result.paidAt ?? DateTime.now();
    return _MembershipPurchase(
      planId: requested.planId,
      cycle: requested.cycle,
      intent: scheduled ? _MembershipPurchaseIntent.next : requested.intent,
      method: requested.method,
      orderedAt: paidAt,
      effectiveAt: effectiveAt,
      expiryAt: schedule?.expiresAt ?? requested.expiryAt,
      queuePosition: scheduled
          ? (_membershipCenter?.scheduledCount ?? 0) + 1
          : 0,
      amountMinor: requested.amountMinor,
      amountDisplayLabel: requested.amountDisplayLabel,
      predecessorName: requested.predecessorName,
      serverPlanId: requested.serverPlanId,
      orderId: result.orderId,
      appleProductId: requested.appleProductId,
    );
  }

  /// 「恢复购买」：currentEntitlements + 未结算交易上送校验（幂等），
  /// 完成后强制刷新会员中心。iOS 白名单账号（Apple 模式）展示该入口。
  Future<void> _restoreMembershipPurchases() async {
    if (!_membershipAppleExclusive || _membershipPurchaseSubmitting) return;
    final reconciler = ref.read(iapReconcileStateProvider.notifier);
    if (!reconciler.isIos) return;
    _showToast(_messages.restoringPurchasesToast);
    await reconciler.restorePurchases();
    if (!mounted) return;
    _showToast(_messages.restorePurchasesDoneToast);
  }

  Future<void> _checkMembershipPendingResult() async {
    final notifier = ref.read(profileMembershipPurchaseStateProvider.notifier);
    // 超时后点「刷新结果」要重开一轮轮询：只打一次接口的话，回调还在路上时用户
    // 会看到页面毫无变化；重置尝试次数后至少再争取一个完整窗口。
    if (ref.read(profileMembershipPurchaseStateProvider).pendingTimedOut) {
      notifier.restartPendingCheck();
    }
    await notifier.checkPendingNow();
  }

  _MembershipPurchase? _resolvedPendingPurchase(_MembershipPurchase purchase) {
    final state = _membershipState;
    final orderId = purchase.orderId;
    if (state == null || orderId == null) return null;
    if (state.latestPayment.orderId == orderId) return state.latestPayment;
    for (final queued in state.queue) {
      if (queued.orderId == orderId) {
        return queued;
      }
    }
    return null;
  }

  void _startRecommendedUpgrade(String planId, _BillingCycle cycle) {
    _pageController
      ..selectPlan(planId)
      ..setBillingCycle(cycle);
    _openMembershipPackage();
  }

  Future<void> _onNavSelected(int index) async {
    if (index == MainTabIndex.health) {
      ref.read(selectedTabProvider.notifier).select(MainTabIndex.health);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        unawaited(
          Navigator.of(context).pushReplacement<void, void>(
            petSlideRoute<void>(
              animate: true,
              pageBuilder: (_) =>
                  const MainTabPage(navEntryIndex: MainTabIndex.health),
            ),
          ),
        );
      }
      return;
    }
    if (index == MainTabIndex.profile) {
      if (ref.read(selectedTabProvider) != MainTabIndex.profile) {
        ref.read(selectedTabProvider.notifier).select(MainTabIndex.profile);
      }
      await _scrollController.animateTo(
        0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : PetMotion.normal,
        curve: Curves.easeOutCubic,
      );
      return;
    }

    if (index == 0) {
      ref.read(selectedTabProvider.notifier).select(0);
      if (Navigator.of(context).canPop()) {
        // 返回毛球小屋：pop 自动反向播放入场转场（从右推出、小屋从左推入）。
        Navigator.of(context).pop();
      } else {
        // 一次性初始宠物必须在导航前写入（路由 pageBuilder 在 build 期执行，
        // 在其中写 provider 会抛「Tried to modify a provider while the widget
        // tree was building」）。
        ref.read(homeInitialPetProvider.notifier).set(_selectedPet);
        Navigator.of(context).pushReplacement<void, void>(
          petSlideRoute<void>(
            animate: true,
            // 我的(3) → 毛球小屋(0) 为向左切换，小屋从左侧推入。
            slideFromRight: false,
            pageBuilder: (_) => const MainTabPage(),
          ),
        );
      }
      return;
    }
    final previousIndex = ref.read(selectedTabProvider);
    ref.read(profileSelectedPetProvider.notifier).set(_selectedPet);
    ref.read(selectedTabProvider.notifier).select(index);
    await Navigator.of(context).pushReplacement<void, void>(
      petSlideRoute<void>(
        animate: true,
        slideFromRight: index > previousIndex,
        pageBuilder: (_) => DevicesPage(navEntryIndex: previousIndex),
      ),
    );
  }

  Future<void> _editNickname() async {
    final pendingProfile = _accountProfileLoad;
    if (pendingProfile != null) await pendingProfile;
    if (!mounted || _nickname.isEmpty) return;
    final repository = _accountRepository ?? ref.read(authRepositoryProvider)!;
    final messages = ref.read(authMessagesProvider);
    final profile = await showDialog<UserProfile>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x6B111827),
      builder: (dialogContext) => ProfileTextScaleScope(
        child: NicknameDialog(
          initialName: _nickname,
          repository: repository,
          messages: messages,
          profileMessages: _messages,
          onSessionFailure: _presentAccountFailure,
        ),
      ),
    );
    if (profile == null || !mounted) return;
    _applyUserProfile(profile);
    _updateUserProfileSnapshot(profile);
    _showToast(messages.nicknameUpdated);
  }

  Future<void> _showPetCreator() async {
    final firstUseRepository = ref.read(firstUseRepositoryProvider);
    final firstUseMessages = ref.read(firstUseMessagesProvider);
    if (firstUseRepository != null) {
      // 埋点：进创建宠物流程（04-A §10 `pet_create.start`，entry=profile）。
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.start,
            etype: AnalyticsEtype.click,
            pageId: AnalyticsPageId.meCenter,
            flowId: AnalyticsFlowId.petCreate,
            params: const <String, Object?>{'entry': 'profile'},
          );
      final pet = await Navigator.of(context).push<FirstUsePet>(
        // 2026-11-20 用户口径：「跟添加分享宠物一样，从右往左的滑动进入」——
        // 这里原比分享宠物多传 `opaque: false` + 透明 barrier，改成与分享宠物
        // 完全同一份默认 `petSlideRoute`（不透明路由 + 右向左推进）。
        petSlideRoute<FirstUsePet>(
          pageBuilder: (_) => PetCreationFlowPage(
            repository: firstUseRepository,
            messages: firstUseMessages,
          ),
        ),
      );
      if (!mounted || pet == null) return;
      final onPetCreated = widget.onPetCreated;
      if (onPetCreated != null) {
        final pets = await onPetCreated(pet.petId);
        if (!mounted) return;
        _pageController.replacePets(
          homePets: pets,
          profilePets: pets.map(_toProfilePet).toList(growable: false),
        );
        return;
      }
      final homeRepository = ref.read(homeRepositoryProvider);
      if (homeRepository != null) await _loadProfilePets(homeRepository);
      return;
    }

    if (ref.read(petCameraDriverFactoryProvider) == null) {
      _showToast(
        const FirstUseMessageCatalog.chinese().present(
          const FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    await _showPreviewPetCreator();
  }

  Future<void> _showPreviewPetCreator() async {
    // 2026-11-20 用户口径（逐字）：「为啥不是从右往左的推动进入，要跟添加分享宠物页面
    // 进入一样呀，一定不要闪一下」——原先走 `showGeneralDialog`（淡入 + 不透明路由底），
    // 转场那一帧背后没有页面，直接露出纯黑。这里改用与「添加分享宠物」同一份
    // `petSlideRoute`（右向左推进 + 透明底），背后始终是「我的」页，不再闪黑。
    final pet = await Navigator.of(context).push<(String, String, PetSex)>(
      petSlideRoute<(String, String, PetSex)>(
        opaque: false,
        barrierColor: Colors.transparent,
        pageBuilder: (routeContext) => ProfileTextScaleScope(
          child: ProfilePetCreationFlow(
            onClose: () => Navigator.of(routeContext).pop(),
            onSaved: (name, breed, sex) =>
                Navigator.of(routeContext).pop((name, breed, sex)),
          ),
        ),
      ),
    );
    if (pet == null || !mounted) return;
    _upsertPreviewPet(name: pet.$1, breed: pet.$2, sex: pet.$3);
    _pageController.resetToMain();
    _showToast(_messages.petProfileSavedToast);
  }

  Future<void> _showPetEntryChoice() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x6B2C2522),
      builder: (sheetContext) => ProfileTextScaleScope(
        child: ProfilePetEntryChoiceSheet(
          safeBottom: MediaQuery.paddingOf(sheetContext).bottom,
          messages: _messages,
          onClose: () => Navigator.pop(sheetContext),
          onCreate: () => Navigator.pop(sheetContext, 'create'),
          onShare: () => Navigator.pop(sheetContext, 'share'),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'create') {
      await _showPetCreator();
      return;
    }
    await _showSharedPetScanner();
  }

  Future<void> _showSharedPetScanner() async {
    final firstUseRepository = ref.read(firstUseRepositoryProvider);
    final firstUseMessages = ref.read(firstUseMessagesProvider);
    if (firstUseRepository == null) {
      _showToast(
        const FirstUseMessageCatalog.chinese().present(
          const FirstUseFailure(kind: FirstUseFailureKind.unsupportedPlatform),
        ),
      );
      return;
    }
    // 扫描分享宠物：整页跳转（2026-09-21 起由弹窗改为全屏页）。
    final pet = await Navigator.of(context).push<FirstUsePet>(
      petSlideRoute<FirstUsePet>(
        // 入口页被 ProfileTextScaleScope 包了一层，组件类型无法反推 pageId，
        // 这里显式指定（SharedPetScanPage 在页面注册表里归到 pet.create）。
        pageId: AnalyticsPageId.petCreate,
        pageBuilder: (_) =>
            const ProfileTextScaleScope(child: SharedPetScanPage()),
      ),
    );
    if (!mounted || pet == null) return;
    _showToast(firstUseMessages.sharedPetAdded);
    final petRepository = _petRepository;
    if (petRepository != null) {
      await _loadProfilePets(petRepository);
    }
  }

  Future<void> _showBenefitInfo(String benefit) async {
    final messages = _messages;
    final (title, copy) = switch (benefit) {
      'yarn' => (
        messages.benefitDetailYarnTitle,
        messages.benefitDetailYarnCopy,
      ),
      'cloud' => (
        messages.benefitDetailCloudTitle,
        messages.benefitDetailCloudCopy,
      ),
      'ai' => (messages.benefitDetailAiTitle, messages.benefitDetailAiCopy),
      'discount' => (
        messages.benefitDetailMallTitle,
        messages.benefitDetailMallCopy,
      ),
      _ => (
        messages.benefitDetailDefaultTitle,
        messages.benefitDetailDefaultCopy,
      ),
    };
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ProfileTextScaleScope(
        child: PetBottomSheetSurface(
          key: const ValueKey('profile-benefit-info'),
          // 同上：底部安全区由弹层自己让（`useSafeArea` 不兜底部）。
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            24 + MediaQuery.paddingOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: PetTextSize.pageTitle,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  PrototypeDialogCloseButton(
                    key: const ValueKey('profile-benefit-info-close'),
                    onPressed: () => Navigator.pop(sheetContext),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                copy,
                style: const TextStyle(
                  color: Color(0xFF756963),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
                // 用户口径 2026-10-15）：这处 M3 `FilledButton` 没写 style，底色
                // 就是主题默认的 `colorScheme.primary = PetColors.coral`，同属本次
                // 范围。几何沿用原值（盒高 48 = `PetSizes.controlMedium`、字号
                // `PetType.mainButton`），圆角并入规范的 [PetRadius.control]；
                // M3 按钮没有按压缩放，故 `feedback: none`。
                child: PetPrimaryActionButton(
                  label: messages.gotItLabel,
                  onTap: () => Navigator.pop(sheetContext),
                  height: 48,
                  fontSize: PetTextSize.button,
                  feedback: PetPressFeedback.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 终结（finish）一笔 StoreKit 交易；时机严格由 Dart 在服务端结算后控制。
  /// 交易终结实现已收敛到编排器（[ServicePurchaseControllerNotifier.finishApple]）。
  Future<void> _finishIapTransaction(String? transactionId) =>
      _purchaseController.finishApple(transactionId);

  Future<void> _confirmLogout() async {
    // 用户口径 2026-10-26：「点击退出登录的弹窗使用这个，注意里面的文案和按钮要针对
    // 白色卡片位置、大小适配一下」——原来那张纯白卡确认弹窗换成**猫狗探头告示牌**
    // 插画弹窗（与「申请注销账号」那张共用同一套牌面版式，见 `LogoutConfirmDialog`）。
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => LogoutConfirmDialog(
            key: const ValueKey('profile-logout-dialog'),
            title: _messages.logoutConfirmTitle,
            message: _messages.logoutConfirmCopy,
            cancelLabel: _messages.cancelLabel,
            confirmLabel: _messages.confirmLogoutLabel,
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    await _endAccountSession(deactivate: false);
  }

  Future<void> _confirmDeactivation() async {
    // 用户口径 2026-10-26：注销的二次确认换成微笑猫狗趴白色告示牌的插画弹窗
    // （删除地址仍走共享的暖风确认弹窗 `_confirm`）。
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => DeactivationConfirmDialog(
        key: const ValueKey('profile-deactivation-dialog'),
        title: _messages.deactivationConfirmTitle,
        message: _messages.deactivationConfirmCopy,
        cancelLabel: _messages.cancelLabel,
        confirmLabel: _messages.confirmDeactivationLabel,
      ),
    );
    if (accepted != true || !mounted) return;
    await _endAccountSession(deactivate: true);
  }

  /// 注销成功后本地全量清理的预算：超时也继续回欢迎页，后台协程继续尽力清理。
  static const Duration _deactivatedAccountPurgeBudget = Duration(seconds: 2);

  Future<void> _endAccountSession({required bool deactivate}) async {
    if (_accountActionInFlight) return;

    // `/auth` 路由会重置会话，注销成功后这些值就拿不到了：请求前先捕获当前账号
    // 手机号与宠物列表，供成功后的本地全量清理使用。
    final accountPhone = deactivate ? ref.read(accountPhoneProvider) : null;
    var deactivatedAccountId = deactivate
        ? ref.read(careArchiveAccountIdProvider).value
        : null;
    if (deactivate && deactivatedAccountId == null) {
      try {
        deactivatedAccountId = await ref.read(
          careArchiveAccountIdProvider.future,
        );
      } on Object {
        // 读不到账号 id 时仍允许注销；已有的本机清理流程继续执行。
      }
    }
    final deactivatedPets = deactivate
        ? List<HomePet>.of(ref.read(homePetsProvider))
        : const <HomePet>[];

    final repository = ref.read(authRepositoryProvider)!;
    final result = await _pageActionController.endAccountSession(
      deactivate: deactivate,
      repository: repository,
      // 成功回调在「提交中」窗口内执行：本地清理期间 loading 不消失、不能重复点。
      afterSucceeded: deactivate
          ? () => _purgeDeactivatedAccountLocally(
              accountPhone: accountPhone,
              accountId: deactivatedAccountId,
              pets: deactivatedPets,
            )
          : null,
    );
    if (!mounted || result == null) return;
    switch (result) {
      case AuthActionSucceeded():
        // 照护日历本地通知立即撤销；本机数据按账号保留（注销已由
        // afterSucceeded 清理），并在退出后把内存态重置，避免下个账号复用。
        unawaited(
          ref.read(careArchiveNotificationSchedulerProvider).cancelAll(),
        );
        ref.read(careNotificationLinkProvider.notifier).take();
        ref.invalidate(careArchiveAccountIdProvider);
        ref.invalidate(careArchiveProvider);
        ref.invalidate(careNotificationStatusProvider);
        // 主动退出 / 注销都是「完成」而不是「会话失效」：给一条完成提示，退出后
        // 在途请求的 401 也不会再走「登录已过期」弹窗（见
        // `auth/authenticated_api_client.dart` 的上报条件）。
        //
        // 2026-11-10 用户口径（逐字）：「注销成功，退出登录注册欢迎页的时候，应该要有
        // 页面中间的 toast 提示呀。提示：注销成功」——注销原来不弹提示（只有退出登录
        // 弹「已退出登录」），两条路都回同一个欢迎页，这里按 `deactivate` 取各自文案，
        // 统一走 `showFurballToast` 的屏幕居中卡片，路由切走也仍挂在根 Overlay 上。
        _showToast(
          deactivate ? _messages.deactivatedToast : _messages.loggedOutToast,
          // 既有口径（用户 2026-11-10）：这条完成提示要跟到登录/注册欢迎页。
          // 2026-12-03 用户明确「退出登录/注销先不管」，因此显式标记为跨路由
          // 例外；新代码不要再扩大 app 归属的使用面。
          ownership: FurballToastOwnership.app,
        );
        Navigator.of(context).pushNamedAndRemoveUntil('/auth', (_) => false);
        return;
      case AuthActionFailed(:final failure):
        final presentation = ref.read(authMessagesProvider).present(failure);
        if (presentation.showToast && presentation.message.isNotEmpty) {
          _showToast(presentation.message);
        }
        return;
    }
  }

  /// 注销成功后的本机收尾（只在 `deactivate == true` 且服务端成功后调用）。
  ///
  /// 总预算 [_deactivatedAccountPurgeBudget]：超时也先回欢迎页，底层 Future 继续
  /// 尽力清理；任何失败只记日志，绝不把异常抛给用户或阻断跳转。
  Future<void> _purgeDeactivatedAccountLocally({
    required String? accountPhone,
    required String? accountId,
    required List<HomePet> pets,
  }) async {
    final purge = _runDeactivatedAccountPurge(
      accountPhone: accountPhone,
      accountId: accountId,
      pets: pets,
    );
    try {
      await purge.timeout(_deactivatedAccountPurgeBudget);
    } on TimeoutException {
      appLog(
        'Account local purge exceeded '
        '${_deactivatedAccountPurgeBudget.inSeconds}s; continuing in background',
      );
      unawaited(
        purge.catchError((Object error) {
          appLog('Account local purge background failure: $error');
        }),
      );
    } on Object catch (error) {
      appLog('Account local purge failed: $error');
    }
  }

  /// 内存态 → 宠物 / 照护数据（并行），依次收口。
  ///
  /// 依赖在第一个 `await` 之前全部取好：即使预算超时后页面已被 `/auth` 替换，
  /// 后台协程也不会再去碰已销毁的 `ref`。
  Future<void> _runDeactivatedAccountPurge({
    required String? accountPhone,
    required String? accountId,
    required List<HomePet> pets,
  }) async {
    // 1. 内存态：别让旧账号的宠物选择 / 预取结果被下一个账号复用。
    ref.read(profileSelectedPetProvider.notifier).set(null);
    ref.read(petHandoffProvider.notifier).set(null);
    ref.read(homeInitialPetProvider.notifier).take();
    ref.read(homePreloadedPetProvider.notifier).take();
    ref.read(homePreloadedPetsProvider.notifier).take();
    // prefs 清了，内存态也要一起失效，否则界面还会按旧宠物显示统计 / 红点。
    ref.invalidate(homePetLikeStatsProvider);
    ref.invalidate(homePetInteractionRewardProvider);

    // 2. 宠物与照护本地数据互不依赖，并行尽力执行；任一条失败只记日志。
    final cleaner = ref.read(petLocalCacheCleanerProvider);
    final careArchiveNotifier = ref.read(careArchiveProvider.notifier);

    final purgePets = cleaner
        .purgeAllForAccount(
          accountPhone: accountPhone,
          currentPets: <({String petId, String? avatarUrl})>[
            for (final pet in pets)
              (petId: pet.petId, avatarUrl: pet.avatarUrl),
          ],
        )
        .catchError((Object error) {
          appLog('Account local purge cleaner failed: $error');
        });
    final purgeCareArchive = accountId == null
        ? Future<void>.value()
        : careArchiveNotifier.purgeAccount(accountId).catchError((
            Object error,
          ) {
            appLog('Account local purge care archive failed: $error');
          });
    await Future.wait<void>(<Future<void>>[purgePets, purgeCareArchive]);
  }

  /// 二次确认弹窗（注销账号 / 删除地址共用）。
  ///
  /// 走全 App 统一的暖风确认弹窗 [showFurballConfirmDialog]：圆角 / 底色 / 阴影 /
  /// 字号全部来自 token，危险操作给 `danger: true`（删除图标 + 珊瑚主按钮），与
  /// 余额不足、协议、会话过期、退出登录那些弹窗是同一族。
  ///
  /// 2026-09-30 用户反馈「确认注销的弹窗样式不对」：这里原先是 Material 默认的
  /// `AlertDialog`（默认字号、默认按钮，连 `_messages.cancelLabel` 之外都是框架样式），
  /// 与 App 其它弹窗不是一套；改成共享弹窗后注销与删除地址一起收敛。
  Future<bool> _confirm({
    required String title,
    required String copy,
    required String confirmLabel,
  }) {
    return showFurballConfirmDialog(
      context,
      title: title,
      message: copy,
      cancelLabel: _messages.cancelLabel,
      confirmLabel: confirmLabel,
      danger: true,
      dialogKey: const ValueKey('profile-confirm-dialog'),
      confirmKey: const ValueKey('profile-confirm-dialog-confirm'),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 服务法币购买编排器的提示通道：notice 的 token 单调递增，只在真正产生新
    // 提示时弹一次气泡（不能用 message 去重，同一文案可能连续出现两次）。
    ref.listen(
      servicePurchaseControllerProvider.select((state) => state.notice?.token),
      (previous, next) {
        if (next == null || next == previous) return;
        final message = ref
            .read(servicePurchaseControllerProvider)
            .notice
            ?.message;
        if (message == null || message.isEmpty) return;
        _showToast(message);
      },
    );
    final selectedPet = _selectedPet;
    // 内嵌到主 Tab 外壳时底部导航由外壳渲染，本页不监听 Tab 变化，
    // 避免切 Tab 时整页重建。
    final selectedTab = widget.tabShellBridge == null
        ? ref.watch(selectedTabProvider)
        : 0;
    // 页面外壳只消费 `surface` 与两个提交标志：改成记录 select（Dart 记录是
    // 结构相等），会员套餐选择/充值档位/表单编辑/返回栈等 state 写入不再重建
    // 4000+ 行的页面外壳；`ProfilePageState` 其余 18 个字段变化只影响对应子树。
    // 注：记录字段名与原 state 字段名一致，页面内既有 `pageState.xxx` 用法保持不变；
    // 若将来页面外壳需要更多字段，漏加会在编译期直接报错（不会静默不更新）。
    final pageState = ref.watch(
      profilePageStateProvider(_entry).select(profileShellStateOf),
    );
    final pageAction = ref.watch(
      profilePageActionStateProvider.select(profileShellActionOf),
    );
    // §4 P1-2 第一步：profileData / profileMembership / profileTransactions /
    // profileMembershipPurchase 四个会话级状态不再在页面顶层整对象 watch——
    // 它们的订阅下沉到显示数据的子树（_ProfileDataScope：surface 与会员浮层），
    // 数据小字段变化只重建对应子树，页面外壳（背景/导航/返回栈）不再整页重建。
    final isMain = pageState.surface == _ProfileSurface.main;
    final hasMembershipOverlay = _membershipOverlay != null;
    // 品种选择器是详情页内部的一层，且只在详情面挂着时有效。
    final hasBreedPickerOverlay =
        _petBreedPickerOpen && pageState.surface == _ProfileSurface.petDetail;
    final page = ProfileTextScaleScope(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        child: Scaffold(
          extendBody: isMain,
          extendBodyBehindAppBar: true,
          backgroundColor: Colors.transparent,
          // 2026-11-23 用户口径（逐字）：「还是感觉在毛球详情页面拉起键盘，关闭键盘有点卡呀，
          // 跟帮助与反馈页面不一样」——真机 gfxinfo 实测两页掉帧比例一致（都是 43%，
          // 属系统输入法动画本身），差别在**观感**：详情页内容比键盘高，Scaffold 压矮 body
          // 时滚动视口每帧都在变，卡片跟着位移/夹紧，看着像卡；帮助页内容矮、几乎不动。
          // 这里让详情页**不随键盘压矮**（键盘直接盖上来，内容一帧都不动，与帮助页观感一致）；
          // 昵称输入框在页面上半部，仍不会被键盘挡住。
          resizeToAvoidBottomInset: _surface != _ProfileSurface.petDetail,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final shellWidth = math.min(
                constraints.maxWidth,
                PetLayout.contentMaxWidth,
              );
              final safeTop = MediaQuery.paddingOf(context).top;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              return Center(
                child: SizedBox(
                  key: const ValueKey('profile-page'),
                  width: shellWidth,
                  height: constraints.maxHeight,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        // 页面底与「设备」页同一张：草坪插画高斯模糊 + 暖白蒙层
                        // （用户口径 2026-10-15：「毛球小屋、福利中心、我
                        // 都换成跟设备页面一样的页面背景」）。
                        //
                        // 2026-10-28 用户口径（逐字）：「怎么修改昵称弹窗出来，把页面
                        // 背景图片顶上去了」——背景原来跟着 Scaffold body 的
                        // `constraints.maxHeight` 走，键盘一弹 body 被压、背景跟着缩上去。
                        // 这里用 [OverflowBox] 把它钉成**屏幕高**（顶部对齐、多出来的部分
                        // 被 Stack 裁掉），键盘怎么弹背景都不动。
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: MediaQuery.sizeOf(context).height,
                          maxHeight: MediaQuery.sizeOf(context).height,
                          child: const PetIllustrationBackground(
                            key: ValueKey('profile-background'),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: _ProfileSurfaceSwitcher(
                          surface: pageState.surface,
                          depth: _surfaceHistory.length,
                          builder: (surface) => _buildSurface(
                            surface: surface,
                            safeTop: safeTop,
                            safeBottom: safeBottom,
                            petUpdateSubmitting: pageAction.petUpdateSubmitting,
                            feedbackSubmitting: pageAction.feedbackSubmitting,
                          ),
                        ),
                      ),
                      if (hasMembershipOverlay)
                        Positioned.fill(
                          child: _ProfileSurfaceStateScope(
                            entry: _entry,
                            builder: (context) => _ProfileDataScope(
                              // 会员购买浮层：会员中心/档期 + 购买流程 + StoreKit 价格。
                              dataSurface: ProfileDataSurface.membershipOverlay,
                              watchIap: true,
                              builder: (context) => _buildMembershipOverlay(
                                safeTop: safeTop,
                                safeBottom: safeBottom,
                              ),
                            ),
                          ),
                        ),
                      if (widget.tabShellBridge == null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Offstage(
                            // 二级功能面打开时仅隐藏导航栏而不卸载，保留其选中态与
                            // 动画进度，避免返回我的主页时重放入场动画。
                            offstage: !isMain,
                            child: PetBottomNav(
                              key: const ValueKey('profile-bottom-nav'),
                              // 我的页本身即「我的」Tab：入场起点固定为当前 Tab，
                              // 不再按进入前的 Tab（如毛球小屋）重放入场动画。
                              entryIndex: selectedTab,
                              petName:
                                  selectedPet?.name ??
                                  _messages.speciesPetLabel,
                              petImage:
                                  selectedPet?.image ??
                                  PetAssets.newUserNavPets,
                              petImageUrl: selectedPet?.networkImageUrl,
                              htmlHomeStyle: true,
                              dockedStyle: true,
                              pairAvatarStyle: true,
                              selectedIndex: selectedTab,
                              onSelected: _onNavSelected,
                            ),
                          ),
                        ),
                      // 品种选择器放最上层（与建档页一样整页盖住）：它自带返回键，
                      // 系统返回也先关它（见下方 `PopScope`）。
                      if (hasBreedPickerOverlay)
                        Positioned.fill(child: _buildPetBreedPicker()),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    if (widget.tabShellBridge != null) return page;
    // 独立路由时：非主表面（含直接打开的增购毛球/我的订单/会员等根页面）不允许
    // 系统返回直接 pop——它与页内返回键必须同一语义，先走 [_back]：整页根页面在
    // pop 前经 _restoreSourceTabBeforePop 把主 Tab 外壳复位到来源 Tab，否则外壳
    // 停在独立页入场时置的「我的」Tab，返回露出的将是错误的 Tab 内容（如从福利
    // 中心进入增购毛球后系统返回应回到福利中心而非毛球小屋/我的）。
    return PopScope(
      canPop: !hasMembershipOverlay && !hasBreedPickerOverlay && isMain,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (hasMembershipOverlay) {
          _closeMembershipOverlay();
        } else if (hasBreedPickerOverlay) {
          // 系统返回先关页内的品种选择器，再轮到「上一层表面 / 退出整页」——
          // 与页内返回键逐层收口同一语义（AGENTS §35）。
          _closePetBreedPicker();
        } else if (!isMain) {
          _back();
        }
      },
      child: page,
    );
  }

  /// 详情页的「物种与品种」整页选择器：**与建档页是同一个组件、同一份目录**，
  /// 文案走 [FirstUseMessageCatalog]（该组件自己的文案目录，按当前语言取）。
  ///
  /// `species` 把列表收窄到**当前宠物物种**：产品口径（2026-10-19）不允许跨物种修改，
  /// 服务端对物种不一致的请求直接 400，所以详情页不给用户选到会被拒的那些行
  /// （建档页不传该字段，仍可自由选狗或猫）。**例外（也是唯一的放开口）**：宠物物种
  /// 未确权时传 `null`，狗 + 猫全量可选，用于给存量宠物补一次物种（见
  /// [_petBreedPickerSpeciesFilter] 与核对单 §三.1）。
  Widget _buildPetBreedPicker() {
    return PetBreedPickerPage(
      messages: FirstUseMessageCatalog(_messages.language),
      safeTop: MediaQuery.paddingOf(context).top,
      safeBottom: MediaQuery.paddingOf(context).bottom,
      petType: _editingPetTypeLabel,
      species: _petBreedPickerSpeciesFilter,
      selectedBreed: _editingPetBreed ?? '',
      onBack: _closePetBreedPicker,
      onSelected: _onPetBreedSelected,
    );
  }

  Widget _buildMain({required double safeTop, required double safeBottom}) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: safeTop + 76,
          bottom: 0,
          child: CustomScrollView(
            key: const PageStorageKey('profile-scroll'),
            controller: _scrollController,
            primary: false,
            // 2026-11-17：与毛球小屋同一口径（`Clip.hardEdge`）。原先这里是
            // `Clip.none`，靠上面那条 `PetTopSolidSurface` 实面盖住 iOS 回弹时
            // 窜到状态栏里的卡片；那条实面已经并回页面底，改由视口自己裁掉——
            // 否则往上回弹时首屏卡片会跑到状态栏上。卡片四周留白（左右 20 / 顶 9 /
            // 底部留出悬浮底栏与安全区）都大于落影半径，裁不到正常态的落影。
            clipBehavior: Clip.hardEdge,
            slivers: [
              SliverPadding(
                // 列表顶距 **9**：统一页头高 76，设置（/ 收货地址）按钮 40 在行内垂直
                // 居中 ⇒ 按钮下边缘距顶栏下沿 18dp；列表再补 9，首卡（账户摘要卡）与
                // 按钮下边缘仍是用户口径 2026-10-14 的 27dp，与毛球小屋首卡同档。
                padding: EdgeInsets.fromLTRB(
                  20,
                  9,
                  20,
                  PetSizes.bottomNavigationFloatingExtent +
                      PetSizes.dockedBottomNavigationClearance +
                      safeBottom,
                ),
                sliver: SliverList.list(
                  // 每个模块的尾随间距贴在模块自己底部：原来独立的 `SizedBox`
                  // 换成同值的尾随 `Padding`，版式数值一字未改。
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: ProfileAccountSummaryCard(
                        balance: _balance,
                        membership: _membershipState,
                        membershipLoaded: _membershipLoaded,
                        messages: _messages,
                        onTap: () => _open(_ProfileSurface.membership),
                      ),
                    ),
                    // 2026-11-19 用户口径（逐字）：「注意我的页面的每个大卡片之间的间距大小
                    // 都一样」——整列大卡片的尾随间距统一到 **14dp**（原先混着 14 / 22 / 20：
                    // 宠物卡后是 22、邀请卡后 22、订单宫格后 20，读起来一段松一段紧）。
                    // 14 是列表里原本就最常见的一档，也与首卡到「我的毛球」卡一致。
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: PetEntry(
                        pets: _profilePets,
                        messages: _messages,
                        onTap: _profilePets.isEmpty
                            ? _showPetEntryChoice
                            : () => _open(_ProfileSurface.pets),
                        renewal: _petAvatarRenewal,
                      ),
                    ),
                    // 宠物档案 / 照护日历：与毛球小屋同一组同级入口卡；
                    // 两个入口点提供同一对同尺寸卡片，不改四个底部主 Tab。
                    const Padding(
                      padding: EdgeInsets.only(bottom: 14),
                      child: HomeArchiveCalendarEntries(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: ProfileAccountCard(
                        messages: _messages,
                        nickname: _nickname,
                        onEditNickname: _editNickname,
                        onSecurity: () => _open(_ProfileSurface.security),
                        onDeactivation: () =>
                            _open(_ProfileSurface.deactivation),
                        onLogout: _confirmLogout,
                      ),
                    ),
                    ProfileServicesCard(
                      onOrders: () => _open(_ProfileSurface.orders),
                      orderLabel: _messages.myOrdersTitle,
                      onHelp: () => _open(_ProfileSurface.help),
                      onAbout: () => _open(_ProfileSurface.about),
                      // 2026-11-19 用户口径（逐字）：「我用线上的了，请你把登录、注册和
                      // 我的页面的所有客户端写死的协议页面改为调用线上的这两个h5」——
                      // 这两行不再切页内 surface（原 `_legalPage` + 内置长文本），改为
                      // App 内 WebView 打开线上《用户协议》/《隐私政策》。
                      onAgreement: () =>
                          _openClientLegalH5(userAgreement: true),
                      onPrivacy: () => _openClientLegalH5(userAgreement: false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // 状态栏那一条不再单独挂一层 `PetTopSolidSurface`（2026-11-17）：它铺的是
        // 「按视口对齐的同一张底」，与上面那张 `PetIllustrationBackground`
        // （`Positioned.fill`）逐像素重合；列表从 `safeTop + 76` 起排，滚动内容进不到
        // 这条带子里。删掉后本页从两张整屏模糊降到一张。
        Positioned(
          left: 0,
          right: 0,
          top: safeTop,
          child: ProfileHeaderBar(
            nickname: _nickname,
            messages: _messages,
            onAddress: () => _open(_ProfileSurface.addresses),
          ),
        ),
      ],
    );
  }

  /// 当前「我的」表面的构建入口（主表面 / 二级面二选一）。
  ///
  /// [surface] 由 [_ProfileSurfaceSwitcher] 逐层捕获并原样传进来，而不是在构建时
  /// 再读页面当前的 `_surface`：切换转场期间上一层还在树上滑出，它被重建时必须
  /// 仍按**自己的** surface 出内容，否则出场那一层会变成新面的复制品。
  Widget _buildSurface({
    required _ProfileSurface surface,
    required double safeTop,
    required double safeBottom,
    required bool petUpdateSubmitting,
    required bool feedbackSubmitting,
  }) {
    return FurballToastScope(
      key: ValueKey(surface),
      child: _ProfileSurfaceStateScope(
        entry: _entry,
        builder: (context) => surface == _ProfileSurface.main
            ? _ProfileDataScope(
                // 主页只消费余额/任务中心与会员中心/档期：字段级 select，
                // 且不订阅台账 / 会员购买流程（见 [watchProfileMainSurface]）。
                dataSurface: ProfileDataSurface.main,
                builder: (context) =>
                    _buildMain(safeTop: safeTop, safeBottom: safeBottom),
              )
            : _ProfileDataScope(
                // §4 P1-1 收口：二级面按各自消费面订阅（设置等纯内容面零订阅）；
                // StoreKit 价格按当前 surface 追加。
                dataSurface: profileDataSurfaceOf(surface),
                watchIap: surface == _ProfileSurface.membership,
                builder: (context) => _buildUtility(
                  surface: surface,
                  safeTop: safeTop,
                  safeBottom: safeBottom,
                  petUpdateSubmitting: petUpdateSubmitting,
                  feedbackSubmitting: feedbackSubmitting,
                ),
              ),
      ),
    );
  }

  Widget _buildUtility({
    required _ProfileSurface surface,
    required double safeTop,
    required double safeBottom,
    required bool petUpdateSubmitting,
    required bool feedbackSubmitting,
  }) {
    return switch (surface) {
      _ProfileSurface.addresses => _addressBookPage(safeTop, safeBottom),
      _ProfileSurface.addressEditor => _addressEditorPage(safeTop, safeBottom),
      _ProfileSurface.security => _securityPage(safeTop, safeBottom),
      _ProfileSurface.password => _passwordPage(safeTop, safeBottom),
      _ProfileSurface.deactivation => _deactivationPage(safeTop, safeBottom),
      _ProfileSurface.membership => _membershipPage(safeTop, safeBottom),
      _ProfileSurface.orders => _ordersPage(safeTop, safeBottom),
      _ProfileSurface.orderDetail => _orderDetailPage(safeTop, safeBottom),
      _ProfileSurface.pets => _petsPage(safeTop, safeBottom),
      _ProfileSurface.petDetail => _petDetailPage(
        safeTop,
        safeBottom,
        submitting: petUpdateSubmitting,
      ),
      _ProfileSurface.help => _helpPage(
        safeTop,
        safeBottom,
        submitting: feedbackSubmitting,
      ),
      _ProfileSurface.about => _aboutPage(safeTop, safeBottom),
      _ProfileSurface.userAgreement => _legalPage(
        safeTop,
        safeBottom,
        userAgreement: true,
      ),
      _ProfileSurface.privacyPolicy => _legalPage(
        safeTop,
        safeBottom,
        userAgreement: false,
      ),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _addressBookPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: _messages.shippingAddressTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      action: _messages.addAddressAction,
      onAction: _openAddressEditor,
      child: AddressBookList(
        onCreate: _openAddressEditor,
        onEdit: (entry) => _openAddressEditor(id: entry.id),
        onDelete: _confirmDeleteAddress,
        onSetDefault: _setDefaultAddress,
      ),
    );
  }

  Widget _addressEditorPage(double safeTop, double safeBottom) {
    final editingId = _pageState.editingAddressId;
    final initial = _addressForEditing(editingId);
    if (editingId != null && initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _back();
      });
      return const SizedBox.shrink();
    }
    return ProfileUtilityPage(
      title: initial == null
          ? _messages.addAddressButton
          : _messages.editAddressTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      footerHeight: 84,
      footer: BottomActionFooter(
        safeBottom: safeBottom,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
          // 用户口径 2026-10-15）：原 M3 `FilledButton` 自写的 0xFF4397F7 平底
          // 换掉。几何沿用原值（盒高 50、字号 14、字重 w900、16dp 圆角本就是
          // [PetRadius.control]）；M3 按钮没有按压缩放故 `feedback: none`。
          child: PetPrimaryActionButton(
            key: const ValueKey('profile-address-save'),
            label: _messages.saveAddressLabel,
            onTap: _saveAddress,
            height: 50,
            fontSize: PetTextSize.body,
            fontWeight: PetTextWeight.heavy,
            semanticLabel: _messages.saveAddressLabel,
            feedback: PetPressFeedback.none,
          ),
        ),
      ),
      child: AddressEditorCard(
        key: _addressEditorKey,
        initial: initial,
        messages: _messages,
      ),
    );
  }

  AddressBookEntry? _addressForEditing(String? id) {
    if (id == null) return null;
    for (final entry in ref.read(addressBookStateProvider).entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  void _openAddressEditor({String? id}) {
    _open(_ProfileSurface.addressEditor, () {
      _pageController.setEditingAddressId(id);
    });
  }

  void _saveAddress() {
    final draft = _addressEditorKey.currentState?.save();
    if (draft == null) return;
    final notifier = ref.read(addressBookStateProvider.notifier);
    final editingId = _pageState.editingAddressId;
    if (editingId == null) {
      notifier.addAddress(draft);
    } else {
      notifier.updateAddress(id: editingId, draft: draft);
    }
    // 地址列表/选中态已经更新，返回上一层即确认；不再跨 surface 弹 toast。
    _back();
  }

  void _setDefaultAddress(AddressBookEntry entry) {
    ref.read(addressBookStateProvider.notifier).setDefaultAddress(entry.id);
    _showToast(_messages.defaultAddressSetToast);
  }

  Future<void> _confirmDeleteAddress(AddressBookEntry entry) async {
    final confirmed = await _confirm(
      title: _messages.deleteAddressTitle,
      copy: _messages.deleteAddressCopy(entry.name),
      confirmLabel: _messages.deleteLabel,
    );
    if (!confirmed || !mounted) return;
    ref.read(addressBookStateProvider.notifier).deleteAddress(entry.id);
    _showToast(_messages.addressDeletedToast);
  }

  Widget _securityPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: _messages.accountSecurityLabel,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      // 内容首行从标题栏下 12 起（用户口径 2026-10-14：「点账号与安全感觉往下面
      // 移动了一些，应该跟修改昵称 / 账号与安全那两行保持一致」）。
      topInset: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 用户口径 2026-10-26：「删除账号与安全页面顶部的账号安全整个模块」——
          // 原来的 ProfileStatusHero（标题 + 描述 + 安全状态）整块下线。
          // 2026-10-30 用户口径：「账号与安全页面也是，删除账号信息」——分组标题
          // 「账号信息」也整条下线，卡片直接从 topInset 12 开始。
          ProfileSettingsGroup(
            children: [
              ProfileSettingsTile(
                // 2026-10-26 用户口径（附 `icon-phone.png`）：手机号那行换成成品贴纸
                // （奶油手机壳 + 蓝屏 + 白听筒）。
                leading: const ProfileSettingsStickerIcon(
                  PetAssets.profilePhoneIcon,
                ),
                title: _messages.phoneShortLabel,
                // 2026-11-12 用户口径（逐字）：「账户与安全页面的副标题也要去掉」。
                value: _maskedPhone,
                showChevron: false,
                semanticLabel: '${_messages.phoneShortLabel}，$_maskedPhone',
              ),
              ProfileSettingsTile(
                key: const ValueKey('profile-open-password'),
                // 2026-10-26 用户口径（附 `icon-lock.png`）：修改密码那行换成成品贴纸
                // （黄挂锁 + 珊瑚铅笔）。
                leading: const ProfileSettingsStickerIcon(
                  PetAssets.profilePasswordIcon,
                ),
                title: _messages.changePasswordLabel,
                value: _messages.passwordSetDetail,
                onTap: () => _open(_ProfileSurface.password),
                semanticLabel:
                    '${_messages.changePasswordLabel}，'
                    '${_messages.passwordSetDetail}',
              ),
            ],
          ),
          // 用户口径 2026-10-26：「删除账号与安全页面底部的验证码不要告诉任何人那个模块」。
        ],
      ),
    );
  }

  Widget _passwordPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: _messages.resetPasswordTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      child: PasswordResetCard(
        key: _passwordResetKey,
        maskedPhone: _maskedPhone,
        repository: _accountRepository ?? ref.read(authRepositoryProvider)!,
        messages: ref.read(authMessagesProvider),
        profileMessages: _messages,
        onNotice: _showToast,
        onFailure: _presentAccountFailure,
        onSaved: () {
          if (!mounted) return;
          unawaited(
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil('/auth', (_) => false),
          );
        },
      ),
    );
  }

  Widget _deactivationPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: _messages.deactivationRowLabel,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      // 底部模块 = 主按钮 + 协议勾选（用户口径 2026-10-15）：原先勾选行跟在正文
      // 最后一段下面，现挪到「申请注销账号」按钮**下面**，所以基准高度由 84
      // （14 + 按钮 50 + 20）加到 148（再让出一行 `CheckboxListTile` 的 56 加
      // 8 的间隙）；同时底部模块改**顶部圆角**并去掉上边缘那条灰线。
      footerHeight: 148,
      footer: BottomActionFooter(
        safeBottom: safeBottom,
        height: 148,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PetRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              width: double.infinity,
              height: 50,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
              // 用户口径 2026-10-15）：原 M3 `FilledButton` 自写的 0xFFD5654B 品牌红
              // 平底换掉。几何沿用原值（盒高 50、字号 `PetType.mainButton`）；未勾选
              // 协议时原来的置灰改为共享按钮 `onTap: null` 的米白禁用口径，M3 按钮
              // 没有按压缩放故 `feedback: none`。
              child: PetPrimaryActionButton(
                key: const ValueKey('profile-deactivation-submit'),
                label: _messages.deactivationApplyLabel,
                // 2026-11-19 用户口径（逐字）：「申请注销账号按钮就是红色的，然后没有
                // 勾选 点击后就是页面中间的 toast 提示需要去勾选」——按钮**恒为珊瑚
                // 主行动**（不再在未勾选时变白卡/禁用），未勾选点击只弹中间 toast。
                onTap: _deactivationAccepted
                    ? _confirmDeactivation
                    : _showDeactivationAgreementToast,
                height: 50,
                fontSize: PetTextSize.button,
                feedback: PetPressFeedback.none,
                tone: PetSolidActionTone.primary,
              ),
            ),
            CheckboxListTile(
              key: const ValueKey('profile-deactivation-agreement'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _deactivationAccepted,
              activeColor: const Color(0xFF4397F7),
              title: Text(
                _messages.deactivationAcknowledgeLabel,
                style: const TextStyle(fontSize: PetTextSize.caption),
              ),
              onChanged: (value) {
                _pageController.setDeactivationAccepted(value ?? false);
              },
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoticeCard(
            title: _messages.deactivationNoticeHeadline,
            copy: _messages.deactivationIrreversibleCopy,
            // 与设置里「注销账号」入口同一枚贴纸（用户口径 2026-10-26）。
            imageAsset: PetAssets.profileDeactivateIcon,
          ),
          const SizedBox(height: 14),
          DeactivationNotice(messages: _messages),
        ],
      ),
    );
  }

  Widget _membershipPage(double safeTop, double safeBottom) {
    final visiblePlan = _visibleSelectedPlan;
    final selectedPriceMinor = visiblePlan == 'free'
        ? null
        : _membershipPlanFor(visiblePlan, _billingCycle)?.priceMinor;
    // 权益卡底部提示（参考图「提升至 V6 享…」那一行）：按**正在看的档位**取下一档，
    // 有下一档数据就带上它的一项具体权益，没有就退回通用文案；已在最高档则提示到底。
    final nextTierId = profileMembershipNextTier(visiblePlan);
    final nextTierLabel = nextTierId == null
        ? null
        : profileMembershipTierLabel(nextTierId, _messages);
    final nextTierPlan = nextTierId == null
        ? null
        : _membershipPlanFor(nextTierId, _billingCycle);
    final upgradeHint = nextTierId == null
        ? _messages.tierTopLevelHint
        : nextTierPlan == null
        ? _messages.tierUpgradeHint(nextTierLabel!)
        : _messages.tierUpgradeHintWithBenefit(
            nextTierLabel!,
            _messages.furballsPerMonth('${nextTierPlan.monthlyPoints}'),
          );
    return ProfileUtilityPage(
      title: _messages.membershipCenterTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      // 2026-11-19 用户口径（逐字）：「删除铲屎官中心右上角的标题右边的毛球按钮入口」——
      // 原顶栏右侧那枚余额胶囊（`PetPointsBalanceCapsule`，2026-10-20 与毛球小屋同一套）
      // 整块下线；「我的毛球」入口改挂到「我的」页铲屎官中心那一张卡下面。
      // 2026-10-27 用户口径：「铲屎官中心的页面背景也使用统一的图片➕模糊效果的背景」——
      // 原来这里铺的是按档位变色的一套会员专属纹理（`ProfileMembershipBackgroundPattern`：
      // 白金金 / 钻石蓝…），与设备页 / 毛球小屋 / 我的其它二级页的草坪插画模糊底不一致。
      // 现在统一走全 App 唯一那份 `PetAppBackground`（插画 + 高斯模糊 + 暖白蒙层）。
      background: const PetAppBackground(),
      // iOS 白名单账号的会员页脚额外展示「恢复购买」，高度随之增加（其他账号布局不变）。
      // 页脚保持 76 / 106——按钮那层珊瑚柔影（`PetFlatButtons.primaryShadowFooter`，
      // 向下 10 / blur 22 + 四周 14 弥散）落在页脚内，不靠加高页脚换投影空间。
      footerHeight: visiblePlan == 'free'
          ? 0
          : (_membershipAppleExclusive ? 106 : 76),
      footer: visiblePlan == 'free'
          ? null
          : ProfileMembershipPrimaryFooter(
              safeBottom: safeBottom,
              planId: visiblePlan,
              cycle: _billingCycle,
              priceMinor: selectedPriceMinor,
              intent: _membershipRelation(visiblePlan),
              messages: _messages,
              // 兜底目录/价格未就绪时也必须可点：点击时先补拉一次会员目录再继续，
              // 而不是留一个「点了没反应」的死按钮（见 _handleMembershipPrimaryAction）。
              onTap: _handleMembershipPrimaryAction,
              onRestore: _membershipAppleExclusive
                  ? _restoreMembershipPurchases
                  : null,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileMembershipHero(
            viewingTier: visiblePlan,
            membership: _membershipState,
            messages: _messages,
          ),
          const SizedBox(height: 14),
          ProfileMembershipTierProgress(
            currentTier: _membershipState?.planId ?? 'free',
            messages: _messages,
          ),
          const SizedBox(height: 16),
          ProfileMembershipTierTabs(
            value: visiblePlan,
            currentTier: _membershipState?.planId ?? 'free',
            messages: _messages,
            onChanged: _selectMembershipPlan,
          ),
          const SizedBox(height: 12),
          ProfileMembershipTierPager(
            value: visiblePlan,
            onChanged: _selectMembershipPlan,
            // 权益卡从「两行三列网格」收敛成一排图标 + 升级提示，卡高随之下降。
            height: 240,
            itemBuilder: (context, tierId) => Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: ProfileMembershipSelectedBenefits(
                tierId: tierId,
                plan: tierId == 'free'
                    ? null
                    : _membershipPlanFor(tierId, _billingCycle),
                messages: _messages,
                upgradeHint: upgradeHint,
                onBenefitTap: _showBenefitInfo,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 会员中心全部套餐的 StoreKit 商品 ID → displayPrice 映射（iOS 白名单账号用）。
  /// 响应式订阅由外层 _ProfileDataScope(watchIap) 承担，本方法只读当前值。
  Map<String, String> _applePriceById() {
    final products = _membershipAppleExclusive
        ? ref.read(iapProductsProvider).products
        : const <String, IapProduct>{};
    final result = <String, String>{};
    for (final plan
        in _membershipCenter?.plans ?? const <OrdersMembershipPlan>[]) {
      final productId = plan.appleProductId;
      if (productId == null || productId.isEmpty) continue;
      final price = products[productId]?.displayPrice;
      if (price != null && price.isNotEmpty) result[productId] = price;
    }
    return result;
  }

  /// 「选择套餐」页（购买流程第一步）。
  ///
  /// 单独抽出来是因为「确认订单」浮层要压在它上面，见 [_buildMembershipOverlay]。
  Widget _membershipPackageOverlay({
    required double safeTop,
    required double safeBottom,
  }) {
    return ProfileMembershipPackageSelection(
      planId: _visibleSelectedPlan,
      plans: _membershipCenter?.plans ?? const <OrdersMembershipPlan>[],
      cycle: _billingCycle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onCycleChanged: _pageController.setBillingCycle,
      onPay: _beginMembershipPurchase,
      onBack: _cancelMembershipPurchase,
      onTerms: _openMembershipTerms,
      appleStore: _membershipAppleExclusive,
      applePriceById: _applePriceById(),
      showWalletPayments: _membershipWalletAllowed,
      messages: _messages,
    );
  }

  Widget _buildMembershipOverlay({
    required double safeTop,
    required double safeBottom,
  }) {
    return switch (_membershipOverlay) {
      _MembershipOverlay.package => _membershipPackageOverlay(
        safeTop: safeTop,
        safeBottom: safeBottom,
      ),
      _MembershipOverlay.result => ProfileMembershipPaymentResult(
        purchase: _completedMembershipPurchase!,
        safeTop: safeTop,
        safeBottom: safeBottom,
        messages: _messages,
        onBack: _finishMembershipPurchase,
      ),
      _MembershipOverlay.pending => ProfileMembershipPaymentPending(
        purchase: _pendingPaymentPurchase!,
        safeTop: safeTop,
        safeBottom: safeBottom,
        checking: _membershipPendingChecking,
        timedOut: _membershipPendingTimedOut,
        messages: _messages,
        onRefresh: () => unawaited(_checkMembershipPendingResult()),
        onBack: _finishMembershipPurchase,
      ),
      _MembershipOverlay.manage => ProfileMembershipManagement(
        membership: _membershipState,
        plans: _membershipCenter?.plans ?? const <OrdersMembershipPlan>[],
        safeTop: safeTop,
        safeBottom: safeBottom,
        messages: _messages,
        onBack: _closeMembershipOverlay,
        onUpgrade: _startRecommendedUpgrade,
      ),
      null => const SizedBox.shrink(),
    };
  }

  Widget _ordersPage(double safeTop, double safeBottom) {
    final ordersState = ref.read(profileOrdersStateProvider);
    final orders = ordersState.orders;
    final loading = ordersState.loading;
    return ProfileUtilityPage(
      title: _messages.myOrdersTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      // 与顶部切换器拉开距离（用户 2026-09-22：切换器和订单卡片挨得太近）。
      topInset: 12,
      fillViewport: orders == null || orders.orders.isEmpty,
      scrollController: _ordersScrollController,
      // 顶部切换器与「我的资产」统一成同一套样式（共享 PetSegmentTabs）。
      headerBottom: SizedBox(
        key: const ValueKey('profile-order-tabs'),
        height: 54,
        child: Center(
          child: PetSegmentTabs<String>(
            value: ordersState.filter,
            tabs: [
              ('all', _messages.orderFilterAll),
              ('pending-payment', _messages.pendingPaymentLabel),
              ('paid', _messages.paidLabel),
            ],
            tabKeyBuilder: (value) => ValueKey('profile-order-tab-$value'),
            onChanged: _changeOrderFilter,
            // 2026-10-28 用户口径（逐字）：「我的订单、我的资产里面顶部怎么还不是
            // 3d按钮」「不需要背后的浅红色阴影哦」——选中胶囊加 3dp 底座（总高不变），
            // 并关掉珊瑚柔影，与「能不能吃」那三档同一口径。
            //
            // 2026-11-10 用户口径（逐字）：「我的订单页面顶部的红色切换按钮好像也是
            // 下面的阴影被挡住了」——分段控件默认把选中片的底座 / 投影裁在轨道内腔里
            // （`clipThumbShadows: true`），加 3dp 底座后那条底座几乎整条被吃掉；
            // 关掉这层裁剪，底座与投影落进轨道那圈 4dp 内衬里（与进食详情同一口径）。
            thumbDepth: 3,
            thumbShadow: false,
            clipThumbShadows: false,
          ),
        ),
      ),
      child: orders == null
          ? (ordersState.error == null || loading
                ? const Center(
                    child: SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                : _OrdersPageError(
                    message: ordersState.error!,
                    messages: _messages,
                    onRetry: () => unawaited(_loadOrders()),
                  ))
          : orders.orders.isEmpty
          // 空态：毛小球动画 + 一句结论，不再带下面那行小文案；`fillViewport`
          // 让整块在页面可用高度里上下居中（用户口径 2026-10-26）。
          ? MaoqiuOrbEmptyState(
              message: _messages.ordersEmptyTitle,
              keyPrefix: 'profile-orders',
            )
          : Column(
              children: [
                for (var index = 0; index < orders.orders.length; index++) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ProfileOrderCard(
                      order: orders.orders[index],
                      messages: _messages,
                      onTap: () => _openOrder(orders.orders[index]),
                      onPay:
                          orders.orders[index].canResumePayment &&
                              (_membershipWalletAllowed ||
                                  orders.orders[index].category ==
                                      OrdersUserOrderCategory.care)
                          ? () => unawaited(
                              _payPendingOrder(orders.orders[index]),
                            )
                          : null,
                      onCancel: orders.orders[index].canCancel
                          ? () => unawaited(_cancelOrder(orders.orders[index]))
                          : null,
                      cancelLoading: _cancelingOrderNos.contains(
                        orders.orders[index].orderNo,
                      ),
                    ),
                  ),
                  if (index == orders.orders.length - 1 &&
                      ordersState.loadingMore)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ],
            ),
    );
  }

  /// 订单详情底部行动栏的高度（不含安全区）。
  ///
  /// 单按钮：可见高 [PetSizes.touchTarget]（44）＋ 上下各 14 的内边距 = 72。
  /// 双按钮：去支付与取消订单上下各 44，中间 10 间距，再加 28 上下内边距 = 126。
  /// 与 [_orderDetailActionFooter] 里的 `14` / `10` 必须同时改，两处是同一件事。
  static const double _orderDetailFooterHeight = PetSizes.touchTarget + 28;
  static const double _orderDetailStackedFooterHeight =
      PetSizes.touchTarget * 2 + 10 + 28;

  Widget _orderDetailPage(double safeTop, double safeBottom) {
    final order = ref.read(profileOrdersStateProvider).selectedOrder;
    final openOrderNo = widget.openOrderNo?.trim() ?? '';
    if (order == null ||
        (openOrderNo.isNotEmpty && order.orderNo != openOrderNo)) {
      if (openOrderNo.isNotEmpty) {
        if (_orderDetailLoading) {
          return ProfileUtilityPage(
            title: _messages.orderDetailTitle,
            safeTop: safeTop,
            safeBottom: safeBottom,
            onBack: _back,
            topInset: 4,
            child: const Center(
              child: SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ),
          );
        }
        if (_orderDetailError != null) {
          return ProfileUtilityPage(
            title: _messages.orderDetailTitle,
            safeTop: safeTop,
            safeBottom: safeBottom,
            onBack: _back,
            topInset: 4,
            child: _OrdersPageError(
              message: _orderDetailError!,
              messages: _messages,
              onRetry: () {
                setState(() {
                  _orderDetailLoading = true;
                  _orderDetailError = null;
                });
                unawaited(_loadOpenOrderDetail(openOrderNo));
              },
            ),
          );
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _back();
      });
      return const SizedBox.shrink();
    }
    final canPayPending =
        order.canResumePayment &&
        (_membershipWalletAllowed ||
            order.category == OrdersUserOrderCategory.care) &&
        switch (order.paymentMethod) {
          OrdersPaymentMethod.wechat || OrdersPaymentMethod.alipay => true,
          _ => false,
        };
    final canCancel = order.canCancel;
    final showFooter = canPayPending || canCancel;
    final footerHeight = canPayPending && canCancel
        ? _orderDetailStackedFooterHeight
        : _orderDetailFooterHeight;
    return ProfileUtilityPage(
      title: _messages.orderDetailTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      topInset: 4,
      footer: showFooter
          ? _orderDetailActionFooter(
              order,
              safeBottom,
              canPay: canPayPending,
              canCancel: canCancel,
            )
          : null,
      footerHeight: showFooter ? footerHeight : 0,
      child: OrderDetailContent(order: order, messages: _messages),
    );
  }

  /// 订单详情底部操作栏：仅待支付订单展示「去支付」与「取消订单」；已过期不展示操作。
  ///
  /// 2026-10-28 用户口径：两个按钮改成**上下两个、左右铺满**——
  /// 去支付在上、取消订单在下；两者各占满页脚内容宽，页脚高度由 72 抬到 126。
  /// 取消用中性白底，避免两条彩色实底上下叠在一起；支付仍是唯一珊瑚主按钮。
  ///
  /// 单按钮（只有支付或只有取消）时保持原 72 高，不留下多余空白。
  ///
  /// 页脚本身按全 App 既有的**底部行动栏**口径收口（`ProfileTopUpFooter` 那一套）：
  /// 暖白瓷面（[OrderCardStyle] 同族，不是另一套白）＋ [PetColors.surfaceBorder] 发丝线
  /// ＋顶部圆角 [PetRadius.cardLarge] ＋往上抹开的暖影，读成「一张压在内容之上的卡」。
  ///
  /// 按钮的 `boxShadow` 交给页脚（[OrderCardStyle.edgeShade] 同族的两级暖影，页脚边缘
  /// 不外露），所以这一颗共享按钮不自己挂 `PetShadows.action`——那层珊瑚辉光是给
  /// 白卡上独立悬浮的主行动用的。
  Widget _orderDetailActionFooter(
    OrdersUserOrder order,
    double safeBottom, {
    required bool canPay,
    required bool canCancel,
  }) {
    final canceling = _cancelingOrderNos.contains(order.orderNo);
    final cancelButton = PetFlatButton(
      key: ValueKey('profile-order-detail-cancel-${order.orderNo}'),
      label: _messages.cancelOrderLabel,
      // 详情页双按钮上下铺满：取消用中性白底，避免两条彩色实底上下叠在一起。
      tone: PetFlatButtonTone.secondary,
      height: PetSizes.touchTarget,
      fontSize: PetTextSize.body,
      fontWeight: PetTextWeight.heavy,
      loading: canceling,
      onTap: canceling ? null : () => unawaited(_cancelOrder(order)),
      semanticLabel: _messages.cancelOrderLabel,
    );
    final payButton = PetPrimaryActionButton(
      label: _messages.payNowLabel,
      onTap: canceling ? null : () => unawaited(_payPendingOrder(order)),
      height: PetSizes.touchTarget,
      fontSize: PetTextSize.body,
      fontWeight: PetTextWeight.heavy,
      semanticLabel: _messages.payNowLabel,
    );
    return Container(
      key: const ValueKey('profile-order-detail-actions-footer'),
      // 不写死高度：页脚按内容（按钮 + 间距 + 内边距）自然撑开，避免固定高度
      // 与安全区/字号取整叠加时把最后一颗取消按钮挤出 RenderFlex 边界。
      // iOS 上安全区只折算一半（见 `petFooterSafeBottom`），与 `ProfileUtilityPage`
      // 的视口下沿用同一个值。
      padding: EdgeInsets.fromLTRB(
        PetSizes.pageGutter,
        14,
        PetSizes.pageGutter,
        14 + petFooterSafeBottom(context, safeBottom: safeBottom),
      ),
      decoration: const BoxDecoration(
        color: Color(0xFAFFFCF9),
        border: Border(top: BorderSide(color: PetColors.surfaceBorder)),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PetRadius.cardLarge),
        ),
        // 往上抹的暖影（与 `ProfileTopUpFooter` 逐值同族）：把页脚从正文上托起来。
        boxShadow: [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (canPay) payButton,
          if (canPay && canCancel) const SizedBox(height: 10),
          if (canCancel) cancelButton,
        ],
      ),
    );
  }

  Widget _petsPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: _messages.myPetsTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      action: _messages.addPetAction,
      actionFontSize: PetType.mainButton,
      onAction: _showPetEntryChoice,
      // 空列表时让毛小球空态在可用视口里居中；有宠物时保持原滚动布局。
      fillViewport: _profilePets.isEmpty,
      child: _profilePets.isEmpty
          ? MaoqiuOrbEmptyState(
              message: _messages.petsEmptyTitle,
              hint: _messages.petsEmptyHint,
              keyPrefix: 'profile-pets',
            )
          : Column(
              children: [
                for (var index = 0; index < _profilePets.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == _profilePets.length - 1 ? 0 : 12,
                    ),
                    child: _profilePetListRow(_profilePets[index]),
                  ),
              ],
            ),
    );
  }

  /// 「我的宠物」列表里的一行：行尾编辑铅笔 + 分享图标。
  ///
  /// 用户口径 2026-12-03：「我的宠物界面，每一个宠物卡片组件，除分享 icon 外的其他
  /// 任意位置，用户点击后要可以进入详情页面进行编辑」——整张卡都是进入详情的触控区
  /// （2026-10-30 的「点卡片没反应」到此作废），行尾分享图标仍是卡内独立按钮、
  /// 只进分享页。
  ///
  /// 用户口径 2026-10-20：「那个删除按钮应该在进入的资料档案的标题最右边」——
  /// 分享宠物的删除（退出分享）入口不再挂在这一行，已经搬到 [_petDetailPage] 的顶栏右侧；
  /// 列表行因此对自有 / 分享宠物一视同仁。
  ///
  /// 用户口径 2026-10-30：「把分享宠物的按钮入口放在我的宠物的每个宠物卡的右边，
  /// 右边就是一个分享宠物按钮和一个编辑按钮，点击编辑就是进入详情」——分享图标只给
  /// 自有宠物（被分享来的宠物没有分享权限）；编辑铅笔与整卡点击走同一个
  /// [_openPetDetail]。
  Widget _profilePetListRow(PetDemoProfile pet) {
    final canOpen = _homePetsById.containsKey(pet.petId);
    final isSharedPet = (pet.sharedByDisplayName ?? '').trim().isNotEmpty;
    return PetListRow(
      key: ValueKey('profile-pet-list-row-${pet.petId ?? pet.name}'),
      pet: pet,
      messages: _messages,
      renewal: _petAvatarRenewal,
      onTap: canOpen ? () => _openPetDetail(pet) : null,
      onShare: canOpen && !isSharedPet ? () => _openPetShareFor(pet) : null,
    );
  }

  /// 「我的宠物」列表行右侧的「分享宠物」：按这一行的宠物直接进分享页。
  ///
  /// 2026-10-30 起这是**唯一的分享入口**（详情页底部那枚分享按钮已按用户口径删除），
  /// 取的是行上的 [pet]。
  void _openPetShareFor(PetDemoProfile pet) {
    final petId = pet.petId;
    if (petId == null || petId.isEmpty) return;
    // 埋点：宠物设置里的「分享」入口（04-A §11 `pet_settings.item_click`，item=share）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.itemClick3,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.meCenter,
          flowId: AnalyticsFlowId.petSettings,
          params: const <String, Object?>{'item': 'share'},
        );
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => PetSharePage(petId: petId, petName: pet.name),
        ),
      ),
    );
  }

  /// 退出分享：二次确认 → 调接口 → 成功后刷新两处宠物集合。
  ///
  /// 语义边界（与需求确认过的口径一致）：删的是**「我」作为照护成员的那条分享关系**，
  /// 宠物档案与宠物所有者的数据一个字节都不动；服务端在同一事务里把指向这只宠物的
  /// `current_pet_id` 清空，因此删掉当前宠物后首页会自然回落到列表第一只。
  ///
  /// 成功后不本地删一条，而是重拉服务端列表：宠物集合是权威数据，本地删一条会留下
  /// 「我的」页与首页两份漂移的副本（首页切换器、顶部头像、看板读的都是首页那一份）。
  ///
  /// 返回是否真的退出成功：2026-10-20 起入口挂在资料档案页顶栏，删完留在已无权访问的
  /// 档案页没有意义，详情页据此退回列表。
  Future<bool> _leaveSharedPet(PetDemoProfile profilePet) async {
    final petId = profilePet.petId;
    if (petId == null || _leavingSharedPetId != null) return false;
    final messages = _petShareMessages;
    final repository = ref.read(petShareRepositoryProvider);
    if (repository == null) {
      _showToast(
        messages.presentLeaveFailure(
          const PetShareFailure(kind: PetShareFailureKind.unsupportedPlatform),
        ),
      );
      return false;
    }
    // 危险操作一律先确认：删掉之后这只宠物就从「我的宠物」里消失了，误触的代价不对称。
    final confirmed = await showFurballConfirmDialog(
      context,
      title: messages.leaveDialogTitle(profilePet.name),
      message: messages.leaveDialogBody,
      cancelLabel: messages.leaveDialogCancel,
      confirmLabel: messages.leaveDialogConfirm,
      danger: true,
      dialogKey: const ValueKey('profile-pet-leave-share-dialog'),
      cancelKey: const ValueKey('profile-pet-leave-share-cancel'),
      confirmKey: const ValueKey('profile-pet-leave-share-confirm'),
    );
    if (!confirmed || !mounted) return false;
    setState(() => _leavingSharedPetId = petId);
    final Stopwatch leaveWatch = Stopwatch()..start();
    final result = await _pageActionController.leaveSharedPet(
      petId: petId,
      repository: repository,
    );
    if (!mounted) return false;
    setState(() => _leavingSharedPetId = null);
    if (result == null) return false;
    // 埋点：离开共享宠物（04-A §11 `pet_settings.leave_result`）。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.leaveResult2,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.meCenter,
          flowId: AnalyticsFlowId.petSettings,
          params: <String, Object?>{
            'ok': result is PetShareActionSucceeded,
            if (result case PetShareActionFailed(:final failure))
              'code': failure.serverCode ?? AnalyticsClientCodes.unknown,
            'costMs': leaveWatch.elapsedMilliseconds,
          },
        );
    switch (result) {
      case PetShareActionSucceeded():
        // 退出成功由调用方退回列表，宠物从列表消失即确认；不再弹跨页 toast。
        final homeRepository = _petRepository;
        if (homeRepository != null) await _loadProfilePets(homeRepository);
        if (!mounted) return false;
        // 当前宠物快照若正是这只（已经无权访问），先让「全 App 当前宠物」回到
        // 首页快照口径，别让底部导航头像继续显示一只看不到的宠物；首页那份集合由
        // refresh() 重拉后自然收敛（空集合会走到 noPets）。
        final selectedPetId = ref.read(profileSelectedPetProvider)?.petId;
        if (selectedPetId != null && selectedPetId == petId) {
          ref.read(profileSelectedPetProvider.notifier).set(null);
        }
        unawaited(ref.read(homePageStateProvider.notifier).refresh());
        return true;
      case PetShareActionFailed(:final failure):
        if (failure.kind == PetShareFailureKind.cancelled ||
            failure.kind == PetShareFailureKind.unauthenticated) {
          // 取消不算失败；会话失效由全局过期弹窗接管，这里不重复提示。
          return false;
        }
        _showToast(messages.presentLeaveFailure(failure));
        return false;
    }
  }

  /// 资料档案页顶栏的删除入口：退出成功后直接退回「我的宠物」列表。
  Future<void> _leaveSharedPetThenBack(PetDemoProfile profilePet) async {
    final left = await _leaveSharedPet(profilePet);
    if (left && mounted) _back();
  }

  /// 自有宠物详情页顶栏「删除宠物」：二次确认 → 调接口 → 成功才收口本地状态。
  ///
  /// 确认层用全局异步确认弹窗（同一套 `FurballConfirmDialog` 视觉，危险样式）：
  /// 弹层按住「取消 / 删除」两枚按钮并展示 loading，接口成功才关闭；失败留在
  /// 弹层里可重试，用户主动取消则什么都不变。
  ///
  /// **不做乐观删除**：列表只在接口成功（含 404 已删除）后才移除，避免失败后
  /// 「删了又回来」的闪烁与状态不一致。
  Future<void> _confirmDeleteOwnedPet(HomePet pet) async {
    if (pet.relationship != HomePetRelationship.owner ||
        _deletingOwnerPetId != null) {
      return;
    }
    final confirmed = await showFurballAsyncConfirmDialog(
      context,
      title: _messages.deletePetDialogTitle,
      message: _messages.deletePetDialogBody(pet.name),
      cancelLabel: _messages.cancelLabel,
      confirmLabel: _messages.deletePetDialogConfirm,
      danger: true,
      dialogKey: const ValueKey('profile-pet-delete-dialog'),
      cancelKey: const ValueKey('profile-pet-delete-cancel'),
      confirmKey: const ValueKey('profile-pet-delete-confirm'),
      onConfirm: () => _deleteOwnedPet(pet),
    );
    if (!mounted || !confirmed) return;
    final homeController = ref.read(homePageStateProvider.notifier);
    final preferredPetId = _deletedPetRefreshPreferredId;
    _deletedPetRefreshPreferredId = null;
    // 删除成功直接退回列表：宠物从列表消失即确认，不再跨页弹 toast。
    _back();
    // 列表刷新放在弹层关闭 / 页面退回之后（见 [_deletedPetRefreshPreferredId]）。
    unawaited(
      homeController.refresh(preferredPetId: preferredPetId, force: true),
    );
  }

  /// 真正提交删除；返回 `true` 表示可以关闭确认弹层并离开详情页。
  ///
  /// `404 USER_PET_NOT_FOUND` 按契约统一视为「宠物已删除 / 当前账号非所有者」：
  /// 不弹「删除失败」，照常移除本地列表、刷新首页并做当前宠物兜底。
  Future<bool> _deleteOwnedPet(HomePet pet) async {
    if (_deletingOwnerPetId != null) return false;
    final repository = _petRepository;
    if (repository is! PetDeletionRepository) {
      _showToast(_messages.petDeleteFailedToast);
      return false;
    }
    // `HomeRepository` 与 `PetDeletionRepository` 是两条不相关的接口，Dart 不会把
    // `HomeRepository?` 直接提升成后者，这里显式收窄一次。
    final deletionRepository = repository as PetDeletionRepository;
    final petId = pet.petId;
    setState(() => _deletingOwnerPetId = petId);
    final result = await _pageActionController.deletePet(
      petId: petId,
      repository: deletionRepository,
    );
    if (!mounted) return false;
    if (result == null) {
      setState(() => _deletingOwnerPetId = null);
      return false;
    }
    switch (result) {
      case HomeSucceeded<void>():
      case HomeFailed<void>(:final failure)
          when failure.kind == HomeFailureKind.notFound:
        await _applyDeletedPetLocally(pet);
        if (!mounted) return false;
        setState(() => _deletingOwnerPetId = null);
        return true;
      case HomeFailed<void>(:final failure):
        setState(() => _deletingOwnerPetId = null);
        if (failure.kind == HomeFailureKind.cancelled ||
            failure.kind == HomeFailureKind.unauthenticated) {
          // 取消不算失败；会话失效由全局过期弹窗接管，这里不重复提示。
          return false;
        }
        _showToast(_messages.petDeleteFailedToast);
        return false;
    }
  }

  /// 删除成功后的本地收口（顺序固定）：
  /// 1. 清当前宠物选择 / 本地账号资料里的 `currentPetId`；
  /// 2. 丢掉专属形象内存态与预取代次；
  /// 3. 清该宠物专属的本地缓存 / 文件；
  /// 4. 从首页宠物列表移除，返回下一次刷新优先选中的宠物；
  /// 5. 同步「我的宠物」展示态（空列表时首页监听会忽略，必须显式写空）；
  /// 6. 后台重拉 `GET /furball_home/users/home/pets`（不做删除前乐观更新）。
  Future<void> _applyDeletedPetLocally(HomePet pet) async {
    final petId = pet.petId;
    final selectedPetId = ref.read(profileSelectedPetProvider)?.petId;
    if (selectedPetId != null && selectedPetId == petId) {
      ref.read(profileSelectedPetProvider.notifier).set(null);
    }
    ref.read(sessionStateProvider.notifier).clearCurrentPet(petId);
    ref.read(profileSnapshotStateProvider.notifier).clearCurrentPet(petId);

    await ref
        .read(petLocalCacheCleanerProvider)
        .purge(petId: petId, avatarUrl: pet.avatarUrl);
    await ref.read(careArchiveProvider.notifier).purgePet(petId);
    if (!mounted) return;

    final homeController = ref.read(homePageStateProvider.notifier);
    _deletedPetRefreshPreferredId = homeController.removeDeletedPet(petId);
    final remaining = ref.read(homePageStateProvider).pets;
    _pageController.replacePets(
      homePets: remaining,
      profilePets: remaining.map(_toProfilePet).toList(growable: false),
    );
  }

  /// 详情页「年龄阶段」行的值：按**这只宠物的年龄**给 `年幼 / 成年`，年龄判不出来
  /// （档案没填生日）给「未知」——不是「成年」。
  ///
  /// 优先读档案上的 `ageStage`（本机建档兜底 / 服务端回带）；没有这个值的老数据才按年龄推。
  /// 年龄也判不出来时展示「未知」（与宠物卡「判不出来按成年播」是两条不同口径）。
  String _lifeStageLabel(HomePet pet) {
    // 档案上的年龄阶段优先（服务端字段落地前由本机建档兜底提供）：用户口径 2026-12-02
    // 「保存时是什么档位，之后就按什么档位」；没有这个值的老数据才按生日推。
    switch (pet.ageStage) {
      case PetAgeStage.young:
        return _messages.lifeStagePuppy;
      case PetAgeStage.adult:
        return _messages.lifeStageAdult;
      case null:
        break;
    }
    if (!petLifeStageKnown(ageYears: pet.ageYears, birthDate: pet.birthDate)) {
      return _messages.lifeStageUnknown;
    }
    final stage = petLifeStageForAge(
      ageYears: pet.ageYears,
      birthDate: pet.birthDate,
    );
    return stage == PetLifeStage.puppy
        ? _messages.lifeStagePuppy
        : _messages.lifeStageAdult;
  }

  Widget _petDetailPage(
    double safeTop,
    double safeBottom, {
    required bool submitting,
  }) {
    final pet = _editingHomePet;
    if (pet == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _back();
      });
      return const SizedBox.shrink();
    }
    final profilePet = _toProfilePet(pet);
    final birthMonth = _editingPetBirthMonth;
    final weightKg = _editingPetWeightKg;
    // 「品种」行展示的是**目录里的规范名**：目录项改名（如「高加索犬」→「高加索犬-幼犬」）后
    // 老数据仍显示规范名，与选择器打勾一致；落库值本身不动（只在用户改过身份时才下发）。
    final storedBreed = (_editingPetBreed ?? pet.breed)?.trim();
    final breed = storedBreed == null || storedBreed.isEmpty
        ? storedBreed
        : petBreedCanonicalName(storedBreed);
    final isShared = pet.relationship == HomePetRelationship.caregiver;
    // 「毛色」是**派生值**：取品种目录里那一支自带的毛色（`PetBreedOption.hairColor`），
    // 与建档页「毛色」行同一口径。拿不到（裸名品种 / 没选品种）时整行不显示——
    // 它本来就不允许手改，留一行空的也没有可改的余地。
    final breedOption = breed == null || breed.isEmpty
        ? null
        : petBreedOptionFor(breed);
    // ⚠ 目录里裸名品种的 `hairColor` 是**空串**而不是 null，所以渲染前还要再判一次非空
    // （建档页同一口径：trim 后为空 → 整行不显示，不留一行空值）。
    final hairColor = breedOption?.hairColorDisplayName(_messages.language);
    // 「年龄阶段」是**派生值**，但不再从品种名反推（用户口径 2026-11-02：品种里不带年龄）：
    // 按**这只宠物的年龄**算（判定见 [_lifeStageLabel]）。它仍不是落库字段：建档页那一栏
    // 只影响建档当时的立绘，宠物卡一律按年龄说话。
    final lifeStageLabel = _lifeStageLabel(pet);
    final page = ProfileUtilityPage(
      title: isShared
          ? _messages.petProfileTitle(pet.name)
          : _messages.petDetailTitle(pet.name),
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      topInset: 6,
      titleFontSize: PetType.pageTitle,
      // 用户口径 2026-10-20：「那个删除按钮应该在进入的资料档案的标题最右边」——
      // 顶栏最右保留退出分享入口；2026-12-02 再按用户口径给**自有宠物**加同一位置的
      // 「删除宠物」图标（仅 `PET_RELATIONSHIP_OWNER` 展示，分享宠物的入口仍是退出分享）。
      headerTrailing: isShared
          ? PetListDeleteButton(
              key: const ValueKey('profile-pet-detail-delete'),
              semanticLabel: _petShareMessages.leaveShareSemantics(pet.name),
              onTap: () => unawaited(_leaveSharedPetThenBack(profilePet)),
              busy: _leavingSharedPetId == pet.petId,
            )
          : pet.relationship == HomePetRelationship.owner
          ? PetListDeleteButton(
              key: const ValueKey('profile-pet-owner-delete'),
              semanticLabel: _messages.deletePetSemantic(pet.name),
              onTap: () => unawaited(_confirmDeleteOwnedPet(pet)),
              busy: _deletingOwnerPetId == pet.petId,
            )
          : null,
      // 用户口径 2026-10-30：「删除详情页下面的分享宠物的按钮」——页脚只剩
      // 「保存修改」一颗（52 高 + 上 10 / 下 12 内距 + 1dp 顶部描边 = 75）。
      // 2026-11-23 用户口径（逐字）：「键盘怎么把底部的保存修改按钮顶上去了」→「这个不是
      // 一直固定在底部的吗」→「键盘起来，怎么让里面的白色卡片都消失了」——页脚挂在根
      // Overlay、钉在屏幕底（`_ScreenFooterOverlay`，与帮助与反馈页同一套），这里**不再**
      // 为它预留 `footerHeight`：留了 75dp 会让滚动视口在键盘弹出时比键盘还矮一截，
      // 白色卡片正好在键盘上方被裁断、看起来像"消失了"。改成把这段留白放进滚动内容末尾
      // （见下面的 `_detailFooterGap`），内容区就一直到键盘上沿，卡片不会再被截。
      footerHeight: 0,
      child: Column(
        children: [
          const SizedBox(height: 6),
          ProfilePetAvatar(
            key: const ValueKey('profile-pet-detail-avatar'),
            image: profilePortraitFor(profilePet),
            networkImageUrl: profilePet.networkImageUrl,
            sex: _editingPetSex ?? PetSex.unknown,
            size: 92,
            radius: 28,
            badgeSize: 24,
            badgeOffset: -3,
            renewal: _petAvatarRenewal,
            language: _messages.language,
          ),
          if (isShared) ...[
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('profile-pet-shared-notice'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF6F2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _messages.sharedPetNotice(
                  pet.sharedByDisplayName ?? _messages.familyMemberFallback,
                ),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFF5F8276),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            key: const ValueKey('profile-pet-detail-fields'),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFDFFFE),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x090F172A),
                  offset: Offset(0, 8),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PetDetailFieldLabel(_messages.nicknameLabel),
                const SizedBox(height: 6),
                SizedBox(
                  height: 51,
                  child: TextField(
                    key: const ValueKey('profile-pet-detail-name'),
                    controller: _petDetailNameController,
                    readOnly: isShared,
                    maxLength: petNameMaxLength,
                    // 超长不静默截断：内容留在框里并弹提示，保存时由
                    // [_savePetDetail] 的 `petNameTooLong` 校验拦住（四处昵称
                    // 输入框同一口径）。
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    inputFormatters: [
                      PetNameInputFormatter(
                        onOverflow: () => _showToast(_messages.petNameTooLong),
                      ),
                    ],
                    maxLines: 1,
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      // 分享来的宠物整页只读：昵称文字也一起置灰（与品种 / 生日的
                      // 灰字同色），否则灰底深字仍读作「可以编辑」。
                      color: isShared
                          ? const Color(0xFF4B5563)
                          : PetColors.text,
                    ),
                    decoration: petDetailInputDecoration(readOnly: isShared),
                  ),
                ),
                const SizedBox(height: 15),
                PetDetailFieldLabel(_messages.genderLabel),
                const SizedBox(height: 6),
                PetSexSelector(
                  selected: _editingPetSex,
                  onSelected: _pageController.setEditingPetSex,
                  // 分享来的宠物这一页整页只读：性别也走只读档（灰底灰字 + 不挂点击），
                  // 与昵称 / 生日 / 品种的置灰口径一致（用户口径 2026-10-20：「分享的宠物
                  // 应该所有信息都是置灰的，现在性别还能够点击」）。
                  enabled: !isShared,
                  keyPrefix: 'profile-pet-detail-sex',
                  language: _messages.language,
                ),
                const SizedBox(height: 15),
                PetDetailFieldLabel(_messages.birthDateLabel),
                const SizedBox(height: 6),
                PetPressable(
                  onTap: isShared ? null : _choosePetBirthMonth,
                  semanticLabel: _messages.selectBirthMonthLabel,
                  borderRadius: 15,
                  // 表单控件不做按下位移（用户口径 2026-09-23：点出生日期时整块往下
                  // 陷一下、底线还被裁掉）。它和同栏的昵称/品种一样原地不动，点开的是
                  // 年月选择弹层，弹层本身就是反馈。
                  feedback: PetPressFeedback.none,
                  child: Container(
                    key: const ValueKey('profile-pet-detail-birth-date'),
                    height: 51,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isShared ? const Color(0xFFF3F4F6) : Colors.white,
                      border: Border.all(
                        color: isShared
                            ? Colors.transparent
                            : const Color(0xFFE5E7EB),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            birthMonth == null
                                ? _messages.birthMonthHint
                                : _messages.birthMonthValue(
                                    birthMonth.year,
                                    birthMonth.month,
                                  ),
                            key: const ValueKey(
                              'profile-pet-detail-birth-label',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              // 只读档（分享宠物）整行一起置灰：文字走灰字，
                              // 与品种行的只读口径一致。
                              color: isShared
                                  ? const Color(0xFF4B5563)
                                  : birthMonth == null
                                  ? const Color(0xFF4B5563)
                                  : const Color(0xFF111827),
                              fontSize: PetTextSize.bodyLarge,
                            ),
                          ),
                        ),
                        if (!isShared)
                          const SizedBox.square(
                            dimension: 16,
                            child: PetChevron(),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!widget.hidePetDetailWeight) ...[
                  const SizedBox(height: 15),
                  PetDetailFieldLabel(_messages.weightLabel),
                  const SizedBox(height: 6),
                  PetPressable(
                    onTap: isShared ? null : _choosePetWeight,
                    semanticLabel: _messages.selectWeightLabel,
                    borderRadius: 15,
                    // 与出生日期 / 品种同栏一致：表单控件不做按下位移，弹层本身就是反馈。
                    feedback: PetPressFeedback.none,
                    child: Container(
                      key: const ValueKey('profile-pet-detail-weight'),
                      height: 51,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: isShared
                            ? const Color(0xFFF3F4F6)
                            : Colors.white,
                        border: Border.all(
                          color: isShared
                              ? Colors.transparent
                              : const Color(0xFFE5E7EB),
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              weightKg == null
                                  ? _messages.notFilledLabel
                                  : petWeightLabel(weightKg),
                              key: const ValueKey(
                                'profile-pet-detail-weight-label',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                // 只读档（分享宠物）整行一起置灰；没记过体重时用占位灰。
                                color: isShared
                                    ? const Color(0xFF4B5563)
                                    : weightKg == null
                                    ? const Color(0xFF4B5563)
                                    : const Color(0xFF111827),
                                fontSize: PetTextSize.bodyLarge,
                              ),
                            ),
                          ),
                          if (!isShared)
                            const SizedBox.square(
                              dimension: 16,
                              child: PetChevron(),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 15),
                PetDetailFieldLabel(_messages.breedLabel),
                const SizedBox(height: 6),
                // 「品种」自 2026-10-19 起可改：点开的是**建档页同一个**整页品种
                // 选择器（`PetBreedPickerPage`，同一份 `petBreedCatalog`、同一个
                // 「物种 + 品种」回调）。所以行样式与同栏的出生日期逐字一致——
                // 白底 + 描边 + chevron 就是「这一行点得动」的既有视觉语言；
                // 看护人（分享宠物）仍旧是那块灰底只读行（无 chevron、点不动）。
                PetPressable(
                  onTap: isShared ? null : _openPetBreedPicker,
                  semanticLabel: _messages.selectBreedLabel,
                  borderRadius: 15,
                  // 与昵称 / 出生日期同栏一致：表单控件不做按下位移。
                  feedback: PetPressFeedback.none,
                  child: Container(
                    key: const ValueKey('profile-pet-detail-breed'),
                    height: 51,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isShared ? const Color(0xFFF3F4F6) : Colors.white,
                      border: Border.all(
                        color: isShared
                            ? Colors.transparent
                            : const Color(0xFFE5E7EB),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            breed == null || breed.isEmpty
                                ? _messages.notFilledLabel
                                : breed,
                            key: const ValueKey(
                              'profile-pet-detail-breed-label',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: isShared
                                  ? const Color(0xFF4B5563)
                                  : const Color(0xFF111827),
                              fontSize: PetTextSize.bodyLarge,
                            ),
                          ),
                        ),
                        if (!isShared)
                          const SizedBox.square(
                            dimension: 16,
                            child: PetChevron(),
                          ),
                      ],
                    ),
                  ),
                ),
                // —— 派生值两行（与建档页对齐，2026-10-19）——
                // 「毛色」只在品种真带颜色词时出现（裸名品种整行不显示，与建档页同口径）。
                if (hairColor case final hairColorValue?
                    when hairColorValue.trim().isNotEmpty) ...[
                  const SizedBox(height: 15),
                  PetDetailFieldLabel(_messages.hairColorLabel),
                  const SizedBox(height: 6),
                  PetDetailReadOnlyValue(
                    key: const ValueKey('profile-pet-detail-hair-color'),
                    value: hairColorValue,
                    readOnly: isShared,
                  ),
                ],
                const SizedBox(height: 15),
                PetDetailFieldLabel(_messages.ageStageLabel),
                const SizedBox(height: 6),
                PetDetailReadOnlyValue(
                  key: const ValueKey('profile-pet-detail-age-stage'),
                  value: lifeStageLabel,
                  readOnly: isShared,
                ),
              ],
            ),
          ),
          // 页脚是钉在屏幕底的浮层，这里在**滚动内容末尾**让出它的基准高度（75，不含
          // 安全区——安全区已由 `ProfileUtilityPage` 的内容内衬补过），与帮助与反馈页
          // 末尾那 84dp 同一口径：滚到底时最后一行不会被页脚压住，键盘弹起时这段只是
          // 跟着内容一起被盖住。
          if (!isShared) const SizedBox(height: PetProfileSaveFooter.height),
        ],
      ),
    );
    // 自有宠物：页脚挂在根 Overlay、钉在屏幕底（键盘只会盖住它，不会再被顶上去，
    // 也不会随键盘开合消失 / 重现）。分享宠物（看护人）本来就没有页脚。
    if (isShared) return page;
    return _ScreenFooterOverlay(
      key: _petDetailFooterKey,
      footer: PetProfileSaveFooter(
        safeBottom: safeBottom,
        submitting: submitting,
        messages: _messages,
        onSave: _savePetDetail,
      ),
      child: page,
    );
  }

  Widget _helpPage(
    double safeTop,
    double safeBottom, {
    required bool submitting,
  }) {
    // 2026-11-19 用户口径（逐字）：「关闭键盘的时候，底部的提交反馈模块是在上面，然后
    // 跟随着键盘往下移，最后到底部的，应该是一直固定在底部的」——底部白卡不再挂在
    // `ProfileUtilityPage` 的 body footer 上：body 会随键盘压缩（屏高 - viewInsets），
    // 收起过程中按钮只能贴着键盘上沿往下滑。现在改由 [_ScreenFooterOverlay] 挂到 Overlay，
    // 位置只认屏幕底：键盘弹起时被系统键盘盖住、收起时原地露出，全程不动。
    // 正文因此不再为 footer 让高度，改为在 Column 末尾留 84dp 空白（滚到底不被遮）。
    return _ScreenFooterOverlay(
      key: _helpFooterKey,
      footer: BottomActionFooter(
        safeBottom: safeBottom,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PetRadius.card),
        ),
        child: PetPrimaryActionButton(
          key: const ValueKey('profile-feedback-submit'),
          label: _messages.submitFeedbackLabel,
          onTap: submitting ? null : _submitFeedback,
          height: 48,
          fontSize: PetTextSize.button,
          feedback: PetPressFeedback.none,
        ),
      ),
      child: ProfileUtilityPage(
        title: _messages.helpFeedbackTitle,
        safeTop: safeTop,
        safeBottom: safeBottom,
        onBack: _back,
        topInset: 0,
        child: Column(
          children: [
            // 2026-11-19 用户口径（逐字）：「提交反馈下面有输入框，是提交反馈的输入框，
            // 联系方式在提交反馈的输入框下面，然后联系方式的输入框就是一个高度窄的输入框，
            // 输入框里面的提示文案要改一下」——提交反馈（标题 + 128 高反馈输入框）在上，
            // 联系方式（标题 + 48 高窄输入框、新提示文案）在其下。
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    PetAssets.helpFeedbackIcon,
                    width: 32,
                    height: 32,
                    cacheWidth: 128,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _messages.submitFeedbackLabel,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 128,
              child: TextField(
                key: const ValueKey('profile-feedback-input'),
                controller: _feedbackController,
                focusNode: _feedbackFocusNode,
                cursorColor: PetColors.coral,
                cursorWidth: 2,
                cursorHeight: 22,
                minLines: 5,
                maxLines: 5,
                maxLength: 300,
                decoration: profileFieldDecoration(
                  hint: _messages.feedbackHint,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    PetAssets.helpContactIcon,
                    width: 32,
                    height: 32,
                    cacheWidth: 128,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _messages.contactMethodLabel,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // 2026-11-19 用户口径（逐字）：「联系方式的输入框里面的提示文案还是不在
            // 输入框内居中」——去掉 `SizedBox(height: 48)` 的固定高度，让单行输入框
            // 按内容自然高度（约 45dp），hint 与输入文字天然居中。
            TextField(
              key: const ValueKey('profile-contact-input'),
              controller: _contactController,
              textAlignVertical: TextAlignVertical.center,
              cursorColor: PetColors.coral,
              cursorWidth: 2,
              cursorHeight: 19,
              maxLines: 1,
              maxLength: 60,
              decoration: profileFieldDecoration(
                hint: _messages.contactMethodHint,
              ),
            ),
            // 底部浮层的白卡不占正文高度，这里留出同高空白，滚到底时内容不被遮。
            const SizedBox(height: 84),
          ],
        ),
      ),
    );
  }

  Widget _aboutPage(double safeTop, double safeBottom) {
    return ProfileUtilityPage(
      title: '',
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      topInset: 6,
      fillViewport: true,
      child: AboutContent(messages: _messages),
    );
  }

  /// 打开客户端《用户协议》/《隐私政策》的线上 H5（2026-11-19）。
  ///
  /// 用户口径（逐字）：「我用线上的了，请你把登录、注册和我的页面的所有客户端写死的
  /// 协议页面改为调用线上的这两个h5」——「我的」页这两个入口原来走页内 surface
  /// （[ProfileLegalDocumentBody] 内置长文本），现在与付费服务协议同一套
  /// [AgreementH5Page]：App 内 WebView 打开线上页面，加载失败时由它自己兜底。
  void _openClientLegalH5({required bool userAgreement}) {
    unawaited(
      openClientLegalH5(
        context,
        userAgreement: userAgreement,
        title: userAgreement
            ? _messages.userAgreementTitle
            : _messages.privacyPolicyTitle,
        language: _messages.language,
      ),
    );
  }

  Widget _legalPage(
    double safeTop,
    double safeBottom, {
    required bool userAgreement,
  }) {
    return ProfileUtilityPage(
      title: userAgreement
          ? _messages.userAgreementTitle
          : _messages.privacyPolicyTitle,
      safeTop: safeTop,
      safeBottom: safeBottom,
      onBack: _back,
      topInset: 8,
      child: ProfileLegalDocumentBody(
        userAgreement: userAgreement,
        // 正文语言与「我的」文案目录同源（都取自 appConfigProvider.language）。
        language: ref.watch(profileMessagesProvider).language,
      ),
    );
  }
}

String _planName(String id, ProfileMessageCatalog messages) => switch (id) {
  'gold' => messages.tierSilverLabel,
  'platinum' => messages.tierGoldLabel,
  'diamond' => messages.tierPlatinumLabel,
  _ => messages.tierDiamondLabel,
};

String? _membershipTierId(OrdersMembershipTier tier) => switch (tier) {
  OrdersMembershipTier.gold => 'gold',
  OrdersMembershipTier.platinum => 'platinum',
  OrdersMembershipTier.diamond => 'diamond',
  OrdersMembershipTier.premium => 'black',
  OrdersMembershipTier.free || OrdersMembershipTier.unknown => null,
};

int _cycleMonths(_BillingCycle cycle) => switch (cycle) {
  _BillingCycle.month => 1,
  _BillingCycle.quarter => 3,
  _BillingCycle.year => 12,
};

int _planRank(String id) =>
    const ['gold', 'platinum', 'diamond', 'black'].indexOf(id);

_BillingCycle _billingCycleFromPeriod(OrdersMembershipPeriod period) =>
    switch (period) {
      OrdersMembershipPeriod.month => _BillingCycle.month,
      OrdersMembershipPeriod.quarter => _BillingCycle.quarter,
      OrdersMembershipPeriod.year => _BillingCycle.year,
      OrdersMembershipPeriod.unknown => _BillingCycle.month,
    };

OrdersMembershipPeriod _periodFromBillingCycle(_BillingCycle cycle) =>
    switch (cycle) {
      _BillingCycle.month => OrdersMembershipPeriod.month,
      _BillingCycle.quarter => OrdersMembershipPeriod.quarter,
      _BillingCycle.year => OrdersMembershipPeriod.year,
    };

String _paymentMethodLabel(OrdersPaymentMethod method) => switch (method) {
  OrdersPaymentMethod.wechat => 'wechat',
  OrdersPaymentMethod.alipay => 'alipay',
  OrdersPaymentMethod.apple => 'apple',
  OrdersPaymentMethod.unknown => 'wechat',
};

DateTime _addMembershipMonths(DateTime date, int count) {
  final targetMonth = date.month - 1 + count;
  final year = date.year + targetMonth ~/ 12;
  final month = targetMonth % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(
    year,
    month,
    math.min(date.day, lastDay),
    date.hour,
    date.minute,
    date.second,
  );
}

/// 我的订单首屏加载失败时的错误视图：展示可读文案并提供重试入口。
class _OrdersPageError extends StatelessWidget {
  const _OrdersPageError({
    required this.message,
    required this.messages,
    required this.onRetry,
  });

  final String message;
  final ProfileMessageCatalog messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textScaler: TextScaler.noScaling,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
          const SizedBox(height: 14),
          // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
          // 用户口径 2026-10-15）：原 M3 `FilledButton` 自写的 0xFF4397F7 平底
          // 换掉。几何沿用原值（盒高 34、横向内边距 18、字号 11、字重 w800），
          // 11dp 圆角并入规范的 [PetRadius.control]；M3 按钮没有按压缩放故
          // `feedback: none`。
          //
          // 外套 `Row(mainAxisSize: min)`：面片的内容层是 `Center`，`Column` +
          // `SizedBox(height:)` 都是「宽度松约束」，直接放进去会撑满整行；原来那颗
          // M3 `FilledButton` 是按内容宽（下限 64dp）收缩的小胶囊，这里按工程既有
          // 惯例（见 `pet_task_card.dart` 的行动芯片）用 `Row` 还原内容宽。
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 34,
                child: PetPrimaryActionButton(
                  key: const ValueKey('profile-orders-retry'),
                  label: messages.reloadLabel,
                  onTap: onRetry,
                  height: 34,
                  fontSize: PetTextSize.micro,
                  fontWeight: PetTextWeight.heavy,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                  semanticLabel: messages.reloadLabel,
                  feedback: PetPressFeedback.none,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 「我的」页内表面（主表面 / 二级面）的切换转场。
///
/// 与全 App 的页面路由转场（[buildPetSlideTransition] / [petSlideRoute]）同一份
/// 运动几何与时长：进入二级面时新面自右向左推入、上一面向左让位（-25%）；
/// 返回时当前面整体向右退出、上一面自左侧（-25%）推回。
///
/// 背景（用户口径 2026-11-03 逐字）：「我的订单点击进入效果怎么跟资产、相册不
/// 一样 应该是从右往左进入，返回就是从左往右」——「我的订单」这类二级面是
/// **页内 surface**（不是路由），此前是瞬时切换，跟「我的资产 / 我的相册」的
/// 路由转场手感不一致；这里就地补同一套左右推入/推出，页内 surface 与路由从此
/// 是同一份转场。
///
/// 只保留「当前面 + 正在退出的那一面」两层，用一个 [AnimationController] 驱动
/// （与路由一样：推入 [PetMotion.slow]、返回 [PetMotion.normal]），两层因此严格
/// 同步；转场结束立刻卸载退出的那一层——二级面在页面底图上是半透的，留着它会从
/// 新面的透明区域透出来。
///
/// 方向由 [depth]（`ProfilePageState.surfaceHistory` 的长度）判定：变深 = 推入，
/// 变浅 = 返回。首帧不播转场（直达「我的订单」「会员中心」等入口保持直出）。
class _ProfileSurfaceSwitcher extends StatefulWidget {
  const _ProfileSurfaceSwitcher({
    required this.surface,
    required this.depth,
    required this.builder,
  });

  final _ProfileSurface surface;
  final int depth;
  final Widget Function(_ProfileSurface surface) builder;

  @override
  State<_ProfileSurfaceSwitcher> createState() =>
      _ProfileSurfaceSwitcherState();
}

class _ProfileSurfaceSwitcherState extends State<_ProfileSurfaceSwitcher>
    with SingleTickerProviderStateMixin {
  /// 转场控制器：推入 [PetMotion.slow]、返回 [PetMotion.normal]，与
  /// `petSlideRoute` 的 `transitionDuration` / `reverseTransitionDuration` 一致。
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PetMotion.slow,
    reverseDuration: PetMotion.normal,
  );

  /// 与 `buildPetSlideTransition` 同一条曲线（进场 easeOutCubic、出场 easeInCubic）。
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// 当前展示的 surface（静止时就是 [widget.surface]）。
  late _ProfileSurface _surface;

  /// 正在被带走的那一层；转场结束（或被打断）后立刻卸载。
  _ProfileSurface? _outgoing;

  /// 本次切换的方向：为真 = 进二级面（新面自右推入、上一面向左让位）；
  /// 为假 = 返回（当前面向右退出、上一面自左推回）。
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _surface = widget.surface;
    // 静止态：进场层已经落位，首帧不播转场（直达「我的订单」等入口直出）。
    _controller.value = 1;
    _controller.addStatusListener(_handleStatus);
  }

  @override
  void didUpdateWidget(covariant _ProfileSurfaceSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.surface == _surface) return;
    // 上一轮还没播完就被打断：退出的那一层由新手接替，仍然最多只挂两层。
    _outgoing = _surface;
    _surface = widget.surface;
    _forward = widget.depth >= oldWidget.depth;
    if (_forward) {
      _controller
        ..value = 0
        // 转场只关心动画自身推进，TickerFuture 不需要被等待；显式 ignore 让
        // discarded_futures 不再把这两处级联调用当成漏掉的异步结果。
        ..forward().ignore();
    } else {
      _controller
        ..value = 1
        ..reverse().ignore();
    }
  }

  void _handleStatus(AnimationStatus status) {
    // 只认本轮转场的终点：`value = 0 / 1` 的赋值同样会改 status，那不算播完。
    final done =
        status ==
        (_forward ? AnimationStatus.completed : AnimationStatus.dismissed);
    if (!done || _outgoing == null) return;
    setState(() => _outgoing = null);
  }

  @override
  void dispose() {
    _controller.dispose();
    _curved.dispose();
    super.dispose();
  }

  /// 转场中某一层的位移：进场从屏幕外（推入）或左侧 -25%（返回时露出来）落到
  /// 原位；退出的那一层从原位让到 -25% 或整幅向右带走。
  Widget _surfaceLayer(_ProfileSurface surface, {required bool incoming}) {
    final Tween<Offset> offset;
    if (incoming) {
      offset = _forward
          ? Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
          : Tween<Offset>(begin: Offset.zero, end: const Offset(-0.25, 0));
    } else {
      offset = _forward
          ? Tween<Offset>(begin: Offset.zero, end: const Offset(-0.25, 0))
          : Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero);
    }
    // 叠在最上面的那一层：进入时是进场层，返回时是退场层。
    final top = incoming == _forward;
    // 与 `buildPetSlideTransition` 同款：整页包一层 `RepaintBoundary`，平移只搬
    // 已缓存的位图。退出的那一层不再接收点击（它正被带走，点到它不该再触发操作）。
    return KeyedSubtree(
      key: ValueKey<_ProfileSurface>(surface),
      child: IgnorePointer(
        ignoring: !incoming,
        child: RepaintBoundary(
          child: SlideTransition(
            position: offset.animate(_curved),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 「我的」页的二级面本身不铺底（页底由所在页面统一提供），转场时
                // 两层会互相透出来。给**叠在最上面**的那一层补上同一张页底，让它
                // 像路由转场那样整页不透明地盖住 / 揭开下面那一层；静止时这一格
                // 换成空占位，树形不变（页面子树不会因此重建丢状态）。
                if (top && _outgoing != null)
                  const PetIllustrationBackground()
                else
                  const SizedBox.shrink(),
                widget.builder(surface),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 系统「减少动效」：直接换面，与 `buildPetSlideTransition` 同一口径。
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.builder(widget.surface);
    }
    final outgoing = _outgoing;
    // 叠放顺序与路由一致：进入时新面盖在旧面之上；返回时正在退出的那一层盖在
    // 露出来的上一面之上，整幅向右带走。
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (outgoing != null && _forward)
          _surfaceLayer(outgoing, incoming: false),
        _surfaceLayer(_surface, incoming: true),
        if (outgoing != null && !_forward)
          _surfaceLayer(outgoing, incoming: false),
      ],
    );
  }
}

/// Profile 页二级面/会员浮层的**页面态** scope（性能批次 4 修正）。
///
/// 页面外壳只订阅 [profileShellStateOf] 里的少数字段，而二级面内部交互读的是
/// 页面态里的局部字段——会员档位（`selectedPlan`）、计费周期（`billingCycle`）、
/// 充值档位（`selectedTopupPoints`）、表单编辑（`editingXxx`）、注销勾选
/// （`deactivationAccepted`）、宠物列表（`profilePets`）等。这些字段必须有
/// 子树订阅，否则写入后没有任何 widget 重建：表现为「点白银/黄金铲屎官不切换」
/// 「勾选注销协议无反应」这类点不动的 bug。
///
/// 这里按**整对象**订阅而不是逐字段 select：页面态字段多且会继续增加，漏订阅
/// 一个就会静默不刷新（本 scope 正是为此而加）；订阅范围仅限当前二级面/浮层
/// 子树，页面外壳与主 Tab 外壳不受影响。
///
/// 必须用 [builder] 而不是直接返回 `child`：外壳不重建时 widget 实例相同，
/// Flutter 会短路更新，子树依然不会重建。
class _ProfileSurfaceStateScope extends ConsumerWidget {
  const _ProfileSurfaceStateScope({required this.entry, required this.builder});

  final ProfilePageEntry entry;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(profilePageStateProvider(entry));
    return builder(context);
  }
}

/// Profile 页数据子树 scope（§4 P1-2 / P1-1 收口）：在子树内部订阅数据状态，
/// 页面外壳不再随这些小字段变化整页重建；builder 闭包仍由页面构造，子树内
/// getter/方法语义与改造前一致。
///
/// 订阅面由 [ProfileDataSurface] 决定（口径唯一定义处：[watchProfileDataSurface]）：
/// 主页只订阅余额/任务中心与会员中心/档期；二级面按各自消费面订阅（设置等纯内容面
/// **零订阅**）。[watchIap] 作为独立设置型订阅保留。
class _ProfileDataScope extends ConsumerWidget {
  const _ProfileDataScope({
    required this.dataSurface,
    required this.builder,
    this.watchIap = false,
  });

  final ProfileDataSurface dataSurface;
  final Widget Function(BuildContext context) builder;
  final bool watchIap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    watchProfileDataSurface(ref, dataSurface);
    if (watchIap) ref.watch(iapProductsProvider);
    return builder(context);
  }
}

/// 帮助与反馈页底部「提交反馈」白卡的**屏幕级浮层**。
///
/// 2026-11-19 用户口径（逐字）：「关闭键盘的时候，底部的提交反馈模块是在上面，然后跟随着
/// 键盘往下移，最后到底部的，应该是一直固定在底部的」——footer 放在 `Scaffold.body` 里时
/// 会随键盘压缩（body = 屏高 − viewInsets），收起过程中只能贴着键盘上沿往下滑；挂到
/// Overlay 后位置只认屏幕底，键盘弹起时被键盘盖住、滑走时原地露出，全程不动。
///
/// 从树上移除（离开帮助页 / 切面）时 `OverlayPortal` 会自己把 overlay 子项带走，不需要
/// 手动 hide。
/// **钉在屏幕底**的页脚浮层（帮助与反馈 / 宠物详情共用）。
///
/// 为什么要挂 Overlay：页脚若挂在 `ProfileUtilityPage` 的 body footer 上，Scaffold 的
/// `resizeToAvoidBottomInset` 会把 body 压矮、页脚被顶到键盘上沿。挂到根 Overlay 后位置
/// 只认屏幕底——键盘弹起时被系统键盘盖住、收起时原地露出，全程不动；内容区照旧按键盘
/// 收缩，输入框不会被挡住。
class _ScreenFooterOverlay extends StatefulWidget {
  const _ScreenFooterOverlay({
    required this.footer,
    required this.child,
    super.key,
  });

  final Widget footer;
  final Widget child;

  @override
  State<_ScreenFooterOverlay> createState() => _ScreenFooterOverlayState();
}

class _ScreenFooterOverlayState extends State<_ScreenFooterOverlay> {
  final OverlayPortalController _controller = OverlayPortalController();

  /// 立即收起浮层（由「我的」页在返回帮助页 surface 前调用）。
  void hideNow() {
    if (_controller.isShowing) _controller.hide();
  }

  @override
  void initState() {
    super.initState();
    // build 期间不能改 Overlay，等这一帧结束再显示。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.show();
    });
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _controller,
      overlayChildBuilder: (context) => Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PetLayout.contentMaxWidth,
            ),
            child: widget.footer,
          ),
        ),
      ),
      child: widget.child,
    );
  }
}
