import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_archive_providers.dart';
import '../device/device_messages.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../pet_care/pet_care_models.dart';
import '../store_task/store_booking_target.dart';
import '../store_task/store_task_models.dart';
import '../store_task/store_task_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_accent_capsule.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/map_navigation_picker.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_task_card.dart';
import '../widgets/prototype_dialog_close_button.dart';
import '../widgets/store_phone_call.dart';
import 'pet_archive_reminder_sheet.dart';

import '../theme/pet_typography.dart';

/// 门店任务状态 → 详情页状态胶囊语义色（详情页 hero 与门店弹层共用一份映射）。
PetTaskStatusTone storeTaskStatusTone(StoreTaskStatus status) =>
    switch (status) {
      StoreTaskStatus.available => PetTaskStatusTone.active,
      StoreTaskStatus.accepted => PetTaskStatusTone.pending,
      StoreTaskStatus.completed => PetTaskStatusTone.done,
      StoreTaskStatus.expired ||
      StoreTaskStatus.unknown => PetTaskStatusTone.muted,
    };

/// 门店弹层唯一需要交回调用方的动作：扫码核销。
///
/// 用户口径 2026-09-22：电话预约与选择导航都在**弹层内**完成，弹层全程不关（拨完
/// 电话回到 App 时还停在这家店的弹层上，可以接着记下到店时间）。只有扫码核销要走
/// 调用方自己的核销码、奖励与档案回写链路，所以 pop 出来由页面接手。
enum StoreTaskStoreAction { scan }

/// 「记下到店时间」的返回：写进提醒的时刻 + 弹层里要展示的那行字
/// （`10月1日 10:00 · 极宠家`）。为空表示用户取消或写入失败。
typedef StoreBookingResult = ({DateTime scheduledAt, String line});

/// 门店弹层里「记下到店时间」注入的能力：弹层本身不持有 Riverpod / 提醒仓库依赖，
/// 打开哪天 + 几点的弹层、写提醒都由调用方（页面）注入（见 [bookStoreVisitAppointment]）。
typedef StoreBookingHandler =
    Future<StoreBookingResult?> Function(DateTime? initial);

/// 打开门店任务口径的「门店信息」底部弹层（服务 / 到店能领 / 有效期 + 扫码核销）。
Future<StoreTaskStoreAction?> showStoreTaskStoreSheet(
  BuildContext context, {
  required StoreTask task,
  required StoreTaskMessageCatalog messages,
  Key? sheetKey,
  Key? mapSheetKey,
  String mapOptionKeyPrefix = 'store-booking-map-option',
  StoreBookingHandler? onBookAppointment,
}) => showStoreBookingSheet(
  context,
  target: StoreBookingTarget.fromTask(task),
  messages: messages,
  sheetKey: sheetKey,
  mapSheetKey: mapSheetKey,
  mapOptionKeyPrefix: mapOptionKeyPrefix,
  onBookAppointment: onBookAppointment,
);

/// 「门店信息 / 预约」弹层的通用入口：门店任务行与附近商家行共用同一份骨架。
///
/// 三段流程都在弹层内走完：门店信息 → 电话预约（内联确认 + 拉起拨号盘）→ 记下
/// 到店时间（写进宠物提醒，到日子在「陪他成长」里提醒）。只有扫码核销会
/// pop 出 [StoreTaskStoreAction.scan]，由调用方接手核销码 / 奖励 / 档案回写；
/// 用户直接关掉弹层返回 null。
Future<StoreTaskStoreAction?> showStoreBookingSheet(
  BuildContext context, {
  required StoreBookingTarget target,
  required StoreTaskMessageCatalog messages,
  Key? sheetKey,
  Key? mapSheetKey,
  String mapOptionKeyPrefix = 'store-booking-map-option',
  StoreBookingHandler? onBookAppointment,
}) {
  return showModalBottomSheet<StoreTaskStoreAction>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => StoreTaskStoreSheet(
      key: sheetKey,
      target: target,
      messages: messages,
      mapSheetKey: mapSheetKey,
      mapOptionKeyPrefix: mapOptionKeyPrefix,
      onBookAppointment: onBookAppointment,
    ),
  );
}

