import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../merchant/merchant_api.dart';
import '../../merchant/merchant_booking_notifier.dart';
import '../../merchant/merchant_bookings_notifier.dart';
import '../../merchant/merchant_messages.dart';
import '../../merchant/merchant_models.dart';
import '../../merchant/merchant_review_image_picker.dart';
import '../../merchant/merchant_reviews_notifier.dart';
import '../../merchant/merchant_stores_notifier.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';

/// C 端「附近门店 / 到店服务」接口客户端。
///
/// 页面 / Notifier 只依赖它，不直接拼 HTTP（AGENTS §36）。
final merchantApiProvider = Provider<MerchantApi>(
  (ref) => MerchantApi(ref.watch(authenticatedApiClientProvider)),
);

/// 商户模块文案目录：跟随全局语言；未配置时按中文（与其它目录同一口径）。
final merchantMessagesProvider = Provider<MerchantMessages>((ref) {
  final language = ref.watch(appConfigProvider).language;
  return MerchantMessages(language);
});

/// 评价图片选图（相册多选 + 压缩到服务端门槛，2026-11-09）。
///
/// 相机 / 相册权限与选材入口沿用 `widgets/pet_asset_picker.dart` 的唯一实现，
/// 这里只负责把选中的素材裁成评价接口能收的 JPEG 字节。
final merchantReviewImagePickerProvider = Provider<MerchantReviewImagePicker>(
  (ref) =>
      AlbumMerchantReviewImagePicker(language: ref.watch(appLanguageProvider)),
);

/// 附近门店列表的唯一状态（定位 / 类目 / 标签 / 排序 / 分页）。
///
/// autoDispose：页面关闭即释放，避免换账号后首帧读到上一账号的门店列表；
/// 每次进入由页面 `didChangeDependencies` 重新拉第一页。
final merchantStoresProvider =
    NotifierProvider.autoDispose<MerchantStoresNotifier, MerchantStoresState>(
      MerchantStoresNotifier.new,
    );

/// 门店详情 / 时段的 family 参数：门店 ID + 可选定位（GCJ-02）。
///
/// 用值对象而不是 `String` 做 key：详情接口的 `distanceMeters` 依赖定位，
/// 同一家店在「有定位 / 无定位」两种情况下是不同的请求（契约 §3.3）。
final class MerchantStoreRequest {
  const MerchantStoreRequest({
    required this.storeId,
    this.latitude,
    this.longitude,
  });

  final String storeId;
  final double? latitude;
  final double? longitude;

  MerchantStoreRequest withLocation(double? latitude, double? longitude) {
    return MerchantStoreRequest(
      storeId: storeId,
      latitude: latitude,
      longitude: longitude,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MerchantStoreRequest &&
        other.storeId == storeId &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(storeId, latitude, longitude);
}

/// 门店详情（含在售服务与评价摘要，契约 §3.3）。
///
/// autoDispose：门店页关闭即释放，重进以服务端为准，不保留上一家店的服务清单。
final merchantStoreDetailProvider = FutureProvider.autoDispose
    .family<MerchantStoreDetail, MerchantStoreRequest>((ref, request) {
      return ref
          .watch(merchantApiProvider)
          .getStore(
            request.storeId,
            latitude: request.latitude,
            longitude: request.longitude,
          );
    });

/// 未来 3 天可约时段（契约 §3.5）。
///
/// 与详情分开：详情失败不该把时段也一起判死，两者各自重试（§38）。
final merchantStoreSlotsProvider = FutureProvider.autoDispose
    .family<MerchantSlotsWindow, MerchantStoreRequest>((ref, request) {
      return ref
          .watch(merchantApiProvider)
          .listStoreSlots(request.storeId, days: 3);
    });

/// 服务详情页参数：门店 ID + 服务 ID（两个都进 family key，换服务必须重新请求）。
final class MerchantServiceDetailRequest {
  const MerchantServiceDetailRequest({
    required this.storeId,
    required this.serviceId,
  });

  final String storeId;
  final String serviceId;

  @override
  bool operator ==(Object other) {
    return other is MerchantServiceDetailRequest &&
        other.storeId == storeId &&
        other.serviceId == serviceId;
  }

  @override
  int get hashCode => Object.hash(storeId, serviceId);
}

/// 服务详情 + 商家配置的图文介绍（契约 §3.15）。
///
/// autoDispose：退出详情页即释放；再次进入以服务端最新配置为准。
///
/// 关闭 Riverpod 3 的自动重试：失败时默认会按 200ms→6.4s 退避重试 10 次，
/// 在「网关还没部署这条路由」这类确定性失败上表现为图文区块长时间转圈。
/// 这里改为失败立即落到页面，由用户点「重试」显式发起请求。
final merchantServiceDetailProvider = FutureProvider.autoDispose
    .family<MerchantServiceDetail, MerchantServiceDetailRequest>((
      ref,
      request,
    ) {
      return ref
          .watch(merchantApiProvider)
          .getStoreServiceDetail(request.storeId, request.serviceId);
    }, retry: (retryCount, error) => null);

/// 改约弹层专用：契约允许 14 天内改约，不能被门店页的 3 天窗口限制。
final merchantRescheduleSlotsProvider = FutureProvider.autoDispose
    .family<MerchantSlotsWindow, MerchantStoreRequest>((ref, request) {
      return ref
          .watch(merchantApiProvider)
          .listStoreSlots(request.storeId, days: 14);
    });

/// 门店评价列表（分页 + 评分摘要，契约 §3.6）。
final merchantStoreReviewsProvider = NotifierProvider.autoDispose
    .family<MerchantReviewsNotifier, MerchantReviewsState, String>(
      MerchantReviewsNotifier.new,
    );

/// 「我的预约」列表（状态筛选 + 分页）。
///
/// autoDispose：离开页面即释放，换账号后不会读到上一账号的预约单；每次进入由页面
/// 重新拉第一页（与旧的护理预约台账同一口径）。
final merchantBookingsProvider =
    NotifierProvider.autoDispose<
      MerchantBookingsNotifier,
      MerchantBookingsState
    >(MerchantBookingsNotifier.new);

/// 单张预约单详情（含取消 / 改约 / 评价动作）。
final merchantBookingProvider = NotifierProvider.autoDispose
    .family<MerchantBookingNotifier, MerchantBookingState, String>(
      MerchantBookingNotifier.new,
    );
