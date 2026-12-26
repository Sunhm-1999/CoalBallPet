import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/merchant_providers.dart';
import 'merchant_failure.dart';
import 'merchant_models.dart';

/// 门店评价列表的加载阶段。
enum MerchantReviewsPhase { idle, loading, ready, error }

/// 门店评价列表状态：评分摘要 + 分页台账。
///
/// 摘要（`summary`）跟着第一页回来，页面顶部那块评分分布直接读它，不再单独请求。
final class MerchantReviewsState {
  MerchantReviewsState({
    this.phase = MerchantReviewsPhase.idle,
    List<MerchantReview> reviews = const <MerchantReview>[],
    this.summary = MerchantReviewSummary.empty,
    this.total = 0,
    this.page = 0,
    this.pageSize = MerchantReviewsNotifier.pageSize,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.failure,
  }) : reviews = List<MerchantReview>.unmodifiable(reviews);

  final MerchantReviewsPhase phase;
  final List<MerchantReview> reviews;
  final MerchantReviewSummary summary;
  final int total;
  final int page;
  final int pageSize;
  final bool loadingMore;
  final bool loadMoreFailed;
  final MerchantFailureKind? failure;

  bool get isLoading => phase == MerchantReviewsPhase.loading;
  bool get hasError => phase == MerchantReviewsPhase.error;
  bool get hasMore => page > 0 && page * pageSize < total;

  static final MerchantReviewsState initial = MerchantReviewsState();

  MerchantReviewsState copyWith({
    MerchantReviewsPhase? phase,
    List<MerchantReview>? reviews,
    MerchantReviewSummary? summary,
    int? total,
    int? page,
    int? pageSize,
    bool? loadingMore,
    bool? loadMoreFailed,
    MerchantFailureKind? failure,
    bool clearFailure = false,
  }) {
    return MerchantReviewsState(
      phase: phase ?? this.phase,
      reviews: reviews ?? this.reviews,
      summary: summary ?? this.summary,
      total: total ?? this.total,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      loadingMore: loadingMore ?? this.loadingMore,
      loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }
}

/// 门店评价列表控制器（契约 §3.6）。
final class MerchantReviewsNotifier extends Notifier<MerchantReviewsState> {
  MerchantReviewsNotifier(this.storeId);

  /// family 参数：门店 ID。
  final String storeId;

  static const int pageSize = 20;

  int _generation = 0;
  bool _disposed = false;

  @override
  MerchantReviewsState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation += 1;
    });
    return MerchantReviewsState.initial;
  }

  /// 首屏：从第一页重拉，整表替换（从详情页返回不进这里，页面每次进都重新拉）。
  Future<void> load() async {
    final generation = ++_generation;
    state = state.copyWith(
      phase: MerchantReviewsPhase.loading,
      loadingMore: false,
      loadMoreFailed: false,
      failure: null,
    );
    try {
      final page = await ref
          .read(merchantApiProvider)
          .listStoreReviews(storeId, page: 1, pageSize: pageSize);
      if (_disposed || generation != _generation) return;
      state = MerchantReviewsState(
        phase: MerchantReviewsPhase.ready,
        reviews: page.reviews,
        summary: page.summary,
        total: page.total,
        // 服务端不下发 page / pageSize：记的是**本次请求**的页码与页大小。
        page: 1,
        pageSize: pageSize,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(phase: MerchantReviewsPhase.idle);
        return;
      }
      state = state.copyWith(
        phase: MerchantReviewsPhase.error,
        failure: kind,
        loadingMore: false,
      );
    }
  }

  /// 追加下一页；失败保留已加载内容。
  Future<void> loadMore() async {
    if (state.phase != MerchantReviewsPhase.ready ||
        state.loadingMore ||
        !state.hasMore) {
      return;
    }
    final generation = _generation;
    final nextPage = state.page + 1;
    state = state.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final page = await ref
          .read(merchantApiProvider)
          .listStoreReviews(storeId, page: nextPage, pageSize: state.pageSize);
      if (_disposed || generation != _generation) return;
      final seen = <String>{
        for (final review in state.reviews) review.reviewId,
      };
      final merged = <MerchantReview>[
        ...state.reviews,
        for (final review in page.reviews)
          if (seen.add(review.reviewId)) review,
      ];
      state = MerchantReviewsState(
        phase: MerchantReviewsPhase.ready,
        reviews: merged,
        summary: page.summary,
        total: page.total,
        page: nextPage,
        pageSize: state.pageSize,
      );
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      final kind = merchantFailureKindOf(error);
      if (kind == MerchantFailureKind.cancelled) {
        state = state.copyWith(loadingMore: false);
        return;
      }
      state = state.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }
}