/// 三处门店入口（日常护理附近门店 / 动作学习周边宠物学校 / 线下任务详情页）共用的
/// 「记下到店时间」（AGENTS §56/§58）：打开「哪天 + 几点」，写进这只宠物的提醒。
///
/// 三处只有「落到哪个护理项 / 或宠物学校」不同，其余完全同构，所以只写这一份。
/// 返回弹层要展示的那行字与选定时刻；用户取消、没有绑定宠物、写入失败都返回 null
/// （失败时已经弹过提示，弹层保持原样，用户可以直接重试）。
Future<StoreBookingResult?> bookStoreVisitAppointment(
  BuildContext context, {
  required WidgetRef ref,
  required String petId,
  required PetReminderKind kind,
  required String subject,
  required String storeName,
  required String sheetTitle,
  required String failedMessage,
  DateTime? initial,
}) async {
  if (petId.isEmpty) return null;
  final messages = ref.read(petArchiveMessagesProvider);
  final now = ref.read(appClockProvider)();
  // 默认给「明天 10:00」：到店预约基本不是当天当下，给一个一眼就对的起点，
  // 用户要改也只差几天；再点「就定这天」也不会把时间定在半夜。
  final fallback = DateTime(now.year, now.month, now.day + 1, 10);
  final picked = await showPetArchiveDateSheet(
    context,
    messages: messages,
    now: now,
    title: sheetTitle,
    initial: initial ?? fallback,
    withMinutes: true,
  );
  if (picked == null || !context.mounted) return null;
  final ok = await ref
      .read(petReminderStateProvider(petId).notifier)
      .schedule(
        kind: kind,
        scheduledAt: picked,
        subject: subject,
        storeName: storeName,
        nowMs: now.millisecondsSinceEpoch,
      );
  if (!context.mounted) return null;
  if (!ok) {
    showFurballToast(context, message: failedMessage);
    return null;
  }
  return (
    scheduledAt: picked,
    line: messages.storeVisitLine(picked, storeName),
  );
}

/// 线下任务 → 这条「到店预约」落成哪条提醒（`kind` + `subject`）。
///
/// 服务端任务目录里本来就有 `care_kind`，客户端 DTO 还没暴露（已记进
/// `docs/陪他成长-提醒到点推送接口需求（给后端）.md`），所以先按稳定机器码
/// `taskCode` 归类——与 `StoreTaskMessageCatalog._careTitle` 同一份口径，
/// 再补一层服务名兜底，避免新增任务码时静默丢掉入口。
///
/// 归不到护理项的任务（理疗 / 消费 / 未知）返回 null：这条预约最终要落到护理卡或
/// 档案提醒上，归不到就不硬塞一条语义不清的提醒。
({PetReminderKind kind, String subject})? appointmentReminderKeyOfStoreTask(
  StoreTask task,
) {
  final code = task.taskCode.toLowerCase();
  final service = task.serviceName;
  if (code.contains('deworm') || service.contains('驱虫')) {
    return storeBookingReminderKey(PetCareKind.deworming);
  }
  if (code.contains('bath') || service.contains('洗澡')) {
    return storeBookingReminderKey(PetCareKind.bath);
  }
  if (code.contains('groom') ||
      service.contains('美容') ||
      service.contains('梳毛')) {
    return storeBookingReminderKey(PetCareKind.brushing);
  }
  if (code.contains('dental') ||
      service.contains('洗牙') ||
      service.contains('口腔')) {
    return storeBookingReminderKey(PetCareKind.dental);
  }
  if (code.contains('vaccine') || service.contains('疫苗')) {
    return (kind: PetReminderKind.vaccine, subject: '');
  }
  if (code.contains('checkup') || service.contains('体检')) {
    return (kind: PetReminderKind.checkup, subject: '');
  }
  return null;
}

