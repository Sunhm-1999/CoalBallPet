import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../activity/activity_location_service.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../pet_policy/pet_policy_catalog.dart';
import '../pet_policy/pet_policy_messages.dart';
import '../pet_policy/pet_policy_models.dart';
import '../theme/pet_policy_tokens.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_policy_region_picker.dart';
import '../widgets/pet_policy_widgets.dart';

import '../theme/pet_typography.dart';

/// 「养宠政策」页：进页先定位当前城市，再展示该城市的四档政策内容。
///
/// 版式：顶栏（返回 + 居中标题 + 右上角城市胶囊）→ 暖白横幅（城市养犬政策 +
/// 「依法办证 争做文明养犬人」+ 政策图标）→ 通用分段页签 → 暖白内容卡；整页背景
/// 走全 App 统一的 `PetAppBackground`。
///
/// 右上角城市胶囊点开是**省市两列选择器**（左省右市、可上下滑动，取消 / 确认），
/// 见 `widgets/pet_policy_region_picker.dart`；选择器覆盖全国省市，未收录的城市
/// 回落全国通用档并提示「暂未收录 XX 的政策」。
///
/// ## 数据来源
///
/// 政策正文走包内离线目录 [petPolicyCities]（服务端没有对应接口）：每座城市收
/// 管理条例原文摘录、狗证办理（条件/材料/流程/费用/时限/线上渠道/注意事项）、
/// 线下办理点与禁养品种，并带来源链接与更新时间；页尾统一展示，信息可追溯。
/// 未收录城市回落「全国通用政策」，并在内容卡顶部说明当前展示的是哪一档。
///
/// ## 定位
///
/// 复用全 App 的手机定位（`activityLocationServiceProvider`）与高德逆地理
/// （`activityReverseGeocoderProvider`）：坐标 → 城市 + 区县。顶栏优先显示区县
///（参考图里的「余杭区」），政策正文按城市匹配。定位失败或被拒绝时**不阻塞阅读**：
/// 继续展示全国通用政策，并给「重新定位 / 去开启定位 / 选择城市」三个出口。
///
/// 首次进页、结果还没回来时**正文整块不渲染**（只显示「正在定位当前城市…」），避免先铺一屏
/// 全国通用政策、定位成功后再整块跳变；拿到过结果之后再重新定位，正文保持不动。
class PetPolicyPage extends ConsumerStatefulWidget {
  const PetPolicyPage({super.key});

  @override
  ConsumerState<PetPolicyPage> createState() => _PetPolicyPageState();
}

