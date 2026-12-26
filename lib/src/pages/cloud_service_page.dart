import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_models.dart';
import '../orders/cloud_service_controller_notifier.dart';
import '../orders/orders_messages.dart';
import '../orders/orders_models.dart';
import '../payments/device_service_payment_runner.dart';
import '../payments/service_payment_channels.dart';
import '../payments/service_purchase_controller_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_footer_safe_area.dart';
import 'devices_cloud_service_widgets.dart';
import 'devices_common.dart';
import 'devices_message_detail_widgets.dart';
import 'profile_page.dart';

import '../theme/pet_typography.dart';

/// 云存储套餐在服务端 `packageType` 里的取值（`1/2/3/5` 属云回看，本页售 5）。
const String _cloudPackageType = '5';

/// 云回看（云存储权益）开通页。
///
/// **服务支付化改造（§C3）后本页为法币购买**：可售档位来自
/// `GET /furball_home/orders/devices/{deviceId}/service_packages` 的
/// `availablePackages`（名称、描述、价格、划线原价、周期与 App Store 商品 ID
/// 全部以服务端目录为准，客户端不本地改写）；下单走
/// `POST .../service_packages/purchase` 创建待支付订单，支付渠道拉起、回到前台的
/// 等待窗口与待确认轮询交给 `ServicePurchaseControllerNotifier`。
///
/// 改造前这里是毛球直购：先比余额、不足弹「购买毛球」、充足弹二次确认后扣毛球。
/// **毛球预检与余额传参已整体删除**（`cloudBalance` 不再是本页参数）；
/// 权益仍以 `device_service_packages` 台账为唯一真实来源。
class CloudServicePage extends ConsumerStatefulWidget {
  const CloudServicePage({
    super.key,
    required this.onCloudActivated,
    required this.onNotice,
    this.onBack,
    this.preferredLicense,
  });

  /// 支付成功且权益生效后回调入口页（入口页据此刷新设备套餐台账）。
  final ValueChanged<int> onCloudActivated;

  final ValueChanged<String> onNotice;
  final VoidCallback? onBack;

  /// 入口设备 license（可选）：从某台设备的回看页 / 消息里进来开通时传当前设备的
  /// license，把开通目标默认锁到这台设备上。
  ///
  /// 云回看权益按设备的摄像头能力（`camera_ability=1`）绑定，带摄像头的喂食器同样
  /// 适用；不传时维持原口径——回退账号下第一台带摄像头设备。
  final String? preferredLicense;

  @override
  ConsumerState<CloudServicePage> createState() => _CloudServicePageState();
}

class _CloudServicePageState extends ConsumerState<CloudServicePage> {
  String _selectedRetention = '7';
  String _selectedCycle = 'month';
  DeviceSummary? _selectedDevice;

  /// 底栏服务协议勾选态（2026-11-25 用户口径：协议行改成勾选模块）。
  /// 默认不勾；未勾选点支付渠道只提示、不放行。
  bool _agreementAgreed = false;
  final ScrollController _cloudScrollController = ScrollController();

  /// 目录与下单都以**用户设备关系 ID** 为 key（服务端按它校验设备归属与能力）。
  /// 用户没显式选择、入口也没带 preferredLicense、账号下又没有带摄像头设备时为空串：
  /// 此时不加载目录（页面展示兜底目录），下单前提示先选择设备。
  String get _deviceId => _resolvedDeviceId ?? '';

