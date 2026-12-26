import 'package:flutter/material.dart';

/// 「萌宠探头」奶油卡模板：一张透明底素材就是整张卡——上沿是探头出来的猫狗，
/// 下面是奶油卡面；调用方把内容摆进卡面的空白区。
///
/// 收敛自 `AgreementPromptDialog` 的素材分支（登录 / 注册页「请先同意用户协议和隐私协议」
/// 那一支）：2026-10-20 断网接管卡也要同一张卡片图，第二处调用出现，几何集中到这里
/// （AGENTS §56/§58），两处不再各抄一份比例。
///
/// 几何来自素材的实测（2026-10-16 逐像素量过）：卡面上沿 y≈0.350、下沿 y≈0.928、
/// 左右 x≈0.099~0.899。容器只取「图顶 → 卡面下沿」，比例 960 / 891 ≈ 1.077；底图按宽
/// 铺满 + 顶部对齐，底部那截透明区由 [ClipRect] 裁掉，卡面下沿正好落在容器底边
/// （用 `BoxFit.fill` 会把探头横向压扁）。
class PetPeekCard extends StatelessWidget {
  const PetPeekCard({
    required this.artAsset,
    required this.content,
    required this.footer,
    this.cardKey,
    this.contentInsetX = defaultContentInsetX,
    this.artOpaqueBottom = defaultOpaqueBottom,
    this.contentTop = _contentTop,
    this.footerBottom = _contentBottom,
    this.contentTopAligned = false,
    this.header,
    this.headerTop = 0,
    super.key,
  });

  /// 素材地址（透明底、4:5 同族模板）。
  final String artAsset;

  /// 卡面内容区里**垂直居中**的那一组（标题 / 正文）。
  final Widget content;

  /// 钉在卡面底部的那一行（按钮）；内容多一行也不会把它挤出去。
  final Widget footer;

  /// 卡片本体的 `ValueKey`（测试与定位用）。
  final Key? cardKey;

  /// 内容左右内缩（相对容器宽）：别贴到卡面圆角与描边。
  ///
  /// 默认 [defaultContentInsetX]（0.135）是协议弹窗的实测口径；调用方的文案更短、更不
  /// 规则时可以给更大的值——断网接管卡 2026-10-20 传 0.175（用户口径：「文案太靠卡片的
  /// 左右边缘了」）。
  final double contentInsetX;

  /// 默认左右内缩（相对容器宽）。
  static const double defaultContentInsetX = 0.135;

  /// 素材**不透明下沿**占整图高度的比例（容器只取「图顶 → 这条线」）。
  ///
  /// 同族素材的构图几乎一致但不完全相同：登录页那张实测 0.945，
  /// 2026-10-27 加进来的会员协议卡实测 **0.9375**（960 方形，面板下沿 y≈900）。
  /// 传小了会把卡面下沿的圆角裁平，传大了底下会露出一条透明缝。
  final double artOpaqueBottom;

  /// 登录页协议卡 / 断网接管卡那张素材的实测值。
  static const double defaultOpaqueBottom = 0.945;

  /// 容器比例：图顶到卡面下沿。
  ///
  /// 2026-10-20 修正：素材 `auth-terms-card-art-square.png`（960×960）实测**不透明下沿在
  /// y≈0.945**，而这里原先写的是另一张 1:1 素材的 0.928（= 960/891）——底部那 1.7%
  /// 被 `ClipRect` 裁掉，卡面下沿的圆角与描边于是被切平（用户反馈：「怎么感觉卡片的下边缘
  /// 被切了」）。现在按实测取 `1 / 0.945 ≈ 1.058`，卡面下沿正好落在容器底边，底下剩的
  /// 透明区被裁掉。
  static const double aspectRatio = 1 / defaultOpaqueBottom;

  /// 本实例实际使用的容器比例（按 [artOpaqueBottom] 换算）。
  double get _aspectRatio => 1 / artOpaqueBottom;

  /// 内容起点：卡面上沿（相对容器高 ≈0.377）再往下一点，避开圆角最陡的那一段。
  static const double _contentTop = 0.40;

  static const double _contentBottom = 0.055;

  /// 上面两个默认值的公共入口（外部调用方要「不传时与默认一致」时用）。
  static const double defaultContentTop = _contentTop;
  static const double defaultFooterBottom = _contentBottom;

  /// 内容区上边距（占容器高比例）；默认 [_contentTop]。
  final double contentTop;

  /// 内容区下边距（占容器高比例）＝ footer 距卡面下沿的距离；默认 [_contentBottom]。
  ///
  /// 2026-11-20 用户口径：「下面的取消和确定按钮距离卡片底部太近了」——调用方可传更大的
  /// 值把按钮整体抬离卡底。
  final double footerBottom;

  /// 可选「头部」：给了它就把内容区拆成「头部（标题）贴顶 + 正文在头部与按钮之间
  /// 居中」三段（2026-11-20 用户口径：「标题太上面了，取消和确定按钮也太上面了，
  /// 然后中间的文案要在标题和按钮之间居中」）。为空＝原来的两段布局。
  final Widget? header;

  /// [header] 上方在内容区顶之外再补的留白（占容器高比例）。
  final double headerTop;

  /// 内容是否**贴内容区顶部**排（默认 false ＝ 垂直居中）。
  ///
  /// 2026-11-20 用户口径：「标题距离顶部那么远，要单独上移」——登录页协议弹窗传 true，
  /// 标题从内容区顶部开始，按钮仍钉底。
  final bool contentTopAligned;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      key: cardKey,
      aspectRatio: _aspectRatio,
      // `Stack` 的默认裁切只挡超出自身边界的部分，长文案仍可能溢出到卡面之外，
      // 所以显式套一层 `ClipRect`（用户口径 2026-10-16：「里面的文字滑动应该在卡片内
      // 滑动呀，怎么都滑动到卡片外面了」）。
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                artAsset,
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.high,
                // 卡面素材只作装饰，读屏听的是标题与正文。
                excludeFromSemantics: true,
              ),
            ),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      w * contentInsetX,
                      h * contentTop,
                      w * contentInsetX,
                      h * footerBottom,
                    ),
                    // 内容居中、按钮钉底：卡面越高，内容越往中间坐；文案很长时两枚
                    // `Spacer` 会被压到 0，自然回退成「从内容区顶部开始、按钮钉底」，
                    // 不会溢出。
                    child: header == null
                        ? Column(
                            children: [
                              if (!contentTopAligned) const Spacer(),
                              content,
                              const Spacer(),
                              footer,
                            ],
                          )
                        : Column(
                            children: [
                              SizedBox(height: h * headerTop),
                              header!,
                              // 正文在标题与按钮之间垂直居中（用户口径 2026-11-20）。
                              Expanded(child: Center(child: content)),
                              footer,
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