class _PetPolicyPageState extends ConsumerState<PetPolicyPage>
    with WidgetsBindingObserver {
  /// 横幅顶边留白 + 横幅高度。
  ///
  /// 滚到这个偏移时横幅刚好完全离开视口，内容卡落在 pinned 页签条下面；
  /// 切页签时把内容卡顶回这里，读的是新一档的开头，而不是停在上一档的
  /// 同一条滚动偏移上。
  static const double _contentStart = 10 + PetPolicyStyle.heroHeight;

  final ScrollController _scroll = ScrollController();

  PetPolicyCity _city = petPolicyNationalCity;
  PetPolicySection _section = PetPolicySection.regulation;
  PetPolicyLocationStatus _status = PetPolicyLocationStatus.locating;

  /// 逆地理返回的区县（顶栏展示用；手动选城市后清空）。
  String _district = '';

  /// 逆地理返回的城市名（未收录时用它写提示，如「暂未收录佛山市的政策」）。
  String _geoCityName = '';

  /// 最近一次定位权限检查结果：决定提示条给「去开启定位」还是「重新定位」。
  ActivityLocationCheck? _lastCheck;

  /// 本页是否已经向系统发起过一次定位权限申请。
  ///
  /// 首次点「去开启」先走系统授权框；用户拒绝后再点才跳系统设置页，避免每次都只
  /// 打开设置、永远见不到标准授权弹窗。
  bool _permissionAsked = false;

  bool _locating = false;

  /// 是否已经拿到过定位结果（成功 / 未收录 / 失败 / 被拒绝都算）。
  ///
  /// 用户口径 2026-10-19（逐字）：「进入养宠政策，等定位好了，再出现下面的文案呀」——
  /// 首次进页、结果还没回来时整块正文都不进树，只显示「正在定位当前城市…」；一旦有过结果，
  /// 之后再点「重新定位」就不再把正文藏起来（不然用户眼前的内容会闪一下消失），只在顶栏
  /// 城市胶囊里转圈。
  bool _contentReady = false;

  /// 定位请求代号：手动选城市后 +1，让还在路上的定位结果作废，
  /// 避免「刚选完北京，旧定位把页面又切回杭州」。
  int _locateGeneration = 0;

  /// 用户点过「去开启」、正在系统设置页里：回到前台时补一次定位。
  ///
  /// 用户口径 2026-10-21（逐字）：「我没给定位权限，进入养宠政策页面会一直闪」——
  /// 改前 `didChangeAppLifecycleState(resumed)` 只要状态是 denied / failed 就自动重试，
  /// 每次重试又会发一次权限请求，系统弹窗一开一关再触发 resumed，画面在「定位中」与
  /// 「没有权限」之间反复切。现在只有从设置页返回才自动重试。
  bool _awaitingSettingsReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_locate());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从系统设置里开了定位再回来：自动补一次定位，不用用户再点「去开启」。
    //
    // 用户口径 2026-10-21（逐字）：「我没给定位权限，进入养宠政策页面会一直闪」——
    // 改前只要状态是 denied / failed，每次回到前台都自动重试：会再次发起权限请求，
    // 系统弹窗一开一关又触发 resumed，画面就在「定位中」与「没有权限」之间反复闪。
    // 现在只有**用户点过「去开启」、从设置页返回**（[_awaitingSettingsReturn]）才自动
    // 重试；普通 resumed 只对「定位失败（非权限）」补一次。
    if (state != AppLifecycleState.resumed) return;
    if (_awaitingSettingsReturn) {
      _awaitingSettingsReturn = false;
      unawaited(_locate());
      return;
    }
    if (_status == PetPolicyLocationStatus.failed) {
      unawaited(_locate());
    }
  }

  // ———————————————— 定位 ————————————————

  /// 上报城市加载结果（04-A §12 `pet_knowledge.policy_city_load_result`）。
  ///
  /// `cityLevel`：`hit` = 命中收录城市；`fallback` = 回落全国通用档（未收录 / 定位失败 /
  /// 权限被拒 —— 页面此时**确实**降级展示全国政策，所以 `ok` 与 `cityLevel` 是两个维度）。
  void _trackCityLoad({
    required bool ok,
    required String cityLevel,
    required Stopwatch watch,
    String? code,
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.policyCityLoadResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.petPolicy,
          flowId: AnalyticsFlowId.petKnowledge,
          params: <String, Object?>{
            'ok': ok,
            'cityLevel': cityLevel,
            'code': ?code,
            'costMs': watch.elapsedMilliseconds,
          },
        );
  }

  /// 定位当前城市。
  ///
  /// [requestPermission] 默认 false：进入页面 / 回到前台都是**静默检查**，不弹系统
  /// 定位权限框（vivo 审核场景 7 口径，2026-11-11）；只有用户点「重新定位 / 去开启」
  /// 这类主动动作才传 true。
  Future<void> _locate({bool requestPermission = false}) async {
    if (_locating || !mounted) return;
    if (requestPermission) _permissionAsked = true;
    _locating = true;
    final generation = ++_locateGeneration;
    setState(() => _status = PetPolicyLocationStatus.locating);

    final service = ref.read(activityLocationServiceProvider);
    final Stopwatch cityWatch = Stopwatch()..start();
    try {
      final check = await service.ensureLocationAccess(
        requestPermission: requestPermission,
      );
      if (!mounted || generation != _locateGeneration) return;
      _lastCheck = check;
      if (!check.isReady) {
        setState(() {
          _contentReady = true;
          _status = check.isBlocked
              ? PetPolicyLocationStatus.denied
              : PetPolicyLocationStatus.failed;
        });
        _trackCityLoad(
          ok: false,
          cityLevel: 'fallback',
          code: check.isBlocked
              ? 'CLIENT_LOCATION_DENIED'
              : 'CLIENT_LOCATION_UNAVAILABLE',
          watch: cityWatch,
        );
        return;
      }

      final location = await service.getCurrentPhoneLocation(
        requestPermission: requestPermission,
      );
      if (!mounted || generation != _locateGeneration) return;
      if (location == null) {
        setState(() {
          _contentReady = true;
          _status = PetPolicyLocationStatus.failed;
        });
        _trackCityLoad(
          ok: false,
          cityLevel: 'fallback',
          code: 'CLIENT_LOCATION_FAILED',
          watch: cityWatch,
        );
        return;
      }

      final geocode = await ref
          .read(activityReverseGeocoderProvider)
          .geocode(latitude: location.latitude, longitude: location.longitude);
      if (!mounted || generation != _locateGeneration) return;

      final city = petPolicyCityForGeoName(geocode.city);
      final rawCity = (geocode.city ?? '').trim();
      setState(() {
        _contentReady = true;
        _geoCityName = rawCity;
        _district = geocode.district?.trim() ?? '';
        if (city == null) {
          _city = petPolicyNationalCity;
          _status = rawCity.isEmpty
              ? PetPolicyLocationStatus.failed
              : PetPolicyLocationStatus.unsupported;
        } else {
          _city = city;
          _status = PetPolicyLocationStatus.located;
        }
      });
      _trackCityLoad(
        ok: true,
        cityLevel: city == null ? 'fallback' : 'hit',
        watch: cityWatch,
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _contentReady = true;
        _status = PetPolicyLocationStatus.failed;
      });
      _trackCityLoad(
        ok: false,
        cityLevel: 'fallback',
        code: 'CLIENT_LOCATION_FAILED',
        watch: cityWatch,
      );
    } finally {
      _locating = false;
    }
  }

  Future<void> _pickCity() async {
    final messages = ref.read(petPolicyMessagesProvider);
    final Stopwatch cityWatch = Stopwatch()..start();
    final picked = await showPetPolicyRegionPicker(
      context: context,
      messages: messages,
      selectedCityName: _city.isNational ? null : _city.name,
      fallbackCityName: _geoCityName,
    );
    if (!mounted || picked == null) return;
    final resolved = petPolicyCityForGeoName(picked.cityName);
    _locateGeneration += 1;
    _locating = false;
    setState(() {
      _contentReady = true;
      _geoCityName = picked.cityName;
      _district = '';
      if (resolved == null) {
        // 省市级选择器覆盖全国，未收录的城市不能「假装」有政策：回落全国通用档，
        // 顶栏仍显示用户选的城市，正文顶部提示「暂未收录 XX 的政策」。
        _city = petPolicyNationalCity;
        _status = PetPolicyLocationStatus.unsupported;
      } else {
        _city = resolved;
        _status = PetPolicyLocationStatus.manual;
      }
    });
    // 手工选城市同样是一条「城市加载」：命中的收录城市记 hit，未收录回落全国记 fallback。
    _trackCityLoad(
      ok: true,
      cityLevel: resolved == null ? 'fallback' : 'hit',
      watch: cityWatch,
    );
    _revealContent();
  }

  /// 打开系统设置页让用户开启定位。
  ///
  /// 平台行为（`ActivityLocationService.openSettings` → geolocator）：
  /// * **Android**：权限被拒 → `openAppSettings()`（应用详情页，可开「位置」权限）；
  ///   定位服务关闭 → `openLocationSettings()`（系统「位置信息」开关页）。
  /// * **iOS**：两者都走 `UIApplication.openSettingsURLString`，即本 App 的系统设置页
  ///   （「位置」开关就在里面）。
  ///
  /// 不再在 `openSettings` 之后立刻 `_locate()`：那样「回到前台」与「这里主动定位」
  /// 会各跑一次，画面在定位中与结果之间连跳两下（用户口径 2026-10-21「一直闪」）。
  /// 现在只在**设置页确实被打开**时置 [_awaitingSettingsReturn]，由
  /// `didChangeAppLifecycleState` 在真正回到前台时补一次。
  Future<void> _openLocationSettings() async {
    final check = _lastCheck;
    if (check == null ||
        (check.status == PhoneLocationStatus.permissionDenied &&
            !_permissionAsked)) {
      // 还没拿到过权限检查结果，或用户从未见过系统授权框（例如首次就点「去开启」）：
      // 先走一次用户主动触发的系统授权流程，别一上来就把人丢进设置页。
      await _locate(requestPermission: true);
      return;
    }
    final opened = await ref
        .read(activityLocationServiceProvider)
        .openSettings(check);
    if (opened && mounted) _awaitingSettingsReturn = true;
  }

  // ———————————————— 页签 ————————————————

  void _selectSection(PetPolicySection section) {
    if (section == _section) return;
    setState(() => _section = section);
    if (_scroll.hasClients && _scroll.offset > _contentStart + 1) {
      _revealContent();
    }
  }

  /// 把内容卡顶到 pinned 页签条下面（见 [_contentStart]）。
  void _revealContent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = math.min(_contentStart, _scroll.position.maxScrollExtent);
      if ((_scroll.offset - target).abs() < 1) return;
      unawaited(
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  // ———————————————— 界面 ————————————————

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petPolicyMessagesProvider);
    final pickedUnsupported =
        _status == PetPolicyLocationStatus.unsupported &&
        _geoCityName.trim().isNotEmpty;
    final headerCity = pickedUnsupported
        ? _geoCityName
        : _city.isNational
        ? messages.nationalShortName
        : _city.name;
    final cityLabel = messages.cityChipLabel(
      city: headerCity,
      district: _district,
    );
    // 首次进页、定位结果还没回来：下面的页签与政策正文都不进树，只留一个「正在定位当前城市…」。
    // 拿到过结果之后（`_contentReady`）再点重新定位，不再藏正文（见字段注释）。
    final locating =
        _status == PetPolicyLocationStatus.locating && !_contentReady;
    // 定位权限被拒：整块正文换成统一的空态（毛小球 + 一句话 + 「去开启」），不再进四档
    // 页签——用户口径 2026-10-21：「应该每个切换菜单里面都没有内容，都是提示去开启定位
    // 权限的提示，提示只要一个毛小球，然后加提示需要去开启定位权限这类的文案，加上一个
    // 按钮，按钮文案：去开启」。
    final permissionBlocked = _status == PetPolicyLocationStatus.denied;

    return HomeDetailFrame(
      title: messages.pageTitle,
      messages: ref.watch(homeMessagesProvider),
      backSemanticLabel: messages.backSemantic,
      // 城市切换进顶栏右上角（与新手指南的物种切换器同一位置、同一套胶囊样式），
      // 标题仍由 `HomeDetailFrame` 居中；`centerTitleInHeader` 补回左右占位差。
      trailing: Center(
        child: PetPolicyCityChip(
          label: cityLabel,
          locating: _status == PetPolicyLocationStatus.locating,
          messages: messages,
          onTap: () => unawaited(_pickCity()),
        ),
      ),
      trailingWidth: PetPolicyStyle.cityChipTrailingWidth,
      centerTitleInHeader: true,
      // 不接管页面底色：整页就是全 App 统一的那张草坪模糊底。
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              PetPolicyStyle.pageGutter,
              10,
              PetPolicyStyle.pageGutter,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: PetPolicyHero(
                cityName: pickedUnsupported
                    ? _geoCityName
                    : _city.isNational
                    ? messages.nationalShortName
                    : _city.name,
                messages: messages,
              ),
            ),
          ),
          if (locating)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PetPolicyStyle.pageGutter,
                  PetSpacing.s5,
                  PetPolicyStyle.pageGutter,
                  PetSpacing.s7,
                ),
                child: Center(child: _PolicyLocating(messages: messages)),
              ),
            )
          else if (permissionBlocked)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PetPolicyStyle.pageGutter,
                  PetSpacing.s5,
                  PetPolicyStyle.pageGutter,
                  PetSpacing.s7,
                ),
                child: Center(
                  child: _PolicyPermissionEmpty(
                    messages: messages,
                    onOpen: () => unawaited(_openLocationSettings()),
                  ),
                ),
              ),
            )
          else ...[
            SliverPersistentHeader(
              pinned: true,
              delegate: _PolicyTabBarDelegate(
                child: PetPolicyTabBar(
                  section: _section,
                  messages: messages,
                  onSelected: _selectSection,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                PetPolicyStyle.pageGutter,
                0,
                PetPolicyStyle.pageGutter,
                32,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PetPolicyContentCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PetPolicyLocationNotice(
                            status: _status,
                            cityName: _city.isNational
                                ? messages.nationalShortName
                                : _city.name,
                            geoCityName: _geoCityName,
                            canOpenSettings: _lastCheck?.isBlocked ?? false,
                            messages: messages,
                            onPickCity: () => unawaited(_pickCity()),
                            onRetry: () =>
                                unawaited(_locate(requestPermission: true)),
                            onOpenSettings: () =>
                                unawaited(_openLocationSettings()),
                          ),
                          if (messages.contentLanguageNote.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text(
                                messages.contentLanguageNote,
                                style: const TextStyle(
                                  color: PetColors.textSecondary,
                                  fontSize: PetTextSize.caption,
                                  height: PetTextHeight.body,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          _sectionBody(messages),
                        ],
                      ),
                    ),
                    PetPolicyFooter(city: _city, messages: messages),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionBody(PetPolicyMessageCatalog messages) {
    return switch (_section) {
      PetPolicySection.regulation => PetPolicyRegulationView(
        city: _city,
        messages: messages,
      ),
      PetPolicySection.license => PetPolicyLicenseView(
        city: _city,
        messages: messages,
      ),
      PetPolicySection.offices => PetPolicyOfficesView(
        city: _city,
        messages: messages,
      ),
      PetPolicySection.banned => PetPolicyBannedView(
        city: _city,
        messages: messages,
      ),
    };
  }
}

/// 定位中占位：首次进页、结果还没回来时，下面的政策正文不出现，只在这里转圈 + 一句说明。
///
/// 用户口径 2026-10-19：「进入养宠政策，等定位好了，再出现下面的文案呀」——改前页面会先按
/// 「全国通用政策」把四档内容铺出来，定位成功后再整块换成当前城市，用户读到的是一屏会跳变
/// 的文案。现在定位期间正文整块不进树，只有这一块；结果回来（含失败 / 被拒绝 / 未收录）
/// 立刻换成对应内容。
class _PolicyLocating extends StatelessWidget {
  const _PolicyLocating({required this.messages});

  final PetPolicyMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('pet-policy-locating'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: PetSpacing.s7,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: PetColors.coral,
          ),
        ),
        const SizedBox(height: PetSpacing.s3),
        Text(
          messages.locatingNotice,
          textScaler: PetType.fixedTextScaler,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.label,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.medium,
          ),
        ),
      ],
    );
  }
}

