import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_animation_providers.dart';
import '../config/app_log.dart';
import '../config/feature_flags.dart';
import '../home/pet_animation_cache.dart';
import '../home/pet_idle_animations.dart';
import 'home_image.dart';
import 'pet_animated_frame_pause.dart';

/// 这一只宠物卡是否**只认云端那一支**待机素材（禁用包内回退）。
///
/// 判据收敛在这里，宠物卡（`home_dashboard.dart` 的 `_cloudOnlyRendering`）、
/// 毛球小屋家园主体（`pages/pet_room_home_tab.dart` 的 `_buildPet`）与专属形象整页的
/// 品种形象播放器（`widgets/pet_breed_idle_stage.dart`）**共用同一份**：
///
/// 1. 「只走云端」联调开关（[debugPetAnimationRemoteOnly]）没开 ⇒ `false`
///    （这一档只对云端链路本身有意义，关掉时两边都按老语义走）；
/// 2. 这一只**没有**素材集 id（服务端没下发 `homeAnimationSetId`）⇒ `false`——
///    这张卡根本没有云端源，不能因为一个开关把宠物抹成占位；
/// 3. 这一套的素材**已上云并从包里下线**（[petCloudOnlySetIds]）⇒ 恒为 `true`：
///    包内根本没有那一支可回退，必须只认云端（没下到就停在加载占位），
///    否则每次都会去 `rootBundle.load` 一个不存在的 asset、白跑一趟还刷控制台；
/// 4. 本地品种形象**被禁用**（[debugUseBundledPetBreedAssets] = `false`）⇒ 恒为 `true`：
///    带素材集 id 的宠物一律**只认云端**，云端那一支没就绪就停在加载占位；
/// 5. 否则按老口径：包内注册表里**一支素材都没有**这一套（服务端下发了客户端不认识的
///    新 `setId`）才只认云端；注册表里**有**这一套的走「云端优先 + 包内兜底」
///    （2026-10-14 用户口径「狗的素材如果云端找不到就用本地加载」）。
bool remoteOnlyPetIdle(String? petAnimationSetId) {
  if (!debugPetAnimationRemoteOnly) return false;
  final setId = petAnimationSetId?.trim() ?? '';
  if (setId.isEmpty) return false;
  if (petCloudOnlySetIds.contains(setId)) return true;
  if (!debugUseBundledPetBreedAssets) return true;
  return petIdleAnimationByBreedId(setId) == null;
}

/// 品种形象帧动画这条链路的**渲染层**：素材来自云端下载并校验过的本地文件
/// （[animationPath] / [stillPath]）与/或包内 assets（[animationAsset] /
/// [stillAsset]），两种来源共用同一套骨架：**首帧打底 + 动图就绪后换 +
/// 动图解码失败逐级兜底**。
///
/// **回退链（2026-10-14 用户口径「狗的素材如果云端找不到就用本地加载」）**：
/// 同一层同时拿到云端文件与包内素材时 → 云端文件优先；云端文件为空（清单里没这套 /
/// 清单拉不到 / 还没下好 / 下载或校验失败）时画**包内素材**；云端文件解码失败时
/// 退**静态首帧**，再退**包内动图**；连包内素材都画不出来（客户端注册表里没有这一套，
/// 或注册表指向的那支已上云并从包里下线）才出加载占位——任何一级都不会留一片空白，
/// 也不会把 Flutter 的默认破图 widget 露出来。
///
/// 只给 asset（包内素材那一档恢复时、原「还没上云」的猫）时不可能拿不到
/// （包内素材缺失会在文件守护用例里直接红灯）；只给文件路径、不给包内素材时
/// 「只认云端、不回退」，拿不到就停在加载占位——**当前口径下所有品种都走这一档**
/// （本地品种形象一律禁用，见 [debugUseBundledPetBreedAssets]）。
///
/// 为什么要独立成一层（AGENTS §56）：宠物卡待机主体、建档页立绘这两处的
/// 「首帧打底 + 动图就绪后换、动图解码失败用首帧兜住」是同一套渲染骨架，
/// 原先只有宠物卡内一份私有实现（`home_dashboard.dart` 的 `_cloudOnlyPetImage`），
/// 本组件把它收敛成唯一实现，多处共用（键名由调用方传，便于测试与无障碍树分辨）。
///
/// 首帧层只在**动图自己还没解出第一帧**这段时间顶一下，解出来立刻撤掉：
/// 动图是透明底的，而首帧与动图第 0 帧并非逐像素相同（实测哈士奇有 2.2% 像素差、
/// 与循环中段差 9.7%），一直垫在下面会透出「第二只狗」。
class PetCloudIdleFrames extends StatelessWidget {
  const PetCloudIdleFrames({
    required this.cacheWidth,
    this.animationPath,
    this.stillPath,
    this.animationAsset,
    this.stillAsset,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.bottomCenter,
    this.imageKey,
    this.stillKey,
    this.placeholderKey,
    this.greyPlaceholder = false,
    this.placeholderWhileDecoding = false,
    super.key,
  });