/// 拉起地图 App 选择器并打开选中的地图；门店没有坐标时直接不动作
/// （不猜坐标，见 [StoreBookingTarget.hasLocation]）。
Future<void> launchStoreNavigation(
  BuildContext context, {
  required StoreBookingTarget target,
  required StoreTaskMessageCatalog messages,
  required Key sheetKey,
  required String optionKeyPrefix,
}) async {
  final latitude = target.latitude;
  final longitude = target.longitude;
  if (!target.hasLocation || latitude == null || longitude == null) return;
  await launchExternalMapNavigation(
    context,
    latitude: latitude,
    longitude: longitude,
    destinationName: target.title,
    unavailableMessage: messages.navigateAppUnavailable,
    failedMessage: messages.navigateFailed,
    pickerTitle: messages.navigateSheetTitle,
    // 地图 App 名是 `map_navigation.dart` 里的中文值，展示按语言取。
    deviceMessages: DeviceMessageCatalog(messages.language),
    sheetKey: sheetKey,
    optionKeyPrefix: optionKeyPrefix,
  );
}

/// 线下门店「查看门店」底部弹层：门店名/地址 + 指标 + 电话预约 + 选择导航（+ 扫码核销）。
///
/// 指标口径由 [StoreBookingTarget.task] 决定：门店任务展示「服务 / 到店能领 / 有效期」，
/// 高德附近商家展示「距离 / 评分 / 营业时间」；门店未下发坐标时导航按钮转禁用态
/// 并给出说明（不猜坐标），任务已完成/已过期时扫码核销按钮转禁用态（仍可看门店），
/// 纯高德商家没有服务端核销码，因此不提供扫码核销。
///
/// 用户口径 2026-09-22：这个弹层是**流程容器**，不是出口——点「电话预约」不再关掉
/// 弹层，而是就地变成「拨打 xxx / 取消」的内联确认；拉起拨号盘之后弹层留在原地并
/// 多出一行「电话打完了？把时间记下来」。用户打完电话回到 App 看到的还是这家店，
/// 顺着就能把到店时间写进提醒（见 [StoreTaskStoreSheet.onBookAppointment]）。
class StoreTaskStoreSheet extends StatefulWidget {
  const StoreTaskStoreSheet({
    required this.target,
    required this.messages,
    this.mapSheetKey,
    this.mapOptionKeyPrefix = 'store-booking-map-option',
    this.onBookAppointment,
    super.key,
  });

  final StoreBookingTarget target;
  final StoreTaskMessageCatalog messages;

  /// 地图选择器弹层的 key 与选项 key 前缀（各页面测试用来定位自己的地图弹层）。
  final Key? mapSheetKey;
  final String mapOptionKeyPrefix;

  /// 「记下到店时间」；为空表示这个入口不提供预约（没有绑定宠物 / 任务归不到护理项）。
  final StoreBookingHandler? onBookAppointment;

  @override
  State<StoreTaskStoreSheet> createState() => _StoreTaskStoreSheetState();
}

class _StoreTaskStoreSheetState extends State<StoreTaskStoreSheet> {
  /// 拨号中：防止连点。
  bool _calling = false;

  /// 拨号盘是否已经拉起过——拉起过就把常驻入口换成「把时间记下来」的引导。
  bool _dialed = false;

  /// 正在写提醒。
  bool _booking = false;

  /// 已经记下的那条预约（弹层里留一行结果 + 「改时间」）。
  StoreBookingResult? _booked;

  StoreBookingTarget get target => widget.target;
  StoreTaskMessageCatalog get messages => widget.messages;