/// 定位权限被拒时的整页空态：毛小球 + 一句话 + 「去开启」。
///
/// 用户口径 2026-10-21（逐字）：「应该每个切换菜单里面都没有内容，都是提示去开启定位
/// 权限的提示，提示只要一个毛小球，然后加提示需要去开启定位权限这类的文案，加上一个
/// 按钮，按钮文案：去开启」——改前四个页签都在，每一档的正文顶部各挂一条同款提示条，
/// 读起来每一档都是空的；现在整块正文只有这一处空态，不随页签变化。
///
/// 页面不再渲染页签与政策正文（[build] 的分支见 `permissionBlocked`）：城市没定下来
/// 之前，四档内容本来也没有意义。
class _PolicyPermissionEmpty extends StatelessWidget {
  const _PolicyPermissionEmpty({required this.messages, required this.onOpen});

  final PetPolicyMessageCatalog messages;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('pet-policy-permission-empty'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // 与「我的资产」空态同一枚毛小球、同一档 15dp 结论句（`MaoqiuOrbEmptyState`
        // 自带底部留白，按钮紧跟其后）。
        MaoqiuOrbEmptyState(
          message: messages.permissionEmptyTitle,
          messageFontSize: 15,
          keyPrefix: 'pet-policy-permission',
        ),
        const SizedBox(height: PetSpacing.s2),
        // 2026-11-23 用户口径（逐字）：「怎么养宠政策的没有开启定位提示去开启定位的
        // 去开启按钮左右那么宽」——`PetFlatButton` 的主行动面片里是 `Align` 居中的
        // `Container`，在**宽度有界**的 Column 里会铺满整行（文案区域 350dp 宽），
        // 所以这枚「去开启」之前是整条横贯页面的长条。这里按添加设备扫码页 / 创建宠物
        // 权限版面同一口径收成**固定 160dp 胶囊**：既不撑满整行，也不至于只剩
        // 「文案 + 内衬」那么窄（两处原话与常量见
        // `device_add_flow_scan.dart` / `pet_camera.dart` 的权限版面）。
        SizedBox(
          width: 160,
          child: PetFlatButton(
            key: const ValueKey('pet-policy-permission-open'),
            label: messages.openPermissionAction,
            onTap: onOpen,
          ),
        ),
      ],
    );
  }
}