  /// 待机动画本体的本地文件路径（为空＝还没下到，只出首帧或占位）。
  final String? animationPath;

  /// 静态首帧的本地文件路径（为空＝没有这一层）。
  final String? stillPath;

  /// 待机动画本体的**包内素材**路径（为空＝这一套在客户端注册表里没有本地素材）。
  ///
  /// 两种用法共用这一个入口：
  /// * 「还没上云」的素材集（[petIdleAnimationUsesBundledAssets]）**只**传它；
  /// * 已上云的素材集（现网＝狗）与 [animationPath] **一起**传：云端那支没就绪 /
  ///   拿不到 / 解码失败时画的就是它（见类注释的回退链）。
  final String? animationAsset;

  /// 静态首帧的**包内素材**路径（为空＝没有这一层）。
  final String? stillAsset;

  final BoxFit fit;
  final Alignment alignment;
  final int cacheWidth;

  /// 真正那支素材的 key（测试 / 无障碍树靠它分辨「当前是谁在渲染」）。
  final Key? imageKey;

  /// 静态首帧层的 key。
  final Key? stillKey;

  /// 加载占位层的 key。
  final Key? placeholderKey;

  /// 加载占位是否用**灰色毛球阴影**档（见 [HomeImageLoadingPlaceholder.grey]）。
  ///
  /// `true`（宠物卡宠物主体这一档，用户口径 2026-11-27）＝「形象还没加载出来」时
  /// 摆灰色毛球并上下跳动；`false`（默认）＝原来的棕色毛球（建档页 / 档案页立绘
  /// 的既有观感不动）。
  final bool greyPlaceholder;

  /// 动图**还没解出第一帧**这段时间，除了静态首帧那一层之外，是否连加载占位也摆出来
  /// （见 [HomeImage.placeholderWhileDecoding] 的同名口径）。
  ///
  /// 这一层本来就有「解码前画静态首帧」的层次（[stillPath] / [stillAsset] 给得出时）；
  /// 首帧也没有（包内那一支已上云下线、云端还没下好）时：
  /// * `false`（默认）：这段什么都不画——与改动前逐字一致；
  /// * `true`（宠物卡这一档）：摆加载占位。于是「灰色毛球 → 素材」之间不会闪一下空白，
  ///   与宠物卡待机主体那一层的过渡口径一致。
  final bool placeholderWhileDecoding;

