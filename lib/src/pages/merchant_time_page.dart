import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/merchant_providers.dart';
import '../first_use/first_use_repository.dart' show SecureUuidV7Generator;
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../network/api_client.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';
import 'merchant_booking_page.dart';
import 'merchant_common.dart';

import '../theme/pet_typography.dart';

/// 选择时间（门店服务 → 选择时间 → 提交预约 → 预约详情）。
///
/// 与门店详情拆分后，时段只在本页请求 / 失败 / 重试；门店页不再因为时段挂了而
/// 整页降级（契约 §3.5，AGENTS §38）。默认按原型选「明天 14:00」；该日 / 该时段
/// 不可约时回落到最近一个可约日与第一个可约时段，用户切日期后自动选该日第一个
/// 可约时段。
///
/// 2026-11-17 起本页是**唯一的下单入口**：底栏「提交预约」直接调
/// [MerchantApi.createBooking]（免费、无金额、无支付渠道），成功后
/// `pushReplacement` 到预约详情；没有收银台，也没有支付结果轮询。
class MerchantTimePage extends ConsumerStatefulWidget {
  const MerchantTimePage({
    required this.request,
    required this.store,
    required this.service,
    this.entry = 'store',
    super.key,
  });

  final MerchantStoreRequest request;
  final MerchantStore store;
  final MerchantService service;

  /// 预约流程入口（`merchant_book.book_start` 的 `entry`）：门店页直选时段是
  /// `store`，服务详情页是 `service`；后续 banner / 推送入口各自传自己的标识。
  final String entry;

  @override
  ConsumerState<MerchantTimePage> createState() => _MerchantTimePageState();
}

class _MerchantTimePageState extends ConsumerState<MerchantTimePage> {
  String? _selectedDate;
  String? _selectedSlotStart;
  HomePet? _selectedPet;

  /// 提交中：底栏按钮 loading + 防重复（用户连点不会创建两张单）。
  bool _submitting = false;

  /// `merchant_book.time_view` 是否已上报：时段是异步到达的，用局部标志保证
  /// 一次预约流程只报一次。
  bool _timeViewReported = false;

  /// 在途的 `booking_submit`：页面被用户关掉时补一条取消，避免 submit 永远缺配对。
  AnalyticsOperation? _submitOp;

  AnalyticsClient get _analytics => ref.read(analyticsClientProvider);

  @override
  void initState() {
    super.initState();
    // 流程第一步：进入选时段页即报 `book_start`（一次进入一条，带入口标识）。
    _analytics.track(
      AnalyticsEventKey.bookStart,
      etype: AnalyticsEtype.step,
      pageId: AnalyticsPageId.merchantTime,
      flowId: AnalyticsFlowId.merchantBook,
      params: <String, Object?>{'entry': widget.entry},
    );
  }

  @override
  void dispose() {
    // 提交途中返回 / 被别的页替换：给在途 submit 补一条 `CLIENT_CANCELED`。
    // 已收尾的操作对象再调 `cancel()` 是 no-op（`AnalyticsOperation` 只生效一次）。
    _submitOp?.cancel();
    super.dispose();
  }

