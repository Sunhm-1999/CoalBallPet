// §6 P2-1 图片统一出口。
//
// 收敛「远程图 URL 为空 / 加载中 / 加载失败都回退到调用方自己的占位」这一同构
// 骨架：只统一「谁来构建这棵子树」，不改 URL、`fit`、`alignment`、几何与解码宽度。
//
// - `decodeWidth` 与原调用处的 `cacheWidth` 一一对应（经 `ResizeImage` 解码，
//   宽高比由引擎保持，不拉伸不裁切）；传 null 与现调用一致（按原图解码）；
// - `loadingFallback == null` 与「不写 `loadingBuilder`」完全一致（加载中保持
//   空白，由父级固定盒兜底）；
// - `keepFallbackUntilFirstFrame` 保留 `home_header` / `pet_bottom_nav` 既有的
//   「已经渲染过首帧后不再用占位覆盖」语义（内部 StatefulWidget，判断条件与
//   原实现逐字一致）；
// - `imageKey` 转发给内部 `Image`，保持既有 key 挂载位置与元素复用行为不变；
// - `onLoadError` / `renewalToken` 为「失败后重新取地址再重取图」这一恢复路径的
//   可选挂点（宠物头像签名 URL 过期场景，见 `ProfilePetAvatar.renewal`）；
//   两者都不传时与迁移前逐字一致。

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'pet_signed_url_image.dart';

class PetNetworkImage extends StatelessWidget {
  const PetNetworkImage({
    super.key,
    required this.url,
    required this.fallback,
    this.imageKey,
    this.decodeWidth,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.loadingFallback,
    this.keepFallbackUntilFirstFrame = false,
    this.gaplessPlayback = false,
    this.onLoadError,
    this.renewalToken,
    this.cacheIdentity,
  }) : assert(
         !keepFallbackUntilFirstFrame || loadingFallback != null,
         'keepFallbackUntilFirstFrame 需要同时提供 loadingFallback',
       );

  /// 图片地址；空串/纯空白视为没有图片，直接返回 [fallback]。
  final String url;

  /// 无图片或加载失败时的占位（各调用处保留自己原有的占位组件）。
  final Widget fallback;

  /// 转发给内部 `Image` 的 key（沿用调用处既有 key，保持元素复用语义）。
  final Key? imageKey;

  /// 解码目标宽度，对应原调用处的 `cacheWidth`；null 表示按原图解码。
  final int? decodeWidth;

  /// 展布尺寸，对应原调用处的 `Image.network(width:/height:)`；null 由父约束决定。
  final double? width;
  final double? height;

  /// 展布方式；默认 [BoxFit.cover]；传 null 与 `Image.network` 的默认（不缩放）一致。
  final BoxFit? fit;
  final Alignment alignment;

  /// 加载中的占位；null 与不写 `loadingBuilder` 语义一致。
  final Widget? loadingFallback;

  /// 已渲染过首帧后不再用 [loadingFallback] 覆盖（见文件头说明）。
  final bool keepFallbackUntilFirstFrame;

  final bool gaplessPlayback;

  /// 取图失败（URL 为空不算）时回调，供调用处做「重新取地址再重取图」这类恢复；
  /// 传 null 与不写 `errorBuilder` 之外的既有行为一致（失败仍只回退 [fallback]）。
  ///
  /// 注意：`errorBuilder` 在 build 期执行，回调里不得同步写 provider/`setState`。
  final ValueChanged<Object>? onLoadError;

  /// 续签代数：**同一个 URL 也要重取一次图**时递增它。
  ///
  /// 失败的 `ImageStream` 不会自行重试，`didUpdateWidget` 也只在 provider 不等时
  /// 才重新 resolve——服务端换了签名但字符串恰好相同时（同一秒内重签），仅靠
  /// 换 URL 不足以恢复。token 变化会让内部 `Image` 换 key（元素重建）从而重新取图。
  /// 传 null 与既有行为完全一致。
  final int? renewalToken;

  /// 稳定缓存标识（可选）：**请求**仍用 [url]（完整签名地址），**缓存键**改用它。
  ///
  /// 服务端下发的短期签名地址每次都变，若按 URL 当缓存键，同一张图每刷新一次列表
  /// 就会重新下载、重新解码（擂台大厅切筛选档就是这种情况）。传入去签名后的对象
  /// 标识（见 `petStableMediaIdentity`）后，新签名命中同一条缓存条目，不再重取。
  ///
  /// 取图失败时本组件会**自动让该稳定键失效**（见 [_PetNetworkImageState]），
  /// 否则失败的条目会一直占着这个键，续签拿到新签名也取不到图。
  /// 传 null 与既有行为完全一致（缓存键仍是完整 URL）。
  final String? cacheIdentity;

  @override
  Widget build(BuildContext context) {
    final value = url.trim();
    if (value.isEmpty) return fallback;
    return _PetNetworkImage(
      url: value,
      fallback: fallback,
      imageKey: imageKey,
      decodeWidth: decodeWidth,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      loadingFallback: loadingFallback,
      keepFallbackUntilFirstFrame: keepFallbackUntilFirstFrame,
      gaplessPlayback: gaplessPlayback,
      onLoadError: onLoadError,
      renewalToken: renewalToken,
      cacheIdentity: cacheIdentity,
    );
  }
}