  @override
  Widget build(BuildContext context) {
    // 文件优先、asset 兜底：云端那一支就绪时画文件，否则画包内素材（两者都没给
    // 就是「这一套在客户端注册表里没有本地素材」，只能出加载占位）。
    final animation = _sourceOf(animationPath, animationAsset);
    final still = _sourceOf(stillPath, stillAsset);
    final placeholder = HomeImageLoadingPlaceholder(
      key: placeholderKey,
      grey: greyPlaceholder,
    );
    if (animation == null && still == null) return placeholder;
    // 包内动图那一层：只在它还**不是**当前主层时才有意义（是主层时下面那次
    // `_image(animation)` 就是它在画）。
    final bundledAnimation = _nonEmpty(animationAsset);
    final bundledLayer =
        bundledAnimation != null && bundledAnimation != animation?.value
        ? _image(
            (value: bundledAnimation, isAsset: true),
            key: imageKey,
            // 包内素材**不在包里**时（现网：注册表仍指向已上云并整批下线的那些
            // 品种）继续往下退到加载占位，绝不把 Flutter 的默认破图 widget 露出来。
            errorBuilder: (_, _, _) => placeholder,
          )
        : null;
    // 静态首帧那一层：自己读不出来时继续往下退（包内动图 → 加载占位），
    // 不是一声不响地留一片空白。
    final stillLayer = (still != null && still != animation)
        ? _image(
            still,
            key: stillKey,
            errorBuilder: (_, _, _) => bundledLayer ?? placeholder,
          )
        : null;
    if (animation == null) return stillLayer ?? placeholder;
    final animatedLayer = _image(
      animation,
      key: imageKey,
      // 动图解码前画首帧、解码后画动图：一层就是一层，绝不两层并存。
      frameBuilder: _decodeFrameBuilder(stillLayer, placeholder),
      // 动图读不出来（文件坏了 / 解码失败 / 包内那一支不在包里）时按上面那条回退链
      // 兜住**整层**：静态首帧 → 包内动图 → 加载占位。
      errorBuilder: (_, _, _) => stillLayer ?? bundledLayer ?? placeholder,
    );
    // 看不见时（主 Tab 切走 / 被不透明路由盖住）改画静态首帧：动画 WebP 不归
    // `TickerMode` 管，不换就会在后台一直按素材帧率解码（见 [PetAnimatedFramePause]）。
    //
    // 只在真有首帧可换时挂（[stillLayer] 为 null ＝ 没有首帧，或首帧与动图是同一支
    // 素材，此时换过去等于没停）；其余情况保持原来的纯动图，观感一个像素都不动。
    if (stillLayer == null) return animatedLayer;
    // ⚠ 「按视口暂停」2026-11-23 回退过一次、2026-11-24 又按新口径恢复：余量现在是
    // `PetSizes.homePetCardPauseMargin`（240dp，远在一屏之外）⇒ 换层只发生在卡片
    // **完全离屏**处；卡片本身也由首页列表保活、不再被销毁重建。两轮口径与真机
    // 证据见 `pet_animated_frame_pause.dart` 的类注释，别再按「24dp 余量」改回去。
    return PetAnimatedFramePause(animated: animatedLayer, still: stillLayer);
  }