  /// 已经按哪个设备 ID 发起过目录请求：设备清单可能晚于页面就绪（入口只带了
  /// license），清单到货后按解析出的设备补拉一次，同一设备不重复请求。
  String _catalogDeviceId = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureCatalogForCurrentDevice();
    });
    // `order_service.service_view`：云存储落地页曝光（packageType=1 云回看）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analyticsClientProvider)
          .track(
            AnalyticsEventKey.serviceView2,
            etype: AnalyticsEtype.page,
            pageId: AnalyticsPageId.orderCloudService,
            params: <String, Object?>{
              'packageType': _cloudPackageType,
              'entryPoint': widget.preferredLicense == null
                  ? 'profile'
                  : 'device',
            },
          );
    });
  }

  /// 按当前解析出的设备补拉目录（幂等）。
  void _ensureCatalogForCurrentDevice() {
    final deviceId = _deviceId;
    if (deviceId.isEmpty || deviceId == _catalogDeviceId) return;
    _catalogDeviceId = deviceId;
    unawaited(ref.read(cloudServiceStateProvider(deviceId).notifier).load());
  }

  /// 入口设备（按 license 从设备清单解析，只认带摄像头的设备）。
  DeviceSummary? get _preferredDevice {
    final license = widget.preferredLicense?.trim() ?? '';
    if (license.isEmpty) return null;
    for (final device in ref.read(deviceListStateProvider).devices) {
      if (device.license?.trim() == license) {
        return device.hasCamera ? device : null;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _cloudScrollController.dispose();
    super.dispose();
  }

  void _goBack() {
    // 埋点：支付进行中用户主动返回 ⇒ `abandoned{reason: user_exit}`；
    // 没有在飞的尝试时（submitting=false）自动 no-op。
    ref.read(servicePurchaseControllerProvider.notifier).abandonUserExit();
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).pop();
  }

  /// 打开「帮助与反馈」：该页只存在于「我的」页的二级表面里、没有独立路由，
  /// 因此按既有直达口径 push 一个 `ProfilePage(openHelp: true)`
  /// （与毛球增购的 `ProfilePage(openTopup: true)` 同一接法）；返回后仍停在本页。
  void _openHelp() {
    unawaited(
      Navigator.of(context).push(
        petSlideRoute<void>(
          pageBuilder: (_) => const ProfilePage(openHelp: true),
        ),
      ),
    );
  }

  void _selectCombo(CloudComboOption option) {
    if (_selectedRetention == option.retentionId &&
        _selectedCycle == option.cycleId) {
      return;
    }
    // `order_service.package_select`：选档位。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.packageSelect,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.orderCloudService,
          params: <String, Object?>{
            'packageId': option.packageId,
            'packageCode': option.packageId,
            'packageType': _cloudPackageType,
            'priceMinor': option.priceMinor,
            'deviceId': _deviceId,
          },
        );
    setState(() {
      _selectedRetention = option.retentionId;
      _selectedCycle = option.cycleId;
    });
  }

  /// 打开「选择套餐」底部弹窗（底栏「立即开通」唯一入口）。
  ///
  /// 2026-11-25 用户口径（逐字）：「点击后底部弹窗拉起，弹窗是选择套餐，然后里面
  /// 就是一个个套餐」——套餐选择、协议勾选与支付渠道全部收进弹窗。
  Future<void> _openPlanSheet() async {
    final state = ref.read(cloudServiceStateProvider(_deviceId));
    final channels = _resolveChannels(state);
    final bool paid = await showCloudPlanSheet(
      context,
      options: _optionsFor(state),
      selectedRetention: _selectedRetention,
      selectedCycle: _selectedCycle,
      onSelect: _selectCombo,
      onPay: (method) {
        // 以 `true` 关闭弹层：`showCloudPlanSheet` 据此区分「已选渠道并发起支付」
        // 与「关闭未买」，后者由本次调用的返回值补 `abandoned{panel_close}`。
        // maybePop 返回的 Future 这里不关心（弹窗自己在下一帧关），
        // 显式 unawaited，避免 discarded_futures（§43 门禁）。
        if (mounted) unawaited(Navigator.of(context).maybePop(true));
        unawaited(_activateCloudService(method));
      },
      plansLoading: state.isLoading,
      plansError: state.error,
      onRetryPlans: () => unawaited(
        ref.read(cloudServiceStateProvider(_deviceId).notifier).load(),
      ),
      enabled: !state.isLoading && !state.hasError,
      showWechat: channels.showWechat,
      showAlipay: channels.showAlipay,
      showApple: channels.showApple,
      agreementAgreed: _agreementAgreed,
      onAgreementChanged: (value) {
        if (mounted) setState(() => _agreementAgreed = value);
      },
    );
    if (!mounted) return;
    if (!paid) {
      // 埋点：套餐浮层被用户关闭（未选渠道即退出）⇒ `abandoned{panel_close}`；
      // 与形象 / 智能喂食 / 小屋锁层的口径一致。
      ref.read(servicePurchaseControllerProvider.notifier).abandonPanelClosed();
    }
  }

  /// 从底部拉出设备选择面板，选择云回看适用的设备。
  ///
  /// 目录与下单都按设备校验归属与摄像头能力，换设备后必须重新取数。
  Future<void> _pickDevice() async {
    final device = await showCloudDevicePicker(
      context,
      selectedDeviceId: _selectedDevice?.deviceId ?? _preferredDevice?.deviceId,
    );
    if (device == null || !mounted) return;
    setState(() => _selectedDevice = device);
    _ensureCatalogForCurrentDevice();
  }

  /// 当前可用套餐目录：服务端目录加载后以其为准，未加载（预览兜底）用
  /// 本地兜底目录。
  Map<String, CloudRetentionPlan> _catalogFor(CloudServiceState state) {
    if (state.offers.isEmpty) return cloudRetentionPlans;
    final catalog = cloudRetentionPlansFromServer(state.offers);
    return catalog.isEmpty ? cloudRetentionPlans : catalog;
  }

  /// 首屏套餐小卡片列表：服务端目录加载后以其为准，未加载用本地兜底列表。
  List<CloudComboOption> _optionsFor(CloudServiceState state) {
    if (state.offers.isEmpty) return cloudComboOptions;
    final options = cloudComboOptionsFromPlans(state.offers);
    return options.isEmpty ? cloudComboOptions : options;
  }

  /// 解析当前选中套餐；目录刷新后原选中套餐不存在时回退到目录第一项。
  CloudServiceSelection _resolveSelection(
    Map<String, CloudRetentionPlan> catalog,
  ) {
    final retention = catalog[_selectedRetention];
    final cycle = retention?.cycles[_selectedCycle];
    if (retention != null && cycle != null) {
      return CloudServiceSelection(
        retention: retention,
        cycle: cycle,
        cycleId: _selectedCycle,
      );
    }
    final first = catalog.entries.first;
    final firstCycleId = first.value.cycles.keys.first;
    return CloudServiceSelection(
      retention: first.value,
      cycle: first.value.cycles[firstCycleId]!,
      cycleId: firstCycleId,
    );
  }

  /// 适用设备展示文案：显式选择或入口锁定的设备显示设备名；都没锁定时
  /// 回退「当前 1 台可用设备」/「暂无可用设备」。
  String _deviceLabelFor(
    DeviceListState deviceList,
    OrdersMessageCatalog messages,
  ) {
    final selected = _selectedDevice;
    if (selected != null) return selected.name;
    final preferred = _preferredDevice;
    if (preferred != null) return preferred.name;
    final hasCameraDevice = deviceList.devices.any(
      (device) => device.hasCamera,
    );
    return hasCameraDevice
        ? messages.cloudCameraOneLabel
        : messages.cloudCameraNoneLabel;
  }

  /// 开通目标设备：优先用户显式选择的设备，其次入口带进来的设备（按 license），
  /// 最后回退到设备列表第一台带摄像头设备；都没有时为空。
  String? get _resolvedDeviceId {
    final selected = _selectedDevice;
    if (selected != null) return selected.deviceId;
    final preferred = _preferredDevice;
    if (preferred != null) return preferred.deviceId;
    final state = ref.read(deviceListStateProvider);
    for (final device in state.devices) {
      if (device.hasCamera) return device.deviceId;
    }
    return null;
  }

  /// 当前账号 + 所选档位的渠道可见性（**唯一判定**：底栏按钮、购买须知支付方式行
  /// 与点击兜底三处同源，改口径只改 `resolveServicePaymentChannels` 一处）。
  ///
  /// 服务端目录未加载（`offers` 为空 → 页面在用本地兜底目录）时传 `null`：那是
  /// 「当前还没有档位」，不是「档位未上架」，因此不出渠道也不给未上架提示。
  ServicePaymentChannels _resolveChannels(CloudServiceState state) {
    return resolveServicePaymentChannels(
      applePayEnabled: state.applePayEnabled,
      appleProductId: state.offers.isEmpty
          ? null
          : _resolveSelection(_catalogFor(state)).appleProductId,
    );
  }

  /// 直接支付方式下单：底栏点「微信支付 / 支付宝 / Subscribe」→ 法币下单 →
  /// 拉起渠道 → 轮询权益生效。
  ///
  /// 支付渠道由底栏按钮决定；**不再弹「确认订单」浮层**——点支付就直接去拉渠道
  /// （用户口径 2026-10-12：中间那个确认订单弹窗不要，与全能 AI 页、会员中心、
  /// 增购毛球同一口径）。其余与改造前一致：不再有毛球余额预检与「购买毛球」引导，
  /// 改为服务端按目录实时价复核（价格不一致时不产生订单，提示按新目录重新确认）。
  Future<void> _activateCloudService(OrdersPaymentMethod method) async {
    final messages = ref.read(ordersMessagesProvider);
    final paymentMessages = ref.read(paymentMessagesProvider);
    // 2026-11-25：服务协议勾选是**下单门禁**——未勾选时这里兜底拦一次（底栏按钮
    // 也会先弹提示，但这条入口是唯一真相，任何渠道、任何调用路径都绕不过）。
    if (!_agreementAgreed) {
      widget.onNotice(ref.read(deviceMessagesProvider).cloudAgreementRequired);
      return;
    }
    final state = ref.read(cloudServiceStateProvider(_deviceId));
    final channels = _resolveChannels(state);
    // 点击兜底：按与按钮渲染同一条判定再拦一次（白名单 iOS 账号不走钱包渠道、
    // 其余账号不在 iOS 上走内购），避免出现「按钮没渲染却下得了单」的口径漏洞。
    if (method == OrdersPaymentMethod.apple && !channels.showApple) {
      widget.onNotice(paymentMessages.planAppStoreUnsupported);
      return;
    }
    if (method != OrdersPaymentMethod.apple &&
        !channels.showWechat &&
        !channels.showAlipay) {
      widget.onNotice(paymentMessages.appStoreSubscriptionRequired);
      return;
    }
    if (state.submitting) return;
    final selection = _resolveSelection(_catalogFor(state));
    final deviceId = _resolvedDeviceId;
    if (deviceId == null) {
      widget.onNotice(messages.cameraRequiredNotice);
      return;
    }
    final outcome = await ref
        .read(cloudServiceStateProvider(deviceId).notifier)
        .purchase(
          packageId: selection.packageId,
          expectedPriceMinor: selection.priceMinor,
          paymentMethod: method,
        );
    if (!mounted) return;
    // `order_service.activate_result`：激活/下单接口的结论（支付七段由
    // `order_pay` 编排器统一上报，这里只报本流程这一段）。
    final activateCode = switch (outcome) {
      CloudServicePurchasePlaced() => null,
      CloudServicePurchaseDeviceMismatch() => 'CLOUD_DEVICE_MISMATCH',
      CloudServicePurchasePlanMissing() => 'CLOUD_PLAN_MISSING',
      CloudServicePurchasePriceChanged() => 'ORDER_PRICE_CHANGED',
      CloudServicePurchaseFailed() => 'CLOUD_ACTIVATE_FAILED',
    };
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.activateResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.orderCloudService,
          params: <String, Object?>{
            'ok': activateCode == null,
            'packageType': _cloudPackageType,
            'code': ?activateCode,
          },
        );
    switch (outcome) {
      case CloudServicePurchasePlaced(:final result):
        await _payPlacedOrder(result, selection, method);
      case CloudServicePurchaseDeviceMismatch():
        widget.onNotice(messages.cloudDeviceNotCameraNotice);
      case CloudServicePurchasePlanMissing():
        widget.onNotice(messages.cloudPlanCatalogChangedNotice);
      case CloudServicePurchasePriceChanged():
        widget.onNotice(messages.cloudPlanPriceChangedNotice);
      case CloudServicePurchaseFailed(:final message):
        if (message.isNotEmpty) widget.onNotice(message);
    }
  }

  /// 待支付订单的支付编排：交给三个落地页共用的执行器。
  Future<void> _payPlacedOrder(
    OrdersDevicePackagePurchaseResult result,
    CloudServiceSelection selection,
    OrdersPaymentMethod method,
  ) {
    return DeviceServicePaymentRunner(
      ref: ref,
      flow: ServicePurchaseFlow.deviceService,
      probeEntitlement: () async {
        await ref.read(cloudServiceStateProvider(_deviceId).notifier).refresh();
        return ref
            .read(cloudServiceStateProvider(_deviceId))
            .hasActiveCloudPlayback;
      },
      onPaid: () => _finishPaid(selection),
      onNotice: widget.onNotice,
    ).run(
      order: result,
      method: method,
      appleProductId: selection.appleProductId,
    );
  }

  /// 权益已生效后的统一收尾：通知入口页刷新台账、弹开通成功、返回云回看页。
  Future<void> _finishPaid(CloudServiceSelection selection) async {
    if (!mounted) return;
    widget.onCloudActivated(selection.priceMinor);
    final ok = await showCloudActivateSuccessDialog(
      context,
      retentionLabel: selection.retention.label,
      days: selection.retention.days,
    );
    if (ok == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = cloudServiceStateProvider(_deviceId);
    final cloudState = ref.watch(provider);
    // 支付编排器的用户可见提示（支付处理中 / 已完成 / 确认超时）：token 单调递增，
    // 只在真正产生新提示时弹一次。
    ref.listen(
      servicePurchaseControllerProvider.select((state) => state.notice?.token),
      (previous, next) {
        if (next == null || next == previous) return;
        final message = ref
            .read(servicePurchaseControllerProvider)
            .notice
            ?.message;
        if (message == null || message.isEmpty) return;
        widget.onNotice(message);
      },
    );
    // 服务端目录加载完成后，原选中套餐可能已不在目录中：同步选中态到
    // 目录第一项，保证高亮、底部栏与确认弹窗一致。
    ref.listen(provider, (previous, next) {
      if (previous == null ||
          identical(previous.offers, next.offers) ||
          next.offers.isEmpty) {
        return;
      }
      final catalog = cloudRetentionPlansFromServer(next.offers);
      final retention = catalog[_selectedRetention];
      if (retention == null || !retention.cycles.containsKey(_selectedCycle)) {
        final first = catalog.entries.first;
        setState(() {
          _selectedRetention = first.key;
          _selectedCycle = first.value.cycles.keys.first;
        });
      }
    });
    final catalog = _catalogFor(cloudState);
    final options = _optionsFor(cloudState);
    final selection = _resolveSelection(catalog);
    final messages = ref.watch(ordersMessagesProvider);
    final deviceList = ref.watch(deviceListStateProvider);
    // 设备清单可能晚于本页就绪（入口只带了 preferredLicense，清单还在飞）：
    // 解析出目标设备后补拉一次目录，避免停在「无可用设备」的兜底态。
    if (_deviceId.isNotEmpty && _deviceId != _catalogDeviceId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureCatalogForCurrentDevice();
      });
    }
    final deviceLabel = _deviceLabelFor(deviceList, messages);
    final deviceMessages = ref.watch(deviceMessagesProvider);
    final plansReady = !cloudState.isLoading && !cloudState.hasError;
    // 渠道可见性（唯一判定）：**只作用于 iOS**——Android 与其他平台固定微信 + 支付宝；
    // iOS 白名单账号只走 App Store 订阅（档位已上架时只渲染 Subscribe，未上架时不出
    // 渠道并给提示），iOS 非白名单账号与 Android 同口径。底栏高度随之变化，
    // 滚动区 bottom 必须与之一致。
    final channels = _resolveChannels(cloudState);
    final safeTop = MediaQuery.paddingOf(context).top;
    // 底栏自己让底部安全区（见 `CloudServiceBottomBar.heightFor` 的 2026-11-17
    // 说明）：滚动区 bottom 必须与栏的实高用同一份计算，否则最后一段内容会被盖住
    // 或底部空出一整格。iOS 上安全区只折算一半，与底栏内部同一口径。
    final safeBottom = petFooterSafeBottom(context);
    // 2026-10-08（第二轮口径）：本页并入全 App 极光底——原来的整页冷灰白
    // （`cloudPageBackground`）换成共享极光底，页面自绘顶栏本来就是透明的，
    // hero / 套餐卡 / 底栏这些「云回看皮肤」一行未动。
    return PetAuroraScaffold(
      body: Stack(
        key: const ValueKey('cloud-service-page'),
        children: [
          Positioned(
            key: const ValueKey('cloud-service-page-scroll-viewport'),
            top: safeTop + PetSizes.pageHeaderHeight,
            right: 0,
            bottom: CloudServiceBottomBar.heightFor(safeBottom: safeBottom),
            left: 0,
            child: SingleChildScrollView(
              key: const ValueKey('cloud-service-page-scroll'),
              controller: _cloudScrollController,
              primary: false,
              clipBehavior: Clip.hardEdge,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: CloudServiceContent(
                selection: selection,
                options: options,
                plansLoading: cloudState.isLoading,
                plansError: cloudState.error,
                onRetryPlans: () =>
                    unawaited(ref.read(provider.notifier).load()),
                selectedRetention: _selectedRetention,
                selectedCycle: _selectedCycle,
                onComboSelected: _selectCombo,
                deviceLabel: deviceLabel,
                onDeviceTap: _pickDevice,
                paymentChannels: channels,
                onOpenHelp: _openHelp,
              ),
            ),
          ),
          Positioned(
            top: safeTop,
            right: 0,
            left: 0,
            child: SizedBox(
              key: const ValueKey('cloud-service-page-header'),
              height: PetSizes.pageHeaderHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: DeviceMessageBackButton(
                          onTap: _goBack,
                          semanticLabel: messages.cloudServiceBackLabel,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        messages.cloudServicePageTitle,
                        textAlign: TextAlign.center,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          // 2026-11-12：页头标题统一 20。
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            left: 0,
            child: CloudServiceBottomBar(
              // 2026-11-25 用户口径：「底部还是一个立即开通的按钮，点击后底部
              // 弹窗拉起，弹窗是选择套餐」→「立即开通的底部模块上面要链接一个
              // 切换设备模块」——按钮上方补一行「设备名 + 切换」。
              label: deviceMessages.subscribeNowLabel,
              onOpenPlans: _openPlanSheet,
              deviceLabel: deviceLabel,
              onDeviceTap: _pickDevice,
              switchLabel: deviceMessages.cloudSwitchDeviceLabel,
              enabled: plansReady,
            ),
          ),
        ],
      ),
    );
  }
}