  /// 电话预约：先在**屏幕中间**弹一张选号弹窗（门店可能有主号 + 副号），
  /// 选完再拉起系统拨号盘（用户口径 2026-10-22：「点击电话预约，应该是页面中间的
  /// 弹窗形式呀，可能会有主、副号」）。
  Future<void> _openCallSheet() async {
    if (!target.hasPhone || _calling) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _StoreCallSheet(
        phones: target.phones,
        messages: messages,
        onSelect: (phone) => Navigator.of(sheetContext).pop(phone),
      ),
    );
    if (selected == null || !mounted) return;
    await _call(selected);
  }

  /// 拨号：拨号盘不返回任何结果（打没打通、约没约上都不知道），所以切步以**拉起成功**
  /// 为准：用户回到 App 时看到的就是这家店的弹层 + 那句引导。拉起失败只提示、不切步，
  /// 不假装打过电话（AGENTS §38）。
  Future<void> _call(String phone) async {
    if (_calling) return;
    setState(() => _calling = true);
    final opened = await openStoreDialer(
      context,
      phone: phone,
      failedMessage: messages.storeCallFailed,
    );
    if (!mounted) return;
    setState(() {
      _calling = false;
      _dialed = _dialed || opened;
    });
  }

  /// 选择导航：在弹层之上拉起地图选择器，关掉后回到这张门店弹层。
  Future<void> _navigate() => launchStoreNavigation(
    context,
    target: target,
    messages: messages,
    sheetKey: widget.mapSheetKey ?? const ValueKey('store-booking-map-picker'),
    optionKeyPrefix: widget.mapOptionKeyPrefix,
  );

  Future<void> _book() async {
    final book = widget.onBookAppointment;
    if (book == null || _booking) return;
    setState(() => _booking = true);
    // 改时间时把上一次选的时刻带回去，弹层一打开就停在原来那天。
    final result = await book(_booked?.scheduledAt);
    if (!mounted) return;
    setState(() {
      _booking = false;
      if (result != null) _booked = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final task = target.task;
    final address = target.address.isEmpty
        ? messages.detailStoreValueFallback
        : target.address;
    // 三列指标：门店任务看服务/奖励/有效期，附近商家看距离/评分/营业时间；
    // 距离 / 评分数值缺失按 0 + 单位展示，营业时间缺失才用文本占位符，
    // 三列始终保住网格，切换状态时布局不跳动（AGENTS §22）。
    final metrics = task != null
        ? <({String label, String value, bool highlight})>[
            (
              label: messages.detailServiceLabel,
              value: task.serviceName,
              highlight: false,
            ),
            (
              label: messages.detailRewardLabel,
              value: messages.detailRewardValue(task),
              highlight: true,
            ),
            (
              label: messages.detailValidityLabel,
              value: messages.detailValidityValue(task),
              highlight: false,
            ),
          ]
        : <({String label, String value, bool highlight})>[
            (
              label: messages.storeSheetDistanceLabel,
              value: messages.storeSheetDistanceValue(
                target.distanceMeters ?? 0,
              ),
              highlight: false,
            ),
            (
              label: messages.storeSheetRatingLabel,
              value: messages.storeSheetRatingValue(target.rating ?? 0),
              highlight: false,
            ),
            (
              label: messages.storeSheetOpenTimeLabel,
              value: target.openTime.isEmpty
                  ? messages.storeSheetMetricFallback
                  : target.openTime,
              highlight: false,
            ),
          ];
    // 门店补充资料（高德门店数据里能拿到的都摆出来）：任务行已经把营业时间放进指标，
    // 这里不再重复；缺项直接不渲染，不占位、不写「暂无」。
    final details = <({String label, String value})>[
      if (task != null && target.openTime.isNotEmpty)
        (label: messages.storeSheetOpenTimeLabel, value: target.openTime),
      if (task != null && target.rating != null)
        (
          label: messages.storeSheetRatingLabel,
          value: messages.storeSheetRatingValue(target.rating!),
        ),
      if (target.category.isNotEmpty || target.tags.isNotEmpty)
        (
          label: messages.storeSheetCategoryLabel,
          value: messages.storeSheetCategoryValue(target.category, target.tags),
        ),
      if (target.businessArea.isNotEmpty)
        (
          label: messages.storeSheetBusinessAreaLabel,
          value: target.businessArea,
        ),
      if (target.cost != null)
        (
          label: messages.storeSheetCostLabel,
          value: messages.storeSheetCostValue(target.cost!),
        ),
      if (target.dealCount > 0)
        (
          label: messages.storeSheetDealsLabel,
          value: messages.storeSheetDealsValue(
            target.groupbuyCount,
            target.discountCount,
          ),
        ),
      // 电话并进门店资料（用户口径 2026-10-22：「电话文案需要放在信息里面一起」）：
      // 不再单独占信息卡外的一行；没留电话的门店不渲染这一条。
      if (target.phones.isNotEmpty)
        (
          label: messages.storeSheetPhoneLabel,
          value: messages.storeSheetPhoneValue(target.phones),
        ),
    ];
    return PetBottomSheetSurface(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      padding: EdgeInsets.fromLTRB(
        PetSizes.pageGutter,
        PetSpacing.s4,
        PetSizes.pageGutter,
        safeBottom + PetSpacing.s5,
      ),
      // 弹层最高占屏高 85%，矮屏下内容可滚动并保留底部安全区。
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 用户口径 2026-10-21：「标题是门店信息…右上角要有去掉按钮…不要弹窗最上面
            // 的横线」；2026-10-22 追加「门店信息标题需要居中」——标题改为整条居中，
            // 关闭键浮在右侧（`Stack`），不再用 `Expanded` 把标题挤在左半边。
            SizedBox(
              height: PetSizes.touchTarget,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    messages.storeSheetTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: PrototypeDialogCloseButton(
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PetSpacing.s1),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    target.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
                if (task != null) ...[
                  const SizedBox(width: PetSpacing.s2),
                  PetTaskStatusPill(
                    label: messages.statusLabel(task),
                    tone: storeTaskStatusTone(task.status),
                  ),
                ],
              ],
            ),
            const SizedBox(height: PetSpacing.s3),
            if (target.hasPhotos) ...[
              _StorePhotoStrip(
                photos: target.photos,
                label: messages.storeSheetPhotosLabel,
              ),
              const SizedBox(height: PetSpacing.s3),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: PetColors.taskSkinSurfaceMuted,
                borderRadius: BorderRadius.circular(PetRadius.card),
                border: Border.all(color: PetColors.taskSkinBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ComicIcon(
                        LucideIcons.mapPin,
                        size: 16,
                        color: PetColors.taskSkinAction,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textSecondary,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PetSpacing.s3),
                  Row(
                    children: [
                      for (var index = 0; index < metrics.length; index++) ...[
                        if (index > 0) const SizedBox(width: PetSpacing.s2),
                        Expanded(
                          child: _StoreSheetMetric(
                            label: metrics[index].label,
                            value: metrics[index].value,
                            highlight: metrics[index].highlight,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (!target.hasLocation) ...[
                    const SizedBox(height: PetSpacing.s2),
                    Text(
                      messages.storeSheetNoLocationHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s3),
                    const Divider(height: 1, color: PetColors.taskSkinBorder),
                    const SizedBox(height: PetSpacing.s3),
                    for (final detail in details)
                      _StoreSheetDetailRow(
                        label: detail.label,
                        value: detail.value,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            // 电话预约：确认就地做（用户口径 2026-09-22），不再叠一层系统弹窗。
            //
            // 样式（用户口径 2026-10-22：「优化一下电话预约和选择导航栏的按钮样式」）：
            // 两个动作**并排等宽**、同一款白底描边胶囊（`secondary` 档）。
            // 电话预约点了先弹**屏幕中间**的选号弹窗（主号 / 副号），选完再拨号。
            Row(
              children: [
                Expanded(
                  child: _StoreSheetButton(
                    buttonKey: const ValueKey('store-task-store-call'),
                    label: messages.storeSheetCallAction,
                    icon: LucideIcons.phone,
                    primary: false,
                    onPressed: target.hasPhone
                        ? () => unawaited(_openCallSheet())
                        : null,
                  ),
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: _StoreSheetButton(
                    buttonKey: const ValueKey('store-task-store-navigate'),
                    label: messages.storeSheetNavigateAction,
                    icon: LucideIcons.navigation,
                    primary: false,
                    // 无坐标时不可导航：按钮转禁用并显式说明原因（不猜坐标）。
                    onPressed: target.hasLocation
                        ? () => unawaited(_navigate())
                        : null,
                  ),
                ),
              ],
            ),
            // 记下到店时间：拨号前后都是同一个入口，拨过号之后抬头换成引导句。
            if (widget.onBookAppointment != null) ...[
              const SizedBox(height: PetSpacing.s3),
              _StoreAppointmentBlock(
                messages: messages,
                prompted: _dialed,
                booking: _booking,
                booked: _booked,
                onBook: () => unawaited(_book()),
              ),
            ],
            // 扫码核销：只有服务端门店任务才有核销码，单独占一行主行动。
            // 纯高德商家没有核销码，不渲染，避免误导用户到店后无法核销。
            if (task != null) ...[
              const SizedBox(height: PetSpacing.s3),
              _StoreSheetButton(
                buttonKey: const ValueKey('store-task-store-scan'),
                label: messages.storeSheetScanAction,
                icon: LucideIcons.scanQrCode,
                primary: true,
                onPressed: target.canScanCheckIn
                    ? () => Navigator.of(context).pop(StoreTaskStoreAction.scan)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 门店弹层里那块「记下到店时间」。
///
/// 三态共用同一个方框，只换抬头与按钮文案（用户口径 2026-09-22）：
/// - 还没拨号：常驻次级入口（用户可能已经到店谈好、或者门店没留电话）；
/// - 拨过号：[prompted] 换成「电话打完了？把时间记下来」，把用户往这一步带；
/// - 已经记下：留一行「已记下 10月1日 10:00 · 极宠家」+「改时间」，不再重复引导。
class _StoreAppointmentBlock extends StatelessWidget {
  const _StoreAppointmentBlock({
    required this.messages,
    required this.prompted,
    required this.booking,
    required this.booked,
    required this.onBook,
  });

  final StoreTaskMessageCatalog messages;

  /// 是否已经拨过号（拨过就把抬头换成引导句）。
  final bool prompted;

  /// 正在写提醒（按钮转禁用并写「正在记录…」）。
  final bool booking;

  /// 已经记下的那条；为空表示还没记。
  final StoreBookingResult? booked;

  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final booked = this.booked;
    return Container(
      key: const ValueKey('store-task-appointment'),
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ComicIcon(
                booked == null
                    ? LucideIcons.calendarCog
                    : LucideIcons.calendarCheck,
                size: 18,
                color: booked == null
                    ? PetColors.taskSkinAction
                    : PetColors.success,
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      switch ((booked, prompted)) {
                        (final StoreBookingResult result, _) =>
                          messages.storeSheetBooked(result.line),
                        (_, true) => messages.storeSheetBookPrompt,
                        _ => messages.storeSheetBookAction,
                      },
                      key: const ValueKey('store-task-appointment-title'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: TextStyle(
                        color: booked == null
                            ? PetColors.text
                            : PetColors.success,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      booked == null
                          ? messages.storeSheetBookHint
                          : messages.storeSheetBookWhere,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          _StoreSheetButton(
            buttonKey: const ValueKey('store-task-store-book'),
            label: switch ((booked, booking)) {
              (_, true) => messages.storeSheetBookingInProgress,
              (null, _) => messages.storeSheetBookAction,
              _ => messages.storeSheetBookChange,
            },
            icon: LucideIcons.clock,
            primary: booked == null,
            onPressed: booking ? null : onBook,
          ),
        ],
      ),
    );
  }
}

/// 门店相册：高德门店图（横向滚动，最多 6 张），无图时整块不渲染。
///
/// 解码宽度只固定一个维度（[PetNetworkImage.decodeWidth]），宽高比由引擎保持
/// （AGENTS §25）；加载中与失败都回退到同一块门店占位，尺寸稳定（§22）。
class _StorePhotoStrip extends StatelessWidget {
  const _StorePhotoStrip({required this.photos, required this.label});

  static const _photoWidth = 96.0;
  static const _photoHeight = 84.0;
  static const _maxPhotos = 6;

  final List<String> photos;
  final String label;

  @override
  Widget build(BuildContext context) {
    final visible = photos.length > _maxPhotos
        ? photos.sublist(0, _maxPhotos)
        : photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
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
        const SizedBox(height: PetSpacing.s2),
        SizedBox(
          height: _photoHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: visible.length,
            separatorBuilder: (_, _) => const SizedBox(width: PetSpacing.s2),
            // 固定盒包在 PetNetworkImage 外面：占位是 errorBuilder/loadingBuilder 的子节点，
            // 不会继承 Image 的 width/height，不包就会在加载中/失败时缩成图标大小（§22）。
            itemBuilder: (context, index) => SizedBox(
              width: _photoWidth,
              height: _photoHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PetRadius.sm),
                child: PetNetworkImage(
                  key: ValueKey('store-photo-$index'),
                  url: visible[index],
                  decodeWidth: (_photoWidth * 2).round(),
                  width: _photoWidth,
                  height: _photoHeight,
                  fallback: const _StorePhotoFallback(),
                  loadingFallback: const _StorePhotoFallback(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 门店相册的加载中/失败占位（尺寸由父级固定盒决定）。
class _StorePhotoFallback extends StatelessWidget {
  const _StorePhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: PetColors.taskSkinSurfaceMuted,
      alignment: Alignment.center,
      child: const ComicIcon(
        LucideIcons.store,
        size: 20,
        color: PetColors.textTertiary,
      ),
    );
  }
}

/// 门店补充资料行：左侧定宽标签列（稳定对齐，AGENTS §22），右侧可折两行。
class _StoreSheetDetailRow extends StatelessWidget {
  const _StoreSheetDetailRow({required this.label, required this.value});

  /// 标签列宽度：四种标签（分类 / 商圈 / 人均 / 优惠）最长两个字，64dp 足够。
  static const _labelWidth = 64.0;

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: PetSpacing.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _labelWidth,
            child: Text(
              label,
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
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreSheetMetric extends StatelessWidget {
  const _StoreSheetMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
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
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: TextStyle(
            color: highlight ? PetColors.taskSkinReward : PetColors.text,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

/// 电话预约的**屏幕中间选号弹窗**（用户口径 2026-10-22：「点击电话预约，应该是页面
/// 中间的弹窗形式呀，可能会有主、副号」）。
///
/// 门店可能有主号 + 副号（高德门店数据常见主号 + 手机）：列表第一个标「主号」，其余
/// 标「副号」；点任意一行即关闭弹窗并拨该号码。
class _StoreCallSheet extends StatelessWidget {
  const _StoreCallSheet({
    required this.phones,
    required this.messages,
    required this.onSelect,
  });

  final List<String> phones;
  final StoreTaskMessageCatalog messages;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 底部弹层外壳与全 App 统一：白底、顶部 28 圆角、向上柔影（用户口径 2026-10-29）。
    return PetBottomSheetSurface(
      key: const ValueKey('store-task-call-sheet'),
      padding: EdgeInsets.fromLTRB(18, 20, 18, 18 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题居中、右上角**关闭图标**（用户口径 2026-10-22：「取消是图标呀」）。
          SizedBox(
            height: PetSizes.controlSmall,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  messages.storeSheetCallAction,
                  textAlign: TextAlign.center,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: PrototypeDialogCloseButton(
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < phones.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            _StoreCallNumberRow(
              phone: phones[index],
              primary: index == 0,
              messages: messages,
              onTap: () => onSelect(phones[index]),
            ),
          ],
        ],
      ),
    );
  }
}

/// 弹窗里的一行号码：主号 / 副号小标签 + 号码 + 右端「拨打」按钮（整行也可点）。
class _StoreCallNumberRow extends StatelessWidget {
  const _StoreCallNumberRow({
    required this.phone,
    required this.primary,
    required this.messages,
    required this.onTap,
  });

  final String phone;
  final bool primary;
  final StoreTaskMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = primary
        ? messages.callPrimaryLabel
        : messages.callSecondaryLabel;
    return PetPressable(
      semanticLabel: '$label $phone',
      borderRadius: PetRadius.control,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: PetColors.taskSkinSurfaceMuted,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: primary
                    ? PetColors.coral.withValues(alpha: 0.12)
                    : PetColors.controlSecondary,
                borderRadius: BorderRadius.circular(PetRadius.round),
              ),
              child: Text(
                label,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: primary ? PetColors.coralDeep : PetColors.textTertiary,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                phone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 56,
              child: PetFlatButton(
                label: messages.callConfirmAction,
                height: 32,
                radius: PetRadius.glassControl,
                fontSize: PetTextSize.micro,
                onTap: onTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 弹层动作按钮：电话与导航使用**白底描边**的次行动档（`secondary`），扫码核销使用
/// 实心珊瑚（任务页皮肤主行动色）。用户口径 2026-10-22：「优化一下电话预约和选择导航栏
/// 的按钮样式」——原先的极淡水洗底在白卡里几乎看不见边界，改成白底 + 发丝描边更清楚。
class _StoreSheetButton extends StatelessWidget {
  const _StoreSheetButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.primary,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final foreground = !enabled
        ? PetFlatButtons.disabledInk
        : primary
        ? PetFlatButtons.primaryInk
        : PetFlatButtons.secondaryInk;
    return PetPressable(
      key: buttonKey,
      semanticLabel: label,
      borderRadius: PetRadius.control,
      // 主行动那一层柔影画在面片之外，裁掉就没影了。
      clip: false,
      onTap: onPressed,
      // 主行动（实心珊瑚）走全 App 唯一的主行动面 [PetAccentCapsuleFace]（内部即
      // 扁平的 [PetFlatButtonFace]）；几何沿用原值——可见高
      // [PetSizes.controlMedium]、圆角 [PetRadius.control]、图标 16 + 6dp 间距 +
      // [PetType.caption] w900 文案。
      //
      // 次行动（白底描边）与禁用档不是珊瑚实底按钮，走下面那支容器：描边档统一成扁平
      // 弱化档（极淡珊瑚水洗底 + 一条发丝珊瑚描边 + 珊瑚深字），禁用档走
      // `disabledFace / disabledInk`，都不落影。
      child: enabled && primary
          ? PetAccentCapsuleFace(
              height: PetSizes.controlMedium,
              depth: 4,
              radius: PetRadius.control,
              child: _content(foreground),
            )
          : Container(
              height: PetSizes.controlMedium,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: !enabled
                    ? PetFlatButtons.disabledFace
                    : PetFlatButtons.secondaryFace,
                borderRadius: BorderRadius.circular(PetRadius.control),
                border: enabled
                    ? Border.all(
                        color: PetFlatButtons.secondaryBorder,
                        width: PetFlatButtons.borderWidth,
                      )
                    : null,
              ),
              child: _content(foreground),
            ),
    );
  }

  Widget _content(Color foreground) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ComicIcon(icon, size: 16, color: foreground),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: foreground,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}