/// pinned 页签条：滚动时固定在顶栏下方，**不额外补底色**。
class _PolicyTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _PolicyTabBarDelegate({required this.child});

  final Widget child;

  static const double _height =
      PetPolicyStyle.tabBarTopPadding +
      PetPolicyStyle.tabHeight +
      PetPolicyStyle.tabBarBottomPadding;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    // 用户口径 2026-10-19：「顶部固定了那个切换，但是切换的模块背后还有一个浅粉的卡片呢，
    // 去掉」——改前这里在滚动时补了一层 `PetColors.canvas`（94% 不透明）的全宽底，固定在
    // 顶上时读起来就是切换条背后多了一张浅粉卡，所以之前直接返回页签本身、不补底。
    //
    // 用户口径 2026-10-20：「往上面滑动时，那四个标签指定了，但是不太明显」——完全不补底
    // 时，滚动的内容会从页签下方直接穿过，读不出「这条已经钉住了」。现在只在**吸顶之后**
    // （`overlapsContent`）补一层近白底 + 一条发丝分隔线：不是浅粉卡，而是把页签条和下面
    // 滚动的内容分开；未吸顶时仍是透明，静止画面与原来逐像素一致。切换用与页面一致的
    // 120ms 过渡，不会闪。
    return AnimatedContainer(
      duration: PetMotion.fast,
      decoration: BoxDecoration(
        color: overlapsContent ? PetColors.surface : Colors.transparent,
        border: overlapsContent
            ? const Border(bottom: BorderSide(color: PetColors.surfaceBorder))
            : null,
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PolicyTabBarDelegate oldDelegate) =>
      oldDelegate.child != child;
}