final class _PetNetworkImage extends StatefulWidget {
  const _PetNetworkImage({
    required this.url,
    required this.fallback,
    required this.imageKey,
    required this.decodeWidth,
    required this.width,
    required this.height,
    required this.fit,
    required this.alignment,
    required this.loadingFallback,
    required this.keepFallbackUntilFirstFrame,
    required this.gaplessPlayback,
    required this.onLoadError,
    required this.renewalToken,
    required this.cacheIdentity,
  });

  final String url;
  final Widget fallback;
  final Key? imageKey;
  final int? decodeWidth;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Alignment alignment;
  final Widget? loadingFallback;
  final bool keepFallbackUntilFirstFrame;
  final bool gaplessPlayback;
  final ValueChanged<Object>? onLoadError;
  final int? renewalToken;
  final String? cacheIdentity;

  @override
  State<_PetNetworkImage> createState() => _PetNetworkImageState();
}

final class _PetNetworkImageState extends State<_PetNetworkImage> {
  bool _hasLoadedNetworkFrame = false;
  int? _renewalToken;

  @override
  void initState() {
    super.initState();
    _renewalToken = widget.renewalToken;
  }

  @override
  void didUpdateWidget(_PetNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.renewalToken != _renewalToken) {
      _renewalToken = widget.renewalToken;
      // 续签后是新一轮取图：占位语义回到「首帧未到」，否则 keepFallback 的
      // 调用处会在重新加载期间画空白而不是占位。
      _hasLoadedNetworkFrame = false;
    }
    // 换的是**另一张图**（不是同一张的续签）：`imageKey` / `cacheIdentity` 变了，
    // 说明这一格换了对象（最典型：切换宠物后头像从狗换成猫）。必须把「已加载过
    // 首帧」也清零，否则 `keepFallbackUntilFirstFrame` 的调用处会在这期间继续画
    // **上一只宠物的旧帧**（`Image.gaplessPlayback` 保留的帧），看起来就是
    // 「切了宠物头像没变」。URL 单独变化不算：签名地址每次刷新都变，那是同一张图，
    // 保留旧帧才不会闪。
    if (widget.imageKey != oldWidget.imageKey ||
        widget.cacheIdentity != oldWidget.cacheIdentity) {
      _hasLoadedNetworkFrame = false;
    }
  }

  /// 内部 `Image` 的 key：续签代数变化时必须换 key（元素重建才会重新 resolve，
  /// 见 [PetNetworkImage.renewalToken]）；未传代数的调用处与既有行为逐字一致。
  Key? get _resolvedImageKey {
    final token = widget.renewalToken;
    if (token == null) return widget.imageKey;
    final base = widget.imageKey;
    return base == null
        ? ValueKey<int>(token)
        : ValueKey<Object>((base, token));
  }

  /// 内部 `Image` 的 provider。
  ///
  /// 未传 [PetNetworkImage.cacheIdentity] 时与 `Image.network(url, cacheWidth:)`
  /// 逐字等价：后者构造的就是
  /// `ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, NetworkImage(url))`。
  /// 传了稳定标识时，**请求**仍用完整签名地址，只把**缓存键**换成稳定标识
  /// （见 `pet_signed_url_image.dart`）。
  ImageProvider<Object> get _imageProvider {
    final identity = widget.cacheIdentity;
    if (identity == null) {
      return ResizeImage.resizeIfNeeded(
        widget.decodeWidth,
        null,
        NetworkImage(widget.url),
      );
    }
    return petSignedUrlImageProvider(
      url: widget.url,
      cacheIdentity: identity,
      decodeWidth: widget.decodeWidth,
    );
  }

  /// 取图失败时让稳定键从图片缓存里失效（未传 cacheIdentity 时不做任何事）。
  ///
  /// 为什么需要：失败条目留在缓存里时，`Image` 不会自行重试（同一个 completer
  /// 直接回放同一次错误），续签拿到的新签名也会被它挡住。
  ///
  /// 为什么不能只靠框架：框架的失效是按各自的键做的——`NetworkImage` 失败时
  /// 失效的是它自己的 URL 键（`_network_image_io.dart`），`ResizeImage`
  /// （`decodeWidth` 非空时的外层包装）失效的是 `ResizeImageKey`。两者都不一定
  /// 命中本组件用的**稳定键**：不指定解码宽度时压根没有 `ResizeImage`，稳定键会
  /// 一直挂着。因此这里统一显式失效一次（重复失效是幂等的）。
  void _evictStableKeyIfNeeded() {
    final identity = widget.cacheIdentity;
    if (identity == null) return;
    unawaited(
      evictPetSignedUrlImage(
        url: widget.url,
        cacheIdentity: identity,
        decodeWidth: widget.decodeWidth,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = widget.loadingFallback;
    final holdUntilFirstFrame =
        loading != null && widget.keepFallbackUntilFirstFrame;
    return Image(
      image: _imageProvider,
      key: _resolvedImageKey,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      gaplessPlayback: widget.gaplessPlayback,
      frameBuilder: !holdUntilFirstFrame
          ? null
          : (context, child, frame, wasSynchronouslyLoaded) {
              if (frame != null || wasSynchronouslyLoaded) {
                _hasLoadedNetworkFrame = true;
              }
              return child;
            },
      loadingBuilder: loading == null
          ? null
          : (context, child, progress) {
              if (progress == null) return child;
              if (holdUntilFirstFrame && _hasLoadedNetworkFrame) return child;
              return loading;
            },
      errorBuilder: (_, error, _) {
        _evictStableKeyIfNeeded();
        widget.onLoadError?.call(error);
        return widget.fallback;
      },
    );
  }
}