  /// 动图**解码等待期**摆哪一层（`frame == null && !wasSynchronouslyLoaded`）。
  ///
  /// 有静态首帧就摆首帧（既有口径，一层就是一层）；首帧层也没有时，只有调用方点名要
  /// [placeholderWhileDecoding] 才摆加载占位，否则返回 `null`＝这段什么都不画
  /// （与改动前逐字一致）。
  ImageFrameBuilder? _decodeFrameBuilder(
    Widget? stillLayer,
    Widget placeholder,
  ) {
    if (stillLayer != null) {
      return (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null && !wasSynchronouslyLoaded ? stillLayer : child;
    }
    if (!placeholderWhileDecoding) return null;
    return (context, child, frame, wasSynchronouslyLoaded) =>
        frame == null && !wasSynchronouslyLoaded ? placeholder : child;
  }

  /// 一层素材的来源：本地文件优先，其次包内 asset；两者都空＝没有这一层。
  ///
  /// 用「值 + 是不是 asset」这一对而不是裸字符串：包内素材路径（`assets/...`）与
  /// 缓存文件路径（应用私有目录）形状不同，光看字符串分不出该用 `Image.file` 还是
  /// `Image.asset`。**两个都传**时文件优先（云端就绪就用云端，没就绪就画包内素材，
  /// 见类注释的回退链）；只传其中一个时另一个为空、不参与竞争。
  _IdleFrameSource? _sourceOf(String? path, String? asset) {
    final file = _nonEmpty(path);
    if (file != null) return (value: file, isAsset: false);
    final bundled = _nonEmpty(asset);
    if (bundled != null) return (value: bundled, isAsset: true);
    return null;
  }

  Widget _image(
    _IdleFrameSource source, {
    Key? key,
    ImageFrameBuilder? frameBuilder,
    ImageErrorWidgetBuilder? errorBuilder,
  }) {
    if (source.isAsset) {
      return Image.asset(
        source.value,
        key: key,
        fit: fit,
        alignment: alignment,
        cacheWidth: cacheWidth,
        // 换 provider（动图 ↔ 静态首帧、卡片重建后重新挂载）时保住上一帧，
        // 不要先擦成空白再出新帧——那一帧空白在"滑回来"时就是一次可见的闪。
        gaplessPlayback: true,
        frameBuilder: frameBuilder,
        errorBuilder: errorBuilder,
      );
    }
    return Image.file(
      File(source.value),
      key: key,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      frameBuilder: frameBuilder,
      errorBuilder: errorBuilder,
    );
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// [PetCloudIdleFrames] 里一层素材的来源：路径 + 「是包内 asset 还是本地文件」。
///
/// 用**记录**（结构相等）而不是普通类：同一支素材同时出现在两层时
/// （「减少动效」下动图那一支与静态首帧就是同一支）必须判等，否则会同时挂两层
/// 同样的图——那正是「一层就是一层」这条口径要避免的。
typedef _IdleFrameSource = ({String value, bool isAsset});

/// 把一支云端素材的解码结果从 `ImageCache` 里摘掉。
///
/// `ImageCache` 对多帧动图只按「一帧」记账（480×480 一帧 ~0.9 MB），实际驻留的是
/// 整段帧（现网一只 29~62 帧，≈ 25~54 MB），连切几只不释放就只能靠 GC 兜底。
/// 渲染是 `Image.file(..., cacheWidth: ...)` 贴的，真正进缓存的是外面包了一层的
/// `ResizeImage`；两层都摘一遍，免得只摘到一个并不存在的 key。所以 [cacheWidth]
/// 必须与渲染那一层**逐字相同**（键含宽度，宽度不同摘的就是另一个 key）。
void evictCloudIdleImage(String? path, int cacheWidth) {
  final trimmed = path?.trim() ?? '';
  if (trimmed.isEmpty) return;
  final imageCache = PaintingBinding.instance.imageCache;
  final provider = FileImage(File(trimmed));
  imageCache.evict(ResizeImage.resizeIfNeeded(cacheWidth, null, provider));
  imageCache.evict(provider);
}

/// 「解析 + 渲染」品种形象帧动画的**通用图层**：给一个素材集 id，自己把这套素材
/// 取出来（同步命中 → 本地缓存 → 按需下载）并按 [PetCloudIdleFrames] 的口径渲染。
///
/// 用途：建档页 / 档案页的立绘（「物种与品种」选什么就显示什么形象的这一格）。
/// 解析时序只有一份实现（`PetAnimationCache.resolveIdleForRendering`），与宠物卡
/// 待机主体、家园宠物主体同源。
///
/// 素材来源（**当前只有云端一条**，用户口径「禁用所有本地品种形象、全部走云端」，
/// 见 [debugUseBundledPetBreedAssets]）：
/// * **云端**（当前口径下的全部品种，猫狗一视同仁）：云端优先；包内素材这一档被禁用时
///   云端那支没就绪 / 清单里没这一套 / 下载或校验失败时**停在加载占位**，
///   不再退回包内注册表那一套；
/// * 包内素材这一档恢复（[debugUseBundledPetBreedAssets] = `true`）时回到改造前那两条：
///   已上云的那套「云端优先 + 包内兜底」（2026-10-14 用户口径「狗的素材如果云端找不到
///   就用本地加载」），还没上云的那套（原口径：全部猫）只读内置注册表的包内素材。
class PetIdleCloudImage extends ConsumerStatefulWidget {
  const PetIdleCloudImage({
    required this.setId,
    required this.cacheWidth,
    this.reduceMotion,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.bottomCenter,
    this.imageKey,
    this.stillKey,
    this.placeholderKey,
    super.key,
  });

  /// 云端素材集 id（＝ `PetIdleAnimation.breedId`）；空 = 没有云端素材，直接占位。
  final String? setId;

  final int cacheWidth;

  /// 覆盖「减少动效」判定；不传时取 `MediaQuery.disableAnimationsOf(context)`
  /// （「减少动效」用静态首帧替下待机动画，与宠物卡同一套口径）。
  final bool? reduceMotion;

  final BoxFit fit;
  final Alignment alignment;
  final Key? imageKey;
  final Key? stillKey;
  final Key? placeholderKey;

  @override
  ConsumerState<PetIdleCloudImage> createState() => _PetIdleCloudImageState();
}

class _PetIdleCloudImageState extends ConsumerState<PetIdleCloudImage> {
  String? _stillPath;
  String? _animationPath;

  /// 解析代次：换 setId / 换「减少动效」/ 卸载时自增，旧代次的异步回调一律丢弃
  /// （防串码：上一只宠物的动图绝不允许挂到新形象上）。
  int _generation = 0;

  /// 当前已解析的键（`setId|reduceMotion`）。
  String _resolveKey = '';

  /// 云端清单「换版本」的那张通知票（见 [PetAnimationCache.manifestRevision]）。
  ///
  /// 立绘（建档页 / 家园立绘 / 卡片主体）与卡片共用同一份缓存：清单后台刷新拿到新版本
  /// 时必须重来一次，否则这一场会话会一直显示旧素材。
  ValueNotifier<int>? _manifestRevision;

  @override
  void initState() {
    super.initState();
    _manifestRevision = ref.read(petAnimationCacheProvider).manifestRevision
      ..addListener(_handleManifestRevision);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 「减少动效」是系统设置，跟着 MediaQuery 走，所以在依赖变化里重解。
    _resolve();
  }

  @override
  void didUpdateWidget(covariant PetIdleCloudImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.setId != widget.setId ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _resolve();
    }
  }

  @override
  void dispose() {
    _manifestRevision?.removeListener(_handleManifestRevision);
    _manifestRevision = null;
    _generation += 1;
    super.dispose();
  }

  /// 清单换版本：把当前这一支立绘的解析结果全部作废、重新解析一次。
  ///
  /// 与 [_resolve] 里「换 setId」那条路同型：先把旧动图从 `ImageCache` 摘掉（多帧动图
  /// 在缓存里驻留的是整段帧），清掉路径与解析键，再走一次解析（新文件名带新 sha 前缀）。
  void _handleManifestRevision() {
    if (!mounted) return;
    for (final stale in <String?>[_animationPath, _stillPath]) {
      evictCloudIdleImage(stale, widget.cacheWidth);
    }
    _animationPath = null;
    _stillPath = null;
    _resolveKey = '';
    _generation += 1;
    _resolve();
  }

  void _resolve() {
    final setId = widget.setId?.trim() ?? '';
    final reduceMotion =
        widget.reduceMotion ?? MediaQuery.disableAnimationsOf(context);
    final key = setId.isEmpty ? '' : '$setId|$reduceMotion';
    if (key == _resolveKey) return;
    _resolveKey = key;
    _generation += 1;
    final generation = _generation;
    // 换 setId：旧素材立刻收起，并把它的解码结果从 `ImageCache` 摘掉。
    for (final stale in <String?>[_animationPath, _stillPath]) {
      evictCloudIdleImage(stale, widget.cacheWidth);
    }
    _animationPath = null;
    _stillPath = null;
    if (setId.isEmpty) return;
    // **还没上云**的素材集（现网＝全部猫的品种形象）：整条云端链路不参与——
    // 不拉清单、不探磁盘、不下载、不校验，渲染层直接读包内 assets（见 build）。
    if (petIdleAnimationUsesBundledAssets(setId)) {
      _logSource(
        setId,
        reduceMotion: reduceMotion,
        source: 'bundled',
        path:
            petIdleAnimationByBreedId(
              setId,
            )?.assetFor(reduceMotion: reduceMotion) ??
            '',
      );
      return;
    }
    final cache = ref.read(petAnimationCacheProvider);
    // 同步命中（本次会话解析过）：直接赋值，不 setState——本方法只在
    // `didChangeDependencies` / `didUpdateWidget` 里跑，都在 build 之前。
    final ready = cache.readyIdleAssetPath(setId, reduceMotion: reduceMotion);
    if (ready != null) {
      _animationPath = ready;
      _stillPath = cache.readyIdleStillPath(setId);
      _logSource(
        setId,
        reduceMotion: reduceMotion,
        source: 'cache',
        path: ready,
      );
      return;
    }
    _stillPath = cache.readyIdleStillPath(setId);
    unawaited(_load(cache, setId, reduceMotion, generation));
  }

  /// 联调口径（与宠物卡 `pet_animation idle asset …` / 家园
  /// `pet_animation room idle asset …` 同形）：立绘这一支最后走的是云端文件、
  /// 包内素材，还是没拿到。`path` 落在应用私有目录 `pet_animations/` 下＝云端素材，
  /// `source=bundled`＝**包内素材**（还没上云的猫，或已上云但这套的云端那支没拿到），
  /// `source=unavailable` 才是「云端没这一套 / 没下到，且包内也没有可回退的素材」。
  void _logSource(
    String setId, {
    required bool reduceMotion,
    required String source,
    required String path,
  }) {
    appLog(
      'pet_animation hero idle asset set=$setId reduceMotion=$reduceMotion '
      'source=$source path=$path',
    );
  }

  Future<void> _load(
    PetAnimationCache cache,
    String setId,
    bool reduceMotion,
    int generation,
  ) async {
    // 解析前先记下「来的时候是不是已经就绪」：解析本身不区分「命中本地」与
    // 「这次下载」，日志只能靠这一步区分（对排查「为什么切品种会转圈」够用）。
    final wasReady =
        cache.readyIdleAssetPath(setId, reduceMotion: reduceMotion) != null;
    final path = await cache.resolveIdleForRendering(
      setId,
      reduceMotion: reduceMotion,
      isActive: () => mounted && generation == _generation,
      onPaths: (still, animation) {
        if (!mounted || generation != _generation) return;
        if ((still == null || still == _stillPath) &&
            (animation == null || animation == _animationPath)) {
          return;
        }
        setState(() {
          if (still != null) _stillPath = still;
          if (animation != null) _animationPath = animation;
        });
      },
    );
    if (!mounted) return;
    // 云端没给出可用路径、而包内注册表里有这一套**且包内素材这一档没被禁用**时，
    // 画面走的就是**包内素材**（`bundled`）——回退链见 [PetCloudIdleFrames] 的类注释；
    // 本地品种形象禁用之后（当前口径）这条回退不再发生，日志记 `unavailable`。
    final bundled =
        debugUseBundledPetBreedAssets &&
        petIdleAnimationByBreedId(setId) != null;
    _logSource(
      setId,
      reduceMotion: reduceMotion,
      source: path == null
          ? (bundled ? 'bundled' : 'unavailable')
          : (wasReady ? 'cache' : 'cloud'),
      path: path ?? '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        widget.reduceMotion ?? MediaQuery.disableAnimationsOf(context);
    final bundled = petIdleAnimationByBreedId(widget.setId);
    // **还没上云**的素材集（本地品种形象禁用前＝全部猫的品种形象）：只读包内 assets，
    // 两层的骨架（首帧打底 + 解码失败用首帧兜住）与云端那一支共用同一份实现。
    // ⚠ 本地品种形象禁用后（当前口径）本支不再成立，包内素材一律不参与渲染。
    if (petIdleAnimationUsesBundledAssets(widget.setId)) {
      return PetCloudIdleFrames(
        animationAsset: bundled?.assetFor(reduceMotion: reduceMotion),
        stillAsset: bundled?.stillFrame,
        fit: widget.fit,
        alignment: widget.alignment,
        cacheWidth: widget.cacheWidth,
        imageKey: widget.imageKey,
        stillKey: widget.stillKey,
        placeholderKey: widget.placeholderKey,
      );
    }
    // **只认云端那一支**（本地品种形象禁用后的当前口径：带素材集 id 的宠物全部走
    // 这一档；[PetCloudIdleFrames] 里没有包内素材这一层 ⇒ 云端那支没就绪 / 清单里没
    // 这一套 / 下载或校验失败时停在加载占位上）。包内素材这一档恢复
    // （[debugUseBundledPetBreedAssets] = `true`）时，同一次调用会把包内那一支一并喂进去
    // 当兜底层——那是 2026-10-14 用户口径「狗的素材如果云端找不到就用本地加载」。
    return PetCloudIdleFrames(
      animationPath: _animationPath,
      stillPath: _stillPath,
      animationAsset: petIdleBundledIdleAsset(
        bundled,
        reduceMotion: reduceMotion,
      ),
      stillAsset: petIdleBundledStillFrame(bundled),
      fit: widget.fit,
      alignment: widget.alignment,
      cacheWidth: widget.cacheWidth,
      imageKey: widget.imageKey,
      stillKey: widget.stillKey,
      placeholderKey: widget.placeholderKey,
    );
  }
}