  /// 幂等键：**同一个目标（日期 + 时段 + 宠物）重试必须复用同一个 key**（契约 §2），
  /// 换了目标才生成新的；提交成功后就地清掉。
  String? _submitTarget;
  String? _submitKey;

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final slotsAsync = ref.watch(merchantStoreSlotsProvider(widget.request));
    final window = slotsAsync.value;
    _maybeTrackTimeView(window);
    final homeState = ref.watch(homePageStateProvider);
    final pet = _selectedPet ?? homeState.snapshot?.pet;
    final pets = homeState.pets.isEmpty && pet != null
        ? <HomePet>[pet]
        : homeState.pets;
    final day = _activeDay(window);
    final slot = day == null ? null : _activeSlot(day);
    final canSubmit =
        widget.store.openStatus.acceptsBooking &&
        day != null &&
        slot != null &&
        !_submitting;
    return CarePageScaffold(
      title: messages.timeTitle,
      bottomBar: CareBottomBar(
        label: messages.selectedServiceLabel,
        value: widget.service.name,
        button: CarePrimaryButton(
          label: _submitting
              ? messages.submittingLabel
              : messages.submitBooking,
          loading: _submitting,
          enabled: canSubmit,
          onTap: canSubmit
              ? () => unawaited(_submit(day: day, slot: slot, pet: pet))
              : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _MiniOrder(
            store: widget.store,
            service: widget.service,
            messages: messages,
          ),
          const SizedBox(height: PetSpacing.s3),
          CareSectionLine(
            title: messages.timeSectionTitle,
            hint: messages.timeSectionHint,
          ),
          const SizedBox(height: PetSpacing.s3),
          if (window == null)
            slotsAsync.hasError
                ? MerchantFailureView(
                    message: _failureMessage(slotsAsync.error, messages),
                    messages: messages,
                    onRetry: () => ref.invalidate(
                      merchantStoreSlotsProvider(widget.request),
                    ),
                  )
                : const MerchantLoading()
          else if (window.days.isEmpty)
            MerchantEmptyView(
              title: messages.slotsEmpty,
              hint: messages.dayFullHint,
            )
          else ...[
            _DateRow(
              days: window.days,
              activeDate: day?.date,
              messages: messages,
              onSelectDay: (picked) => setState(() {
                _selectedDate = picked.date;
                _selectedSlotStart = null;
              }),
            ),
            const SizedBox(height: PetSpacing.s3),
            if (day == null || day.slots.isEmpty)
              MerchantEmptyView(
                title: messages.dayFull,
                hint: messages.dayFullHint,
              )
            else
              _SlotGrid(
                slots: day.slots,
                selectedSlotStart: slot?.startTime,
                messages: messages,
                onSelectSlot: (picked) {
                  _trackSlotSelect(day: day, slot: picked);
                  setState(() {
                    _selectedDate = day.date;
                    _selectedSlotStart = picked.startTime;
                  });
                },
              ),
          ],
          const SizedBox(height: PetSpacing.s3),
          _BookingCard(
            messages: messages,
            petLabel: _petLabel(pet, messages),
            petAction: pets.length > 1 && pet != null
                ? messages.changePet
                : null,
            onPetTap: pets.length > 1 && pet != null
                ? () => unawaited(_pickPet(pets, pet))
                : null,
            storeName: widget.store.name,
            address: widget.store.address,
            time: day == null || slot == null
                ? '—'
                : messages.appointmentLabel(day.date, slot.startTime),
          ),
        ],
      ),
    );
  }

  /// `merchant_book.time_view`：时间选择区真正出现（时段请求成功返回）时报一次。
  ///
  /// 时段是异步到达的，所以只能放在 build 里判定；build 期间只置局部标志，
  /// 上报挪到帧后执行，一次预约流程只发一条。
  void _maybeTrackTimeView(MerchantSlotsWindow? window) {
    if (_timeViewReported || window == null) return;
    _timeViewReported = true;
    final int slotCount = window.days.fold<int>(
      0,
      (int sum, MerchantSlotDay day) => sum + day.slots.length,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _analytics.track(
        AnalyticsEventKey.timeView,
        etype: AnalyticsEtype.view,
        pageId: AnalyticsPageId.merchantTime,
        flowId: AnalyticsFlowId.merchantBook,
        params: <String, Object?>{
          'days': window.days.length,
          'slotCount': slotCount,
        },
      );
    });
  }

  MerchantSlotDay? _activeDay(MerchantSlotsWindow? window) {
    if (window == null || window.days.isEmpty) return null;
    final selected = _selectedDate;
    if (selected != null) {
      for (final day in window.days) {
        if (day.date == selected) return day;
      }
    }
    // 原型默认明天；明天不可约时退回最近一个可约日。
    if (window.days.length > 1) {
      final tomorrow = window.days[1];
      if (tomorrow.hasSelectable) return tomorrow;
    }
    for (final day in window.days) {
      if (day.hasSelectable) return day;
    }
    return window.days.first;
  }

  MerchantSlot? _activeSlot(MerchantSlotDay day) {
    final selectedStart = _selectedSlotStart;
    if (_selectedDate == day.date && selectedStart != null) {
      for (final slot in day.slots) {
        if (slot.startTime == selectedStart && slot.isSelectable) return slot;
      }
    }
    // 用户显式切过日期：该日第一个可约时段。
    if (_selectedDate == day.date) {
      for (final slot in day.slots) {
        if (slot.isSelectable) return slot;
      }
      return null;
    }
    // 首次进入：沿用原型的 14:00，没有就取第一个可约时段。
    for (final slot in day.slots) {
      if (slot.startTime == _defaultSlotStart && slot.isSelectable) {
        return slot;
      }
    }
    for (final slot in day.slots) {
      if (slot.isSelectable) return slot;
    }
    return null;
  }

  static const String _defaultSlotStart = '14:00';

  String _petLabel(HomePet? pet, MerchantMessages messages) {
    if (pet == null) return messages.needPetFirst;
    final breed = pet.breed?.trim() ?? '';
    return breed.isEmpty ? pet.name : '${pet.name} · $breed';
  }

  String _failureMessage(Object? error, MerchantMessages messages) {
    if (error == null) return messages.loadFailedHint;
    final text = messages.failureText(merchantFailureKindOf(error));
    return text.isEmpty ? messages.loadFailedHint : text;
  }

  Future<void> _pickPet(List<HomePet> pets, HomePet current) async {
    final chosen = await showModalBottomSheet<HomePet>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        // 2026-11-19 吸底适配复核：底部安全区折进白面**之内**的内距。改前白色容器
        // 让在 `SafeArea` 里面、安全区那一条落在容器之外，白面板下沿停在安全区上沿，
        // 下面漏一条被遮罩压暗的页面（弹层底色是 `Colors.transparent`），读起来就是
        // 「弹层没贴底」。
        final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
        return SafeArea(
          top: false,
          bottom: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.5,
            ),
            padding: EdgeInsets.fromLTRB(
              PetSpacing.s4,
              PetSpacing.s4,
              PetSpacing.s4,
              PetSpacing.s4 + safeBottom,
            ),
            decoration: const BoxDecoration(
              color: PetColors.surface,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(PetRadius.card),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  ref.read(merchantMessagesProvider).pickPetTitle,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final item in pets)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item.name,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.caption,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                          subtitle: (item.breed ?? '').trim().isEmpty
                              ? null
                              : Text(
                                  item.breed!,
                                  textScaler: PetType.fixedTextScaler,
                                  style: const TextStyle(
                                    color: PetColors.textTertiary,
                                    fontSize: PetTextSize.micro,
                                  ),
                                ),
                          trailing: item.petId == current.petId
                              ? const Icon(
                                  LucideIcons.circleCheck,
                                  color: PetColors.coral,
                                )
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(item),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) setState(() => _selectedPet = chosen);
  }

  /// 提交预约（唯一写操作）：免费、无金额、无支付渠道，成功后直接进预约详情。
  ///
  /// 失败按 [MerchantFailureKind] 提示；「服务下架 / 时段被抢」顺带把门店详情与时段
  /// 失效，用户退回就能看到最新数据（§38 不把失败做成假成功）。
  Future<void> _submit({
    required MerchantSlotDay day,
    required MerchantSlot slot,
    required HomePet? pet,
  }) async {
    if (_submitting) return;
    final messages = ref.read(merchantMessagesProvider);
    if (pet == null || pet.petId.trim().isEmpty) {
      showFurballToast(context, message: messages.needPetFirst);
      return;
    }
    final date = merchantParseDate(day.date);
    if (date == null) {
      showFurballToast(context, message: messages.loadFailedHint);
      return;
    }
    setState(() => _submitting = true);
    final key = _submitKeyFor('${day.date}T${slot.startTime}#${pet.petId}');
    // `merchant_book.booking_submit` → `booking_result`：result 由 begin 自动派生。
    // 只带短哈希与相对天数，不把日期时间、宠物 id、幂等键明文写进报表。
    final op = _analytics.begin(
      AnalyticsEventKey.bookingSubmit,
      pageId: AnalyticsPageId.merchantTime,
      flowId: AnalyticsFlowId.merchantBook,
      params: <String, Object?>{
        'serviceId': AnalyticsClientCodes.shortHash(widget.service.serviceId),
        'petId': AnalyticsClientCodes.shortHash(pet.petId),
        'idempotencyKey': AnalyticsClientCodes.shortHash(key),
        'slotDayOffset': ?_dayOffsetOf(day.date),
        'hasRemaining': slot.remaining > 0,
      },
    );
    _submitOp = op;
    try {
      final result = await ref
          .read(merchantApiProvider)
          .createBooking(
            storeId: widget.store.storeId,
            serviceId: widget.service.serviceId,
            petId: pet.petId,
            petName: pet.name,
            petBreed: pet.breed ?? '',
            appointmentDate: date,
            slotStart: slot.startTime,
            idempotencyKey: key,
          );
      op.ok(extra: <String, Object?>{'status': result.booking.status.wireName});
      if (!mounted) return;
      _forgetSubmitKey();
      // 服务端已确认（`BOOKING_CONFIRMED`，status 直接是 PENDING_ACCEPT）：
      // 本次预约的落地页就是预约详情，不再有收银台。
      unawaited(
        Navigator.of(context).pushReplacement<void, void>(
          petSlideRoute<void>(
            settings: RouteSettings(
              name: 'merchantBooking:${result.booking.orderNo}',
            ),
            pageBuilder: (_) =>
                MerchantBookingPage(orderNo: result.booking.orderNo),
          ),
        ),
      );
    } on Object catch (error) {
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        op.cancel();
      } else {
        op.fail(code: _bookingFailureCode(error));
      }
      if (!mounted || kind == MerchantFailureKind.cancelled) return;
      if (kind == MerchantFailureKind.serviceUnavailable ||
          kind == MerchantFailureKind.slotUnavailable ||
          kind == MerchantFailureKind.storeUnavailable ||
          kind == MerchantFailureKind.storeNotFound) {
        ref.invalidate(merchantStoreDetailProvider(widget.request));
        ref.invalidate(merchantStoreSlotsProvider(widget.request));
      }
      final text = messages.failureText(kind);
      showFurballToast(
        context,
        message: text.isEmpty ? messages.submitFailed : text,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// `merchant_book.slot_select`：用户**显式**点选时段（页面自动预选不算选择）。
  void _trackSlotSelect({
    required MerchantSlotDay day,
    required MerchantSlot slot,
  }) {
    _analytics.track(
      AnalyticsEventKey.slotSelect,
      etype: AnalyticsEtype.click,
      pageId: AnalyticsPageId.merchantTime,
      flowId: AnalyticsFlowId.merchantBook,
      params: <String, Object?>{
        'slotIndex': day.slots.indexOf(slot),
        'hasRemaining': slot.remaining > 0,
        'dateOffsetDays': ?_dayOffsetOf(day.date),
      },
    );
  }

  /// 日期相对今天的天数（今天 = 0）：埋点只带相对天数，不带 `YYYY-MM-DD` 明文。
  static int? _dayOffsetOf(String date) {
    final parsed = merchantParseDate(date);
    if (parsed == null) return null;
    final now = DateTime.now();
    return parsed.difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  /// 提交失败的埋点 code：服务端业务码优先（错误体只有 `{"code":"..."}`），
  /// 客户端侧失败退化成 [AnalyticsClientCodes] 的固定档。
  static String _bookingFailureCode(Object error) {
    if (error is! ApiException) return AnalyticsClientCodes.unknown;
    final ApiFailure failure = error.failure;
    if (failure is ApiServerFailure) {
      final String code = (failure.code ?? '').trim();
      if (code.isNotEmpty) return code;
    }
    return switch (failure) {
      // 服务端没给机器码时按未知失败记，不把 HTTP status 当业务码。
      ApiServerFailure() => AnalyticsClientCodes.unknown,
      ApiTimeoutFailure() => AnalyticsClientCodes.timeout,
      ApiConnectionFailure() => AnalyticsClientCodes.offline,
      ApiCancelledFailure() => AnalyticsClientCodes.canceled,
      ApiUnsupportedFailure() => AnalyticsClientCodes.unsupported,
      ApiContractFailure() => AnalyticsClientCodes.contract,
    };
  }

  String _submitKeyFor(String target) {
    if (_submitTarget == target && _submitKey != null) return _submitKey!;
    _submitTarget = target;
    _submitKey = SecureUuidV7Generator().generate();
    return _submitKey!;
  }

  void _forgetSubmitKey() {
    _submitTarget = null;
    _submitKey = null;
  }
}

/// 迷你订单：门店封面 + 门店名 / 服务名（无金额）。
class _MiniOrder extends StatelessWidget {
  const _MiniOrder({
    required this.store,
    required this.service,
    required this.messages,
  });

  final MerchantStore store;
  final MerchantService service;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final duration = service.durationMin > 0
        ? ' · ${messages.durationMinutes(service.durationMin)}'
        : '';
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Row(
        children: <Widget>[
          MerchantStoreCover(
            coverUrl: service.imageUrl.isNotEmpty
                ? service.imageUrl
                : store.coverUrl,
            storeCode: store.storeCode,
            width: 48,
            height: 48,
            borderRadius: PetRadius.xs,
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  store.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${service.name}$duration',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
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

/// 三天日期条：今天 / 明天 / 后天 + 短日期，等宽三列。
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.days,
    required this.activeDate,
    required this.messages,
    required this.onSelectDay,
  });

  final List<MerchantSlotDay> days;
  final String? activeDate;
  final MerchantMessages messages;
  final ValueChanged<MerchantSlotDay> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (var index = 0; index < days.length; index++) ...[
          if (index > 0) const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: _DateChip(
              day: days[index],
              label: _labelFor(days[index]),
              selected: days[index].date == activeDate,
              messages: messages,
              onTap: () => onSelectDay(days[index]),
            ),
          ),
        ],
      ],
    );
  }

  String _labelFor(MerchantSlotDay day) {
    final date = merchantParseDate(day.date);
    if (date == null) return messages.weekday(day.weekday);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = date.difference(today).inDays;
    return switch (diff) {
      0 => messages.dayToday,
      1 => messages.dayTomorrow,
      2 => messages.dayAfterTomorrow,
      _ => messages.weekday(day.weekday),
    };
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({
    required this.day,
    required this.label,
    required this.selected,
    required this.messages,
    required this.onTap,
  });

  final MerchantSlotDay day;
  final String label;
  final bool selected;
  final MerchantMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = merchantParseDate(day.date);
    return PetPressable(
      borderRadius: PetRadius.sm,
      onTap: onTap,
      semanticLabel: '$label ${day.date}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.ease,
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? PetColors.coralSoft : PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(
            color: selected ? PetColors.coral : PetColors.taskSkinBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: selected ? PetColors.coral : PetColors.textSecondary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              date == null ? day.date : messages.shortDate(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: selected
                    ? PetColors.careDateSelected
                    : PetColors.textTertiary,
                fontSize: FlowType.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 时段格：三列，时间 + 余位；约满置灰并画删除线。
class _SlotGrid extends StatelessWidget {
  const _SlotGrid({
    required this.slots,
    required this.selectedSlotStart,
    required this.messages,
    required this.onSelectSlot,
  });

  final List<MerchantSlot> slots;
  final String? selectedSlotStart;
  final MerchantMessages messages;
  final ValueChanged<MerchantSlot> onSelectSlot;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = PetSpacing.s2;
        final itemWidth = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final slot in slots)
              SizedBox(
                width: itemWidth,
                child: _SlotChip(
                  slot: slot,
                  selected: slot.startTime == selectedSlotStart,
                  messages: messages,
                  onTap: slot.isSelectable ? () => onSelectSlot(slot) : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.slot,
    required this.selected,
    required this.messages,
    required this.onTap,
  });

  final MerchantSlot slot;
  final bool selected;
  final MerchantMessages messages;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return PetPressable(
      borderRadius: PetRadius.xs,
      onTap: onTap,
      enabled: enabled,
      semanticLabel:
          '${slot.startTime} ${slot.isSelectable ? messages.slotRemaining(slot.remaining) : messages.slotFull}',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // 方案 A（用户 2026-11-23）：选中 = 极淡暖粉面 + 1.5dp 珊瑚实边；
          // 禁用态优先级不变；时间文字保持未选中态深墨。
          color: !enabled
              ? PetColors.taskSkinSurfaceMuted
              : selected
              ? PetOptionSelectStyle.face
              : PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.xs),
          border: selected && enabled
              ? PetOptionSelectStyle.border
              : Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              slot.startTime,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: !enabled ? PetColors.careSlotFullInk : PetColors.text,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                decoration: enabled ? null : TextDecoration.lineThrough,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              slot.isSelectable
                  ? messages.slotRemaining(slot.remaining)
                  : messages.slotFull,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: enabled
                    ? PetColors.textTertiary
                    : PetColors.careSlotFullInk,
                fontSize: FlowType.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 预约信息卡：为谁预约 / 门店 / 地址 / 到店时间。
class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.messages,
    required this.petLabel,
    required this.petAction,
    required this.onPetTap,
    required this.storeName,
    required this.address,
    required this.time,
  });

  final MerchantMessages messages;
  final String petLabel;
  final String? petAction;
  final VoidCallback? onPetTap;
  final String storeName;
  final String address;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s3,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Column(
        children: <Widget>[
          _Row(
            label: messages.bookingFor,
            value: petLabel,
            action: petAction,
            onTap: onPetTap,
          ),
          const CareDashedDivider(),
          _Row(label: messages.bookingStore, value: storeName),
          const CareDashedDivider(),
          _Row(label: messages.bookingAddress, value: address),
          const CareDashedDivider(),
          _Row(label: messages.bookingTime, value: time),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.action,
    this.onTap,
  });

  final String label;
  final String value;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          if (action != null && onTap != null) ...[
            const SizedBox(width: PetSpacing.s1),
            PetPressable(
              borderRadius: PetRadius.xs,
              onTap: onTap,
              semanticLabel: action,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSpacing.s1,
                  vertical: PetSpacing.s1,
                ),
                child: Text(
                  action!,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.coral,
                    fontSize: PetTextSize.micro,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
